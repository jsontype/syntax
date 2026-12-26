#!/usr/bin/env bash
# /pr 用: PR の base ブランチを決めるための分類と照合。
#
#   1. 今回の差分に含まれるファイルを「本番に出るもの / 出ないもの」に分類する
#   2. open な release/* を日付順に並べ、推奨 base を出す
#   3. --base <branch> を渡すと、その base でよいかを判定する（不適切なら終了コード 2）
#
# 使い方:
#   bash .claude/skills/pr/sh/pr-base.sh                        # 分類と推奨 base を表示
#   bash .claude/skills/pr/sh/pr-base.sh --base release/20260915  # 予定の base を判定
#
# 分類（本番に出ないもの = main に出してよいもの）:
#   *.md / docs/ / .claude/ / .github/ / .vscode/ / .cursor/
#   *.test.* / *.spec.* / __tests__/ / e2e/ / *.stories.*
#   これ以外はすべて「本番に出るもの」。base は release/YYYYMMDD（QA 必須）。
#
# どの release を選ぶかは機械では決まらない。以下の順で決めて、迷ったらユーザーに 1 行で確認する:
#   1. ユーザー / issue がリリース日を指定していればそれ
#   2. 既存不具合の修正は、修正対象のコードが存在する最も手前のブランチ
#   3. 指定が無ければ日付が最も手前の open な release（後続の release には backmerge で伝わる）
#
# 終了コード:
#   0  --base 未指定、または --base が分類と整合している
#   2  --base が不適切（本番に出る変更を main へ出す / 存在しないブランチ 等）
#   1  実行エラー（git リポジトリ外・origin 未取得 等）
#
# 環境変数: REMOTE(既定 origin) / MAIN_BRANCH(既定 main) / NO_FETCH=1 で fetch を抑止

set -uo pipefail

REMOTE="${REMOTE:-origin}"
MAIN_BRANCH="${MAIN_BRANCH:-main}"
INTENDED_BASE=""

log() { printf '\033[1;34m[pr-base]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[pr-base:warn]\033[0m %s\n' "$*"; }
err() { printf '\033[1;31m[pr-base:error]\033[0m %s\n' "$*" >&2; }

usage() {
  awk 'NR==1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "$0"
  exit "${1:-0}"
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --base | -B)
      if [[ $# -lt 2 ]]; then
        err "--base にはブランチ名が必要です。"
        exit 1
      fi
      INTENDED_BASE="${2#origin/}"
      shift 2
      ;;
    --base=*)
      INTENDED_BASE="${1#--base=}"
      INTENDED_BASE="${INTENDED_BASE#origin/}"
      shift
      ;;
    -h | --help) usage 0 ;;
    *)
      err "不明な引数: $1"
      usage 1
      ;;
  esac
done

case "$INTENDED_BASE" in
  live_*)
    err "--base $INTENDED_BASE は不可。本番ブランチへ直接 PR を出さない。"
    exit 2
    ;;
esac

git rev-parse --is-inside-work-tree >/dev/null 2>&1 || {
  err "git リポジトリの中で実行してください。"
  exit 1
}

if [[ -z "${NO_FETCH:-}" ]]; then
  git fetch "$REMOTE" --prune -q 2>/dev/null || warn "git fetch に失敗しました（ローカルの ref で判定します）。"
fi

MAIN_REF="$REMOTE/$MAIN_BRANCH"
git rev-parse --verify -q "$MAIN_REF" >/dev/null || {
  err "$MAIN_REF が見つかりません。"
  exit 1
}

# ---- 長命ブランチの一覧（release は日付順 = 手前が先） ----
RELEASES="$(git for-each-ref --format='%(refname:short)' "refs/remotes/$REMOTE/release/*" 2>/dev/null | sed "s#^$REMOTE/##" | sort)"
NEAREST_RELEASE="$(printf '%s\n' "$RELEASES" | sed '/^$/d' | head -1)"

# ---- 差分の基準を決める（--base 指定 > HEAD に最も近い長命ブランチ） ----
resolve_ref() {
  if git rev-parse --verify -q "$REMOTE/$1" >/dev/null; then
    printf '%s\n' "$REMOTE/$1"
  elif git rev-parse --verify -q "$1" >/dev/null; then
    printf '%s\n' "$1"
  fi
}

DIFF_BASE_REF=""
if [[ -n "$INTENDED_BASE" ]]; then
  DIFF_BASE_REF="$(resolve_ref "$INTENDED_BASE")"
  if [[ -z "$DIFF_BASE_REF" ]]; then
    err "指定された base が見つかりません: $INTENDED_BASE"
    exit 2
  fi
else
  best_count=""
  while IFS= read -r candidate; do
    [[ -z "$candidate" ]] && continue
    ref="$(resolve_ref "$candidate")"
    [[ -z "$ref" ]] && continue
    mb="$(git merge-base "$ref" HEAD 2>/dev/null)" || continue
    count="$(git rev-list --count "$mb..HEAD" 2>/dev/null)" || continue
    if [[ -z "$best_count" ]] || ((count < best_count)); then
      best_count="$count"
      DIFF_BASE_REF="$ref"
    fi
  done <<EOF
$MAIN_BRANCH
$RELEASES
EOF
  [[ -z "$DIFF_BASE_REF" ]] && DIFF_BASE_REF="$MAIN_REF"
fi

MERGE_BASE="$(git merge-base "$DIFF_BASE_REF" HEAD 2>/dev/null || git rev-parse HEAD)"

# ---- 変更ファイル（コミット済み + 作業ツリー + 未追跡） ----
CHANGED="$(
  {
    git diff --name-only "$MERGE_BASE" HEAD --
    git diff --name-only HEAD --
    git diff --name-only --cached HEAD --
    git ls-files --others --exclude-standard
  } 2>/dev/null | sed '/^$/d' | sort -u
)"

is_safe() {
  case "$1" in
    *.md | docs/* | */docs/* | .claude/* | */.claude/* | .github/* | */.github/* | .vscode/* | .cursor/*) return 0 ;;
    *.test.* | *.spec.* | */__tests__/* | e2e/* | */e2e/* | *.stories.*) return 0 ;;
  esac
  return 1
}

SAFE_FILES=""
PROD_FILES=""
while IFS= read -r f; do
  [[ -z "$f" ]] && continue
  if is_safe "$f"; then
    SAFE_FILES="${SAFE_FILES}${f}"$'\n'
  else
    PROD_FILES="${PROD_FILES}${f}"$'\n'
  fi
done <<EOF
$CHANGED
EOF

count_lines() { printf '%s' "$1" | sed '/^$/d' | wc -l | tr -d ' '; }
SAFE_COUNT="$(count_lines "$SAFE_FILES")"
PROD_COUNT="$(count_lines "$PROD_FILES")"

# ---- 出力 ----
log "差分の基準: $DIFF_BASE_REF （merge-base $(git rev-parse --short "$MERGE_BASE")）"
log "変更ファイル: 本番に出る $PROD_COUNT 件 / 出ない $SAFE_COUNT 件"

if [[ "$PROD_COUNT" != "0" ]]; then
  printf '%s' "$PROD_FILES" | sed '/^$/d' | head -20 | sed 's/^/    [本番] /'
  if ((PROD_COUNT > 20)); then
    printf '    [本番] ... 他 %s 件\n' "$((PROD_COUNT - 20))"
  fi
fi

if [[ -n "$RELEASES" ]]; then
  log "open な release（日付が手前のものから）:"
  while IFS= read -r r; do
    [[ -z "$r" ]] && continue
    ahead="$(git rev-list --count "$MAIN_REF..$REMOTE/$r" 2>/dev/null || echo '?')"
    last="$(git log -1 --format='%ci' "$REMOTE/$r" 2>/dev/null | cut -d' ' -f1)"
    printf '    %-22s main から %5s commits / 最終コミット %s\n' "$r" "$ahead" "$last"
  done <<EOF
$RELEASES
EOF
fi

if [[ "$PROD_COUNT" == "0" ]]; then
  RECOMMENDED="$MAIN_BRANCH"
  log "推奨 base: $MAIN_BRANCH （本番に出るファイルが無い）"
else
  RECOMMENDED="${NEAREST_RELEASE:-$MAIN_BRANCH}"
  log "推奨 base: ${NEAREST_RELEASE:-（release が無い）} （本番に出る変更は release で QA を通す）"
  log "  ユーザー / issue がリリース日を指定している場合・修正対象が後続 release にしか無い場合はそちらを選ぶ。"
fi

# ---- 既存 PR の base を参考表示 ----
CURRENT_BRANCH="$(git branch --show-current 2>/dev/null || true)"
if [[ -n "$CURRENT_BRANCH" ]] && command -v gh >/dev/null 2>&1; then
  PR_INFO="$(gh pr view "$CURRENT_BRANCH" --json number,baseRefName,url --jq '"#\(.number) base:\(.baseRefName) \(.url)"' 2>/dev/null || true)"
  [[ -n "$PR_INFO" ]] && log "このブランチの既存 PR: $PR_INFO"
fi

# ---- 判定 ----
if [[ -z "$INTENDED_BASE" ]]; then
  log "PR 作成時は base を明示する: gh pr create --draft --base $RECOMMENDED ..."
  exit 0
fi

if [[ "$PROD_COUNT" != "0" && "$INTENDED_BASE" == "$MAIN_BRANCH" ]]; then
  err "本番に出る変更 $PROD_COUNT 件があるため --base $MAIN_BRANCH は不可。"
  err "release/YYYYMMDD に出して QA を通す（対象リリースが不明ならユーザーに 1 行で確認する）。"
  exit 2
fi

if [[ "$PROD_COUNT" == "0" && "$INTENDED_BASE" != "$MAIN_BRANCH" ]]; then
  warn "本番に出るファイルが無いため $MAIN_BRANCH で足りる（$INTENDED_BASE でも害は無い）。"
fi

if [[ "$PROD_COUNT" != "0" && -n "$NEAREST_RELEASE" && "$INTENDED_BASE" != "$NEAREST_RELEASE" ]]; then
  warn "$INTENDED_BASE は最も手前の release（${NEAREST_RELEASE}）ではない。直近リリースに載せる変更なら $NEAREST_RELEASE を選ぶ。"
fi

log "base: $INTENDED_BASE で PR を作成してよい。"
exit 0
