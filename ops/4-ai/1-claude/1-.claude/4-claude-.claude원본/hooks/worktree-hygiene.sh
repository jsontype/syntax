#!/usr/bin/env bash
# Stop hook: origin/main に取り込み済みのブランチを掴んだままの worktree を 1 行で知らせる。
#
# 目的: agent の worktree がブランチを掴み続け、ユーザーの git checkout が
#       'already checked out' で失敗する事故（実測 7 件）に気づける状態を作る。
#
# 方針:
#   - 毎ターン走るため gh やネットワークは使わず、ローカルの ref 操作だけで判定する
#   - 報告のみ。detach も削除も行わない（破壊的操作は /cleanup-branches を打った時だけ）
#   - 対象 0 件なら完全に無音
#   - git リポジトリ外 / origin/main 未取得 / その他の失敗では黙って exit 0
#
# 出力: jq で hook の JSON を組み立て、共通フィールド systemMessage に 1 行を入れる
#       （Stop hook は additionalContext を持たないため使わない）。jq が無い場合は
#       標準出力に人が読める 1 行を出す。いずれも exit 0。

set -uo pipefail

exit_quietly() { exit 0; }

git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit_quietly
git rev-parse --verify -q origin/main >/dev/null 2>&1 || exit_quietly

MAIN_WORKTREE="$(git worktree list --porcelain 2>/dev/null | awk '/^worktree /{ print substr($0, 10); exit }')"

stale_branches=""
stale_count=0

wt_path=""
while IFS= read -r line; do
  case "$line" in
    "worktree "*) wt_path="${line#worktree }" ;;
    "branch "*)
      branch="${line#branch }"
      branch="${branch#refs/heads/}"

      # 主作業ツリー / main / master / release/* は対象外
      [[ "$wt_path" == "$MAIN_WORKTREE" ]] && continue
      case "$branch" in
        main | master | release/*) continue ;;
      esac

      # このリポジトリは merge commit 方式のため ancestor 判定で取り込み済みが分かる
      if git merge-base --is-ancestor "refs/heads/${branch}" origin/main 2>/dev/null; then
        stale_count=$((stale_count + 1))
        if [[ "$stale_count" -le 3 ]]; then
          stale_branches="${stale_branches:+${stale_branches}, }${branch}"
        fi
      fi
      ;;
  esac
done < <(git worktree list --porcelain 2>/dev/null)

[[ "$stale_count" -eq 0 ]] && exit_quietly

if [[ "$stale_count" -gt 3 ]]; then
  stale_branches="${stale_branches} ほか$((stale_count - 3))本"
fi

message="[worktree] origin/main 取り込み済みのブランチを掴んだ worktree が ${stale_count} 本あります（${stale_branches}）。/cleanup-branches で片付けられます。"

if command -v jq >/dev/null 2>&1; then
  jq -n --arg message "$message" '{ systemMessage: $message }'
else
  printf '%s\n' "$message"
fi

exit 0
