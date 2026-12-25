#!/usr/bin/env bash
# post-edit-check.sh — PostToolUse 훅. Claude 가 .js 파일을 고친 직후에 문법 검사를 돌린다.
#
#   입력 : stdin 으로 JSON 이 들어온다 (tool_input.file_path)
#   출력 : 문법 오류가 있을 때만 JSON 한 줄. additionalContext 의 글이 Claude 에게 전달된다.
#          오류가 없으면 아무것도 쓰지 않는다. 종료 코드는 항상 0 이다.
#
# PostToolUse 는 도구가 이미 실행된 뒤에 돈다. 막을 수는 없고, 결과를 알려 줄 수만 있다.

set -uo pipefail

command -v jq >/dev/null 2>&1 || exit 0
command -v node >/dev/null 2>&1 || exit 0

input="$(cat)"
path="$(printf '%s' "$input" | jq -r '.tool_input.file_path // ""' 2>/dev/null)" || exit 0

case "$path" in
  *.js) ;;
  *) exit 0 ;;
esac
[[ -f "$path" ]] || exit 0

if ! result="$(node --check "$path" 2>&1 | tr -d '\r')"; then
  message="방금 고친 파일에 문법 오류가 있다: ${path}
$(printf '%s\n' "$result" | head -n 8)
다음 행동: 이 오류를 먼저 고친 뒤 다음 작업으로 간다."
  jq -cn --arg c "$message" '{hookSpecificOutput:{hookEventName:"PostToolUse",additionalContext:$c}}'
fi
exit 0
