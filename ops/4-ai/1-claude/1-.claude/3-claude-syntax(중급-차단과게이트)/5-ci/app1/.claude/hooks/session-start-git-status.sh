#!/usr/bin/env bash
# session-start-git-status.sh — SessionStart 훅. 세션이 시작될 때 git 상태를 Claude 에게 알려 준다.
#
#   출력 : JSON 한 줄. additionalContext 에 넣은 글이 Claude 의 컨텍스트에 들어간다.
#          git 저장소가 아니거나 jq 가 없으면 아무것도 쓰지 않는다. 종료 코드는 항상 0 이다.
#
# 넣는 것 : 지금 브랜치, 바뀐 파일 목록(최대 20줄), 기본 브랜치에 있을 때의 주의 한 줄

set -uo pipefail

command -v jq >/dev/null 2>&1 || exit 0
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0

branch="$(git branch --show-current 2>/dev/null || true)"
status="$(git status --short 2>/dev/null | head -n 20)"
[[ -n "$status" ]] || status="(바뀐 파일 없음)"

context="[git] 지금 브랜치: ${branch:-(없음)}
[git] 바뀐 파일(최대 20줄):
${status}"

if [[ "$branch" == "main" || "$branch" == "master" ]]; then
  context="${context}
[git] 기본 브랜치에 있다. 코드를 고치기 전에 작업 브랜치를 만든다."
fi

jq -cn --arg c "$context" '{hookSpecificOutput:{hookEventName:"SessionStart",additionalContext:$c}}'
exit 0
