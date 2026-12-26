#!/usr/bin/env bash
# Main → Release 連鎖バックマージ
#
# main の変更を release/* ブランチへ日付順に連鎖マージし、進んだブランチだけ push する。
#   main → release/YYYYMMDD(最古) → release/YYYYMMDD → ... → release/YYYYMMDD(最新)
#
# 連鎖の起点は origin/main（ローカル main がワークツリーで checkout 済み／遅れていても
# 安全に取り込めるよう、リモート追跡 ref を直接マージ元にする）。2 番目以降は直前の
# release ブランチをマージ元にする。
#
# 「複合 bash を直接書くと Claude Code の AST パーサに弾かれ毎回許可ダイアログが出る」ため、
# 連鎖ロジックをスクリプトに切り出している（cleanup-stale-release-branches.sh と同じ理由）。
#
# 使い方:
#   bash .claude/skills/backmerge/sh/backmerge.sh
#
# 環境変数（任意）:
#   MAIN_BRANCH  マージ元の main ブランチ名（既定: main）
#   REMOTE       リモート名（既定: origin）
#
# 終了コード:
#   0  正常終了（マージ・push 完了、または取り込む差分なし）
#   1  前提エラー（git 外／追跡ファイルに未コミット変更あり／release ブランチなし 等）
#   3  コンフリクトで連鎖を中断（マージ進行中の状態で停止。手動解決が必要）
#
# GitHub Actions（.github/workflows/backmerge.yaml）からも同じスクリプトを実行する。
# GITHUB_STEP_SUMMARY があるときだけ、結果を job summary にも書く。

set -uo pipefail  # -e は使わない（merge 失敗を自前でハンドリングするため）

MAIN_BRANCH="${MAIN_BRANCH:-main}"
REMOTE="${REMOTE:-origin}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

die() {
  echo "エラー: $*" >&2
  exit 1
}

# job summary へ 1 引数 1 行で追記する。GitHub Actions の外では何もしない。
write_summary() {
  [ -n "${GITHUB_STEP_SUMMARY:-}" ] || return 0
  printf '%s\n' "$@" >>"$GITHUB_STEP_SUMMARY"
}

# 連鎖を途中で止めたときの job summary。
#   $1: 止まったブランチの添字  $2: 見出し  $3: 止まったブランチの結果欄
# 止まったブランチより後ろは、連鎖の性質上すべて未処理になる。
write_stop_summary() {
  local stopped="$1" heading="$2" result="$3" j
  write_summary "## backmerge: ${heading}" "" "| ブランチ | 結果 |" "|---|---|"
  for j in "${!BRANCHES[@]}"; do
    if [ "$j" -lt "$stopped" ]; then
      write_summary "| \`${BRANCHES[$j]}\` | ${RESULTS[$j]} |"
    elif [ "$j" -eq "$stopped" ]; then
      write_summary "| \`${BRANCHES[$j]}\` | **${result}** |"
    else
      write_summary "| \`${BRANCHES[$j]}\` | 未処理 |"
    fi
  done
  write_summary ""
}

# ---- 0. git リポジトリ内か確認 ------------------------------------------------
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || die "git リポジトリ外で実行されました。"

# ---- 1. 元のブランチを記録 ----------------------------------------------------
ORIGINAL="$(git symbolic-ref --short -q HEAD || true)"
[ -n "$ORIGINAL" ] || die "detached HEAD です。ブランチ上で実行してください。"

# ---- 2. 未コミットの変更チェック（追跡ファイルのみ。未追跡ファイルは許容） -----
if ! git diff --quiet || ! git diff --cached --quiet; then
  echo "エラー: 追跡ファイルに未コミットの変更があります。stash かコミットしてから再実行してください。" >&2
  git status --short >&2
  exit 1
fi

# ---- 3. リモート同期 + stale ローカル release/* 掃除 -------------------------
#   fetch --prune は cleanup スクリプト側で実施する（stale 判定の前提でもあるため統合）。
#   fetch 失敗は致命なのでヘルパーの非0終了はそのまま die する（ブランチ削除失敗は
#   ヘルパー内で警告どまり・非致命）。
echo "==> リモート同期 & stale ローカル release/* ブランチを掃除"
if ! REMOTE="$REMOTE" MAIN_BRANCH="$MAIN_BRANCH" bash "$SCRIPT_DIR/cleanup-stale-release-branches.sh"; then
  die "リモート同期 / stale ブランチ掃除に失敗しました（fetch 失敗の可能性）。"
fi

# ---- 4. 対象 release/* ブランチを日付順に列挙 ---------------------------------
BRANCHES=()
while IFS= read -r b; do
  [ -n "$b" ] && BRANCHES+=("$b")
done < <(git branch -r | grep "${REMOTE}/release/" | sed "s#${REMOTE}/##" | sed 's/^[[:space:]]*//' | sort -u)

if [ "${#BRANCHES[@]}" -eq 0 ]; then
  echo "release/* ブランチが存在しません。処理を終了します。"
  exit 0
fi

echo "==> 連鎖対象: ${MAIN_BRANCH}(${REMOTE}) → $(printf '%s ' "${BRANCHES[@]}")"

# ---- 5. ローカル main を可能なら最新化（best-effort・非致命的） ---------------
#   別ワークツリーで checkout 済み等で更新できない場合は黙ってスキップ。
#   実際のマージ元は常に ${REMOTE}/${MAIN_BRANCH} なので、これは利便性のための同期。
git fetch . "${REMOTE}/${MAIN_BRANCH}:${MAIN_BRANCH}" >/dev/null 2>&1 || true

# ---- 6. 連鎖バックマージ ------------------------------------------------------
PUSHED=()
UPTODATE=()
RESULTS=()
PREV=""

for i in "${!BRANCHES[@]}"; do
  BR="${BRANCHES[$i]}"
  if [ "$i" -eq 0 ]; then
    SRC="${REMOTE}/${MAIN_BRANCH}"
    SRC_LABEL="${MAIN_BRANCH}(${REMOTE})"
  else
    SRC="$PREV"
    SRC_LABEL="$PREV"
  fi

  echo ""
  echo "=== ${BR} ← ${SRC_LABEL} ==="

  if ! git checkout "$BR"; then
    write_stop_summary "$i" "checkout に失敗して中断" "checkout 失敗"
    git checkout "$ORIGINAL" >/dev/null 2>&1 || true
    die "${BR} の checkout に失敗しました（別ワークツリーで使用中の可能性）。"
  fi

  # 手順 3 で fetch 済みのリモート追跡 ref へ fast-forward する。
  # git pull はマージ対象を FETCH_HEAD（ワークツリー単位の可変ファイル）から取るため、
  # 同じワークツリーで別プロセスが fetch すると複数ヘッドを掴み、fatal で落ちる
  # （Cannot fast-forward to multiple branches）か、別ブランチ先端へ fast-forward しうる。
  # ref 名を直接指定するこの形なら FETCH_HEAD の状態に影響されない。
  if ! git merge --ff-only "${REMOTE}/${BR}"; then
    echo "${BR} を ${REMOTE}/${BR} へ fast-forward できませんでした。連鎖を中断します。" >&2
    echo "（${BR} に未 push のローカルコミットがある可能性があります）" >&2
    write_stop_summary "$i" "fast-forward できず中断" "${REMOTE}/${BR} へ fast-forward 不可"
    exit 3
  fi

  if git merge "$SRC" --no-edit; then
    : # マージ成功（fast-forward / merge commit / Already up to date）
  else
    echo "" >&2
    echo "!!! ${BR} へのマージでコンフリクトが発生しました。連鎖を中断します。" >&2
    echo "--- コンフリクトファイル ---" >&2
    CONFLICT_FILES="$(git diff --name-only --diff-filter=U)"
    printf '%s\n' "$CONFLICT_FILES" >&2
    echo "" >&2
    echo "現在 ${BR} 上でマージ進行中の状態です。次のいずれかで対応してください:" >&2
    echo "  [解決して継続] 手動でコンフリクトを解決 → git add <files> → git commit --no-edit" >&2
    echo "                 → git push ${REMOTE} ${BR} → 再度 backmerge.sh を実行（冪等）" >&2
    echo "  [中止]         git merge --abort && git checkout ${ORIGINAL}" >&2
    echo "" >&2
    echo "※ 連鎖の性質上、${BR} 以降のブランチは未処理です。" >&2
    write_stop_summary "$i" "コンフリクトで中断" "コンフリクト（\`${SRC_LABEL}\` を取り込めない）"
    write_summary "### コンフリクトしたファイル（\`${BR}\` ← \`${SRC_LABEL}\`）" ""
    while IFS= read -r f; do
      [ -n "$f" ] && write_summary "- \`${f}\`"
    done <<<"$CONFLICT_FILES"
    write_summary "" "自動解決はしていません。手元で \`/backmerge\` を実行し、コンフリクトを解決して push してください。"
    exit 3
  fi

  # push は origin より進んでいる場合のみ（no-op push を避ける）
  AHEAD="$(git rev-list --count "${REMOTE}/${BR}..${BR}" 2>/dev/null || echo 0)"
  if [ "${AHEAD:-0}" -gt 0 ]; then
    echo "--> ${BR} は ${REMOTE} より ${AHEAD} コミット先行。push します。"
    if ! git push "$REMOTE" "$BR"; then
      write_stop_summary "$i" "push に失敗して中断" "push 失敗（理由はジョブのログ）"
      git checkout "$ORIGINAL" >/dev/null 2>&1 || true
      die "${BR} の push に失敗しました。"
    fi
    PUSHED+=("$BR")
    RESULTS+=("push 済み（\`${SRC_LABEL}\` を取り込み）")
  else
    echo "--> ${BR} は ${REMOTE} と同じ（取り込む差分なし）。push 不要。"
    UPTODATE+=("$BR")
    RESULTS+=("差分なし")
  fi

  PREV="$BR"
done

# ---- 7. 元のブランチへ復帰 ----------------------------------------------------
echo ""
echo "==> 元のブランチ ${ORIGINAL} に戻ります"
git checkout "$ORIGINAL" || die "${ORIGINAL} への復帰に失敗しました。"

# ---- 8. 結果レポート ----------------------------------------------------------
echo ""
echo "==================== バックマージ結果 ===================="
echo "連鎖: ${MAIN_BRANCH}(${REMOTE}) → $(printf '%s → ' "${BRANCHES[@]}" | sed 's/ → $//')"
echo ""
echo "[push 済み（マージ反映）]"
if [ "${#PUSHED[@]}" -gt 0 ]; then printf '  - %s\n' "${PUSHED[@]}"; else echo "  (なし)"; fi
echo ""
echo "[差分なし（push 不要）]"
if [ "${#UPTODATE[@]}" -gt 0 ]; then printf '  - %s\n' "${UPTODATE[@]}"; else echo "  (なし)"; fi
echo "=========================================================="

write_stop_summary "${#BRANCHES[@]}" "完了" ""
