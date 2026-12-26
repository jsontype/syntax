#!/usr/bin/env bash
# PR 作成前の最終品質ゲート（モノレポ対応）。
# 変更のあったサービスを検出し、そのサービスの CI ゲートと同じチェックを
# 「この順序で」「一度だけ」実行する。
#
#   （全変更共通）      → diff-inspect（差分の規約検査）
#   services/company-web  変更あり → pnpm run format → pnpm run lint → vitest（変更ファイルに関係するテスト）
#   services/external-api 変更あり → black --check → isort --check → ruff check
#   サービス変更が無い（docs / .claude / infra のみ）→ diff-inspect だけを実行して正常終了
#
# 実行順・fail-fast・対象サービスの判定を毎回プロンプトで解釈させると
# 「lint を飛ばす」「ルートで pnpm run format を叩いて失敗する」等の事故が起きるため、
# 決定的なスクリプトに固定する。
#
# 使い方:
#   bash .claude/skills/pr/sh/quality-gate.sh
#
# オプション:
#   --all           変更検出をせず、両サービスのゲートを実行する。
#                   diff-inspect の配置検査もリポジトリ全体を対象にする
#   --skip-inspect  diff-inspect を実行しない（format / lint 等だけを回したい時）
#   -h, --help      このヘルプを表示する
#
# 終了コード:
#   0   全ステージ成功（PR 作成に進んでよい）
#   1   いずれかのステージが失敗（PR 作成に進まず、失敗内容を報告して差し戻す）
#
# 注意:
#   - company-web の format はファイルを書き換えることがある。差分が出た場合はコミットに含めること
#     （このスクリプトは format の実行のみを担い、git add はしない）。
#   - リポジトリルートに npm scripts は無いため、pnpm 系は services/company-web で実行する。
#   - company-web の型チェックは CI の Type Check ジョブが担うため、このスクリプトでは実行しない。
#   - company-web のテストは、変更ファイルを vitest related に渡して関係するテストだけを実行する。
#     依存・vitest 設定・Prisma schema・test.yaml を変えたときは全件を実行する（CI の forceRerunTriggers と同じ考え方）。
#     vitest は pnpm を通さず node_modules/.bin/vitest を直接呼ぶ。worktree で pnpm run を使うと
#     依存検証が install を走らせ、symlink 先の本体の node_modules を張り替えることがある。
#     vitest のワーカーが起動に失敗すると、終了コード 0 のまま一部のファイルが実行されないことがあるため、
#     その出力が出たら失敗として扱う。
#   - external-api のテスト（pytest）は CI 側が現状スキップ設定のため実行しない。
#
# diff-inspect の内訳:
#   失敗させる検査（機械判定が確実な規約違反のみ）
#     1. services/company-web/src/types/ 配下が @/components を import している
#        （CLAUDE.md「types ← libs ← components」のレイヤー逆依存）
#     2. services/company-web/src/ 配下の use-*.ts / use-*.hook.ts が hooks/ の外にある
#        （hook は同じ階層の hooks/ 配下に置く規約）
#   一覧表示のみの検査（終了コードに影響しない。人が読んで判断する）
#     3. 追加されたコメント行
#     4. 追加された env / フラグらしき定義
#     5. git diff --stat の要約
#   警告を出す検査（終了コードに影響しない。PR 作成は止めない）
#     6. 実装ファイル数が 5 を超えている（.claude/skills/pr/pr-splitting.md の大きさの目安）
#        数えないもの: 本番に出ないファイル（pr-base.sh の分類と同じ。external-api の tests/ を含む）・
#        自動生成物・lock ファイル
#        差分の基準は、作業ブランチに最も近い長命ブランチ（origin/main / origin/release/*）

set -uo pipefail

RUN_ALL=false
RUN_INSPECT=true

usage() {
  awk 'NR==1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "$0"
  exit "${1:-0}"
}

log() { printf '\033[1;34m[quality-gate]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[quality-gate:warn]\033[0m %s\n' "$*"; }
err() { printf '\033[1;31m[quality-gate:error]\033[0m %s\n' "$*" >&2; }

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h | --help) usage 0 ;;
    --all) RUN_ALL=true ;;
    --skip-inspect) RUN_INSPECT=false ;;
    "") ;;
    *) err "不明な引数: $1"; usage 1 ;;
  esac
  shift
done

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  err "git リポジトリ外で実行されました。"
  exit 1
fi
cd "$(git rev-parse --show-toplevel)"

# 変更ファイルの収集: 作業ツリー（未コミット・未追跡を含む）と、
# origin/main から分岐後のコミット分の和集合。
collect_changed_files() {
  git diff --name-only HEAD 2>/dev/null
  git diff --name-only --cached 2>/dev/null
  # 新規追加ファイルは git diff に出ないため未追跡分も対象にする
  git ls-files --others --exclude-standard 2>/dev/null
  if git rev-parse --verify -q origin/main >/dev/null 2>&1; then
    local base
    base="$(git merge-base HEAD origin/main 2>/dev/null || echo '')"
    if [[ -n "$base" ]]; then
      git diff --name-only "$base"..HEAD 2>/dev/null
    fi
  fi
}

# ---------------------------------------------------------------------------
# diff-inspect: 差分そのものを検査するステージ
# ---------------------------------------------------------------------------
# 検査対象の差分は collect_changed_files() と同じ考え方（作業ツリー ＋
# origin/main からの merge-base..HEAD）で求める。

# 差分の追加行を "<path>\t<行番号>\t<内容>" のタブ区切りで出力する。
diff_added_lines() {
  local base=""
  if git rev-parse --verify -q origin/main >/dev/null 2>&1; then
    base="$(git merge-base HEAD origin/main 2>/dev/null || echo '')"
  fi

  # base..作業ツリー の差分（コミット済み・ステージ済み・未ステージを一度に含む）
  if [[ -n "$base" ]]; then
    git diff --no-color -U0 "$base" 2>/dev/null
  else
    git diff --no-color -U0 HEAD 2>/dev/null
  fi |
    awk '
      /^\+\+\+ / {
        p = $0
        if (sub(/^\+\+\+ b\//, "", p)) { file = p } else { file = "" }
        next
      }
      /^@@ / {
        if (match($0, /\+[0-9]+/)) { n = substr($0, RSTART + 1, RLENGTH - 1) + 0 }
        next
      }
      /^\+/ {
        if (file != "") { print file "\t" n "\t" substr($0, 2) }
        n++
        next
      }
    '

  # 未追跡ファイルは差分に出ないため、全行を追加行として扱う
  while IFS= read -r f; do
    [[ -z "$f" ]] && continue
    [[ -f "$f" ]] || continue
    grep -Iq . "$f" 2>/dev/null || continue # バイナリは除外
    awk -v file="$f" '{ print file "\t" NR "\t" $0 }' "$f" 2>/dev/null
  done < <(git ls-files --others --exclude-standard 2>/dev/null)
}

# "<path>\t<行番号>\t<内容>" を "path:行番号: 内容" に整形しつつ条件で絞り込む。
# $1: awk の条件式（path / lineno / content を参照できる）
filter_added_lines() {
  awk -v cond="$1" '
    {
      i = index($0, "\t"); if (i == 0) next
      path = substr($0, 1, i - 1); rest = substr($0, i + 1)
      j = index(rest, "\t"); if (j == 0) next
      lineno = substr(rest, 1, j - 1); content = substr(rest, j + 1)
      keep = 0
      if (cond == "comment") {
        if (path ~ /\.(ts|tsx|mts|cts|js|jsx|mjs|cjs)$/ && content ~ /^[[:space:]]*(\/\/|\/\*|\*)/) keep = 1
        else if (path ~ /\.py$/ && content ~ /^[[:space:]]*#/) keep = 1
      } else if (cond == "envflag") {
        if (content ~ /process\.env\./) keep = 1
        else if (content ~ /NEXT_PUBLIC_/) keep = 1
        else if (content ~ /_ENABLED/) keep = 1
        else if (content ~ /:[[:space:]]*bool[[:space:]]*=/) keep = 1
      }
      if (keep) { sub(/^[[:space:]]+/, "", content); print path ":" lineno ": " content }
    }
  '
}

# 1 PR あたりの実装ファイル数の目安（.claude/skills/pr/pr-splitting.md）
IMPL_FILE_LIMIT=5

# 作業ブランチに最も近い長命ブランチ（origin/main / origin/release/*）との merge-base を出力する。
# release から切ったブランチを origin/main と比べると、release に入っている他の変更まで数えてしまう。
nearest_base_commit() {
  local ref mb count best="" best_count=""
  while IFS= read -r ref; do
    [[ -z "$ref" ]] && continue
    mb="$(git merge-base "$ref" HEAD 2>/dev/null)" || continue
    count="$(git rev-list --count "$mb..HEAD" 2>/dev/null)" || continue
    if [[ -z "$best_count" ]] || ((count < best_count)); then
      best_count="$count"
      best="$mb"
    fi
  done < <(git for-each-ref --format='%(refname)' refs/remotes/origin/main 'refs/remotes/origin/release/*' 2>/dev/null)
  printf '%s\n' "$best"
}

# 実装ファイルとして数えるなら 0 を返す。
# 数えないもの: 本番に出ないファイル（pr-base.sh の is_safe と同じ分類）・
# external-api のテスト・自動生成物・lock ファイル。
is_impl_file() {
  case "$1" in
    *.md | docs/* | */docs/* | .claude/* | */.claude/* | .github/* | */.github/* | .vscode/* | .cursor/*) return 1 ;;
    *.test.* | *.spec.* | */__tests__/* | e2e/* | */e2e/* | *.stories.*) return 1 ;;
    services/external-api/tests/*) return 1 ;;
    services/company-web/src/types/typescript-axios/* | */__snapshots__/*) return 1 ;;
    pnpm-lock.yaml | */pnpm-lock.yaml | *.lock) return 1 ;;
  esac
  return 0
}

# 検査 6: 実装ファイル数が目安を超えていたら警告する（終了コードには影響しない）。
inspect_impl_file_count() {
  local base files f impl="" total=0
  base="$(nearest_base_commit)"
  files="$(
    {
      if [[ -n "$base" ]]; then
        git diff --name-only "$base" 2>/dev/null
      else
        git diff --name-only HEAD 2>/dev/null
      fi
      git ls-files --others --exclude-standard 2>/dev/null
    } | sort -u
  )"
  while IFS= read -r f; do
    [[ -z "$f" ]] && continue
    if is_impl_file "$f"; then
      impl+="${f}"$'\n'
      total=$((total + 1))
    fi
  done <<<"$files"

  if ((total <= IMPL_FILE_LIMIT)); then
    log "検査 6（実装ファイル数）: ${total} 件（目安 ${IMPL_FILE_LIMIT} 件以下）"
    return
  fi
  warn "検査 6 実装ファイル数: ${total} 件（目安 ${IMPL_FILE_LIMIT} 件以下を超えています）"
  printf '%s' "$impl" | sed 's/^/    /'
  warn "  分割するか、超えたまま出す理由を PR 本文に書いてください（.claude/skills/pr/pr-splitting.md）。"
}

# 件数と先頭 LIMIT 件を表示する（表示のみ。終了コードには影響しない）。
print_head() {
  local title="$1" note="$2" body="$3" limit="${4:-10}" total
  if [[ -z "$body" ]]; then
    log "${title}: 0 件"
    return
  fi
  total="$(printf '%s\n' "$body" | wc -l | tr -d ' ')"
  log "${title}: ${total} 件（先頭 ${limit} 件）"
  printf '%s\n' "$body" | head -n "$limit" | sed 's/^/    /'
  log "  ${note}"
}

run_diff_inspect() {
  log "==> diff-inspect: 差分の規約検査"

  local changed_files added_lines
  if [[ "$RUN_ALL" == true ]]; then
    changed_files="$(git ls-files 2>/dev/null)"
    log "--all 指定のため、配置検査はリポジトリ全体を対象にします。"
  else
    changed_files="$(collect_changed_files | sort -u)"
  fi
  added_lines="$(diff_added_lines)"

  local layer_hits="" hooks_hits="" f hits h name
  while IFS= read -r f; do
    [[ -z "$f" ]] && continue
    [[ -f "$f" ]] || continue # 削除されたファイルは対象外

    # 検査 1: types 配下からの components 参照（レイヤー逆依存）
    if [[ "$f" == services/company-web/src/types/* ]]; then
      hits="$(grep -nE "(from|import|require)[[:space:]]*\(?[[:space:]]*[\"']@/components" "$f" 2>/dev/null)"
      if [[ -n "$hits" ]]; then
        while IFS= read -r h; do
          [[ -n "$h" ]] && layer_hits+="${f}:${h}"$'\n'
        done <<<"$hits"
      fi
    fi

    # 検査 2: hooks/ の外にある use-*.ts / use-*.hook.ts
    if [[ "$f" == services/company-web/src/* && "$f" != */hooks/* ]]; then
      name="${f##*/}"
      case "$name" in
        use-*.ts | use-*.hook.ts) hooks_hits+="${f}"$'\n' ;;
      esac
    fi
  done <<<"$changed_files"

  local failed=false

  if [[ -n "$layer_hits" ]]; then
    failed=true
    err "検査 1 違反: src/types/ 配下が @/components を import しています（types ← libs ← components の逆依存）。"
    printf '%s' "$layer_hits" | sed 's/^/    /' >&2
    err "  型は types/ に閉じ、components に依存しない形へ移してください。"
  else
    log "検査 1（types → components 逆依存）: 違反なし"
  fi

  if [[ -n "$hooks_hits" ]]; then
    failed=true
    err "検査 2 違反: use-*.ts / use-*.hook.ts が hooks/ ディレクトリの外にあります。"
    printf '%s' "$hooks_hits" | sed 's/^/    /' >&2
    err "  hook は同じ階層の hooks/ 配下に置く規約です。hooks/ へ移動してください。"
  else
    log "検査 2（hooks の配置）: 違反なし"
  fi

  if [[ "$failed" == true ]]; then
    err "diff-inspect で失敗しました。PR 作成に進まず、上記を修正してから再実行してください。"
    exit 1
  fi

  # ここから下は表示のみ。人が読んで判断する（終了コードには影響しない）。
  print_head "検査 3 追加されたコメント行" \
    "経緯・タスク番号・自明な説明を書いていないか確認する。" \
    "$(printf '%s\n' "$added_lines" | filter_added_lines comment)"

  print_head "検査 4 追加された env / フラグらしき定義" \
    "要求されていない設定値・フラグではないか確認する。" \
    "$(printf '%s\n' "$added_lines" | filter_added_lines envflag)"

  log "検査 5 変更ファイルの要約: 依頼に無いファイルが含まれていないか確認する。"
  local base=""
  if git rev-parse --verify -q origin/main >/dev/null 2>&1; then
    base="$(git merge-base HEAD origin/main 2>/dev/null || echo '')"
  fi
  if [[ -n "$base" ]]; then
    git diff --stat "$base" 2>/dev/null | sed 's/^/    /'
  else
    git diff --stat HEAD 2>/dev/null | sed 's/^/    /'
  fi
  local untracked
  untracked="$(git ls-files --others --exclude-standard 2>/dev/null)"
  if [[ -n "$untracked" ]]; then
    log "  未追跡ファイル:"
    printf '%s\n' "$untracked" | sed 's/^/    /'
  fi

  inspect_impl_file_count
}

WEB_CHANGED=false
API_CHANGED=false

if [[ "$RUN_ALL" == true ]]; then
  WEB_CHANGED=true
  API_CHANGED=true
  log "--all 指定のため両サービスのゲートを実行します。"
else
  while IFS= read -r f; do
    [[ -z "$f" ]] && continue
    case "$f" in
      services/company-web/*) WEB_CHANGED=true ;;
      services/external-api/*) API_CHANGED=true ;;
    esac
  done < <(collect_changed_files | sort -u)
fi

# 差分検査は変更サービスの有無に関わらず、既存ゲートより前に実行する。
if [[ "$RUN_INSPECT" == true ]]; then
  run_diff_inspect
else
  log "--skip-inspect 指定のため diff-inspect を実行しません。"
fi

# 各ステージを実行し、失敗したら即座にどのステージで落ちたかを報告して終了する。
run_stage() {
  local label="$1"; shift
  log "==> ${label}: $*"
  if ! "$@"; then
    err "${label} で失敗しました。PR 作成に進まず、内容を修正してから再実行してください。"
    exit 1
  fi
}

run_stage_in() {
  local dir="$1"; local label="$2"; shift 2
  log "==> ${label} (${dir}): $*"
  if ! (cd "$dir" && "$@"); then
    err "${label} で失敗しました。PR 作成に進まず、内容を修正してから再実行してください。"
    exit 1
  fi
}

# vitest を実行する。終了コードに加えて、ワーカーの起動失敗（終了コード 0 のままファイルが欠ける）も失敗として扱う。
# $1: vitest を実行するディレクトリ / 以降: vitest の引数
run_vitest_in() {
  local dir="$1"; shift
  local vitest_bin="${dir}/node_modules/.bin/vitest"
  if [[ ! -x "$vitest_bin" ]]; then
    err "${vitest_bin} が見つかりません。${dir} に node_modules を用意してください。"
    exit 1
  fi
  log "==> test (${dir}): vitest $*"
  local output_file status
  output_file="$(mktemp)"
  (cd "$dir" && TZ=Asia/Tokyo ./node_modules/.bin/vitest "$@") 2>&1 | tee "$output_file"
  status=${PIPESTATUS[0]}
  if grep -qE 'Failed to start .*worker|Timeout waiting for worker' "$output_file"; then
    rm -f "$output_file"
    err "vitest のワーカーが起動に失敗し、一部のテストが実行されていません。node のバージョンを確認してください。"
    exit 1
  fi
  rm -f "$output_file"
  if [[ "$status" -ne 0 ]]; then
    err "test で失敗しました。PR 作成に進まず、内容を修正してから再実行してください。"
    exit 1
  fi
}

# company-web の変更ファイルに関係するテストを実行する。
# テスト全体の結果を変えうるファイル（依存・vitest 設定・Prisma schema・test.yaml）を変えたときは全件を実行する。
run_web_tests() {
  local changed run_all=false
  local -a targets=()
  if [[ "$RUN_ALL" == true ]]; then
    run_all=true
  else
    changed="$(collect_changed_files | sort -u)"
    while IFS= read -r f; do
      [[ -z "$f" ]] && continue
      case "$f" in
        package.json | pnpm-lock.yaml | pnpm-workspace.yaml | .node-version | .github/workflows/test.yaml | \
          services/company-web/package.json | services/company-web/vitest.config.* | services/company-web/prisma/schema.prisma)
          run_all=true
          ;;
        services/company-web/*.ts | services/company-web/*.tsx | services/company-web/*.mts | services/company-web/*.js | services/company-web/*.mjs)
          # 削除されたファイルは related に渡せないため除く
          [[ -f "$f" ]] && targets+=("${f#services/company-web/}")
          ;;
      esac
    done <<<"$changed"
  fi

  if [[ "$run_all" == true ]]; then
    run_vitest_in services/company-web run
  elif [[ ${#targets[@]} -gt 0 ]]; then
    run_vitest_in services/company-web related "${targets[@]}" --run --passWithNoTests
  else
    log "company-web にテスト対象のコード変更が無いため、test は実行しません。"
  fi
}

RAN_ANY=false

if [[ "$WEB_CHANGED" == true ]]; then
  RAN_ANY=true
  run_stage_in services/company-web "format" pnpm run format
  run_stage_in services/company-web "lint" pnpm run lint
  run_web_tests
fi

if [[ "$API_CHANGED" == true ]]; then
  RAN_ANY=true
  for tool in black isort ruff; do
    if ! command -v "$tool" >/dev/null 2>&1; then
      err "${tool} が見つかりません。external-api の変更には Python の整形ツールが必要です。"
      err "services/external-api で pip install -r requirements-dev.txt を実行してください。"
      exit 1
    fi
  done
  run_stage_in services/external-api "black" black --check --diff --line-length 79 --skip-string-normalization .
  run_stage_in services/external-api "isort" isort --check --diff --profile black .
  run_stage_in services/external-api "ruff" ruff check .
fi

if [[ "$RAN_ANY" == false ]]; then
  log "company-web / external-api の変更が無いため、diff-inspect 以外に実行するゲートはありません。"
  exit 0
fi

log "全ステージ成功。PR 作成に進んでよい状態です。"

# format による差分が残っていれば注意喚起（コミット漏れ防止）
if ! git diff --quiet; then
  log "注意: format による未コミットの差分があります。コミットに含めてください。"
fi
