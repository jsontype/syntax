#!/usr/bin/env bash
# SessionStart hook: 현재 git 브랜치와 변경 상황을 context 에 주입한다.
# git 리포지터리 밖에서는 아무것도 출력하지 않고 exit 0.

set -eu

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  exit 0
fi

branch=$(git branch --show-current 2>/dev/null || echo "")
status=$(git status --short 2>/dev/null || echo "")

if [ -z "$status" ]; then
  status="(변경 없음)"
fi

jq -n \
  --arg branch "$branch" \
  --arg status "$status" \
  '{
    hookSpecificOutput: {
      hookEventName: "SessionStart",
      additionalContext: ("[git] 현재 브랜치: " + $branch + "\n[git] git status --short:\n" + $status)
    }
  }'
