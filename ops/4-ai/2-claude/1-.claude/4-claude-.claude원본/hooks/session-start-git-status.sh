#!/usr/bin/env bash
# SessionStart hook: 現在の git ブランチと変更状況を context に注入する。
# git リポジトリ外では何も出力せず exit 0。

set -eu

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  exit 0
fi

branch=$(git branch --show-current 2>/dev/null || echo "")
status=$(git status --short 2>/dev/null || echo "")

if [ -z "$status" ]; then
  status="(変更なし)"
fi

jq -n \
  --arg branch "$branch" \
  --arg status "$status" \
  '{
    hookSpecificOutput: {
      hookEventName: "SessionStart",
      additionalContext: ("[git] 現在のブランチ: " + $branch + "\n[git] git status --short:\n" + $status)
    }
  }'
