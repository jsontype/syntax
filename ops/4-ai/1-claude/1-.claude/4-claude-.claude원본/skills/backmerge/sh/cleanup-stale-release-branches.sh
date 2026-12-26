#!/usr/bin/env bash
# /backmerge 用ヘルパー: リモート同期 + stale ローカル release/* 掃除。
#   1. git fetch <remote> --prune でリモート追跡 ref を最新化（stale 判定の前提）
#   2. main にマージ済みかつリモートに対応 ref が存在しないローカルの release/* を削除
#
# 元はインラインの `while; do; if; done` 複合コマンドだったが、
# Claude Code の bash AST パーサが複合構造を扱えず許可ダイアログにフォールバックするため
# スクリプトに切り出した。
#
# 使い方:
#   bash .claude/skills/backmerge/sh/cleanup-stale-release-branches.sh
#   （backmerge.sh から同ディレクトリ内のヘルパーとして呼び出される）
#
# 環境変数（任意）: REMOTE（既定 origin） / MAIN_BRANCH（既定 main）
#
# 終了コード: 0 正常 / 非0 は致命（git 外・fetch 失敗）。
# ※ 個別ブランチの削除失敗は警告のみで非致命（exit には影響しない）。

set -euo pipefail

REMOTE="${REMOTE:-origin}"
MAIN_BRANCH="${MAIN_BRANCH:-main}"

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "エラー: git リポジトリ外で実行されました。" >&2
  exit 1
fi

# リモート同期（失敗は致命: 古い追跡 ref で stale 判定すると誤削除しうるため）
echo "==> git fetch ${REMOTE} --prune"
git fetch "$REMOTE" --prune

remote_refs=$(git branch -r)

deleted=()
skipped_remote=()

while IFS= read -r raw; do
  # `git branch` 出力先頭の "* " や "  " を除去
  branch=${raw#"${raw%%[![:space:]]*}"}
  branch=${branch#\* }
  [ -z "$branch" ] && continue

  case "$branch" in
    release/*) ;;
    *) continue ;;
  esac

  if printf '%s\n' "$remote_refs" | grep -qE "^[[:space:]]*${REMOTE}/${branch}\$"; then
    skipped_remote+=("$branch")
    continue
  fi

  if git branch -d "$branch" >/dev/null 2>&1; then
    deleted+=("$branch")
  else
    echo "  ! $branch の削除に失敗しました（未マージの差分が残っている可能性）" >&2
  fi
done < <(git branch --merged "$MAIN_BRANCH")

if [ "${#deleted[@]}" -eq 0 ]; then
  echo "削除対象のローカル release/* ブランチはありません。"
else
  echo "削除したローカル release/* ブランチ: ${#deleted[@]} 件"
  printf '  - %s\n' "${deleted[@]}"
fi

if [ "${#skipped_remote[@]}" -gt 0 ]; then
  echo "リモートに存在するためスキップ: ${#skipped_remote[@]} 件"
fi
