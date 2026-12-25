#!/usr/bin/env bash
# stop-gate.sh — Stop 훅. 코드가 바뀌었는데 테스트가 깨진 채로는 Claude 가 일을 끝내지 못하게 한다.
#
# Claude 가 답을 끝내려 할 때마다 실행된다.
#   입력 : stdin 으로 JSON 이 들어온다 (stop_hook_active)
#   출력 : 막을 때만 JSON 한 줄 {"decision":"block","reason":"..."} 을 쓴다.
#          reason 이 Claude 에게 전달되고, Claude 는 끝내지 않고 계속 일한다.
#          통과시킬 때는 아무것도 쓰지 않는다. 종료 코드는 항상 0 이다.
#
# 원칙
#   - stop_hook_active 가 true 면 바로 통과시킨다. 이 훅이 이미 한 번 막은 뒤라는 뜻이다(무한 반복 방지).
#   - 바뀐 .js 파일이 없으면 테스트를 돌리지 않는다. 답할 때마다 실행되므로 가벼워야 한다.
#   - 네트워크를 쓰지 않는다.
#   - 끄는 방법은 환경변수 STOP_GATE=off 하나뿐이다.

set -uo pipefail

[[ "${STOP_GATE:-on}" == "off" ]] && exit 0
command -v jq >/dev/null 2>&1 || exit 0
command -v node >/dev/null 2>&1 || exit 0

input="$(cat)"
active="$(printf '%s' "$input" | jq -r '.stop_hook_active // false' 2>/dev/null)" || exit 0
[[ "$active" == "true" ]] && exit 0

git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0
cd "$(git rev-parse --show-toplevel)" || exit 0

changed="$(git status --short -- '*.js' 2>/dev/null)"
[[ -n "$changed" ]] || exit 0

if ! output="$(node --test 2>&1 | tr -d '\r')"; then
  # 실패한 테스트 부분만 추린다. 그 표시가 없으면 마지막 10줄을 쓴다.
  summary="$(printf '%s\n' "$output" | sed -n '/failing tests:/,$p' | head -n 10)"
  [[ -n "$summary" ]] || summary="$(printf '%s\n' "$output" | tail -n 10)"
  reason="코드가 바뀌었는데 테스트가 실패한다. 끝내기 전에 코드를 고친다(테스트를 지우거나 건너뛰지 않는다).
${summary}"
  jq -cn --arg r "$reason" '{decision:"block",reason:$r}'
fi
exit 0
