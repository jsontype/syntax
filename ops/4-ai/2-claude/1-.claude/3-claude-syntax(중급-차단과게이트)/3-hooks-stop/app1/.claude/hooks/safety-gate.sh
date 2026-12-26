#!/usr/bin/env bash
# safety-gate.sh — PreToolUse 훅. 위험한 명령과 비밀 파일 접근을 실행 전에 막는다.
#
# Claude 가 Bash / Edit / Write 도구를 쓰려고 할 때마다 실행된다.
#   입력 : stdin 으로 JSON 이 들어온다 (tool_name, tool_input.command, tool_input.file_path)
#   출력 : 막거나 물을 때만 JSON 한 줄을 stdout 에 쓴다. 통과시킬 때는 아무것도 쓰지 않는다.
#          종료 코드는 항상 0 이다.
#
# 막는 것
#   Bash         : --no-verify / git add -A · --all · . / 강제 push / 기본 브랜치로 push /
#                  git reset --hard / 셸로 비밀 파일 읽기(cat .env 등) / --base 없는 gh pr create
#   Edit · Write : 비밀 파일(.env, *.pem, *.key)은 거부한다. 검사 설정 파일은 사람에게 묻는다.
#
# 원칙
#   - jq 가 없으면 아무것도 하지 않고 통과시킨다. 훅이 고장 나서 작업 전체가 멈추면 안 된다.
#   - 네트워크를 쓰지 않는다. 도구를 쓸 때마다 실행되므로 느리면 안 된다.
#   - 끄는 방법은 환경변수 SAFETY_GATE=off 하나뿐이다.
#   - 거부 이유에는 「다음에 할 행동」을 같이 적는다.

set -uo pipefail

[[ "${SAFETY_GATE:-on}" == "off" ]] && exit 0
command -v jq >/dev/null 2>&1 || exit 0

input="$(cat)"
tool="$(printf '%s' "$input" | jq -r '.tool_name // ""' 2>/dev/null)" || exit 0

# decide <deny|ask> <이유> : 결정을 JSON 으로 내보내고 끝낸다
decide() {
  jq -cn --arg d "$1" --arg r "$2" \
    '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:$d,permissionDecisionReason:$r}}'
  exit 0
}

if [[ "$tool" == "Edit" || "$tool" == "Write" ]]; then
  path="$(printf '%s' "$input" | jq -r '.tool_input.file_path // ""' 2>/dev/null)" || exit 0
  name="${path##*/}"
  case "$name" in
    .env | .env.* | *.pem | *.key)
      decide deny "비밀 파일(${name})은 고치지 않는다. 다음 행동: 필요한 값의 이름만 사용자에게 알리고, 값은 사용자가 직접 넣게 한다."
      ;;
    .eslintrc* | eslint.config.* | tsconfig*.json | lefthook.yml)
      decide ask "검사 설정 파일(${name})을 고치려 한다. 검사를 약하게 만드는 변경이 아닌지 사람이 확인한다."
      ;;
  esac
  exit 0
fi

[[ "$tool" == "Bash" ]] || exit 0
cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // ""' 2>/dev/null)" || exit 0
[[ -n "$cmd" ]] || exit 0

# has <정규식> : 명령 문자열에 그 모양이 있는가
has() { printf '%s' "$cmd" | grep -qE -- "$1"; }

if has '(^|[[:space:]])--no-verify([[:space:]]|$)'; then
  decide deny "--no-verify 는 쓰지 않는다. 다음 행동: 커밋 훅의 출력을 읽고 원인을 고친 뒤 다시 커밋한다."
fi

if has 'git[[:space:]]+add[[:space:]]+(-A|--all|\.)([[:space:]]|$)'; then
  decide deny "git add -A / --all / . 은 쓰지 않는다. 다음 행동: git add -- <파일> 로 이번 작업의 파일만 올린다."
fi

if has 'git[[:space:]]+push([[:space:]].*)?[[:space:]](--force|-f|--force-with-lease)([[:space:]=]|$)'; then
  decide deny "강제 push 는 하지 않는다. 다음 행동: 원격이 앞서 있으면 그 사실을 사용자에게 알리고 지시를 기다린다."
fi

if has 'git[[:space:]]+push([[:space:]].*)?[[:space:]:](main|master)([[:space:]]|$)'; then
  decide deny "기본 브랜치로 직접 push 하지 않는다. 다음 행동: 작업 브랜치를 push 하고 PR 을 만든다."
fi

if has 'git[[:space:]]+reset[[:space:]]+--hard'; then
  decide deny "git reset --hard 는 저장하지 않은 작업을 지운다. 다음 행동: 되돌릴 범위를 사용자에게 확인한다."
fi

if has '(^|[[:space:];|&])(cat|less|more|head|tail|grep|sed|awk|cp|mv|source|\.)[[:space:]]([^;|&]*[[:space:]/])?\.env(\.[A-Za-z0-9_-]+)?([[:space:];|&]|$)'; then
  decide deny "셸 명령으로 .env 를 읽거나 옮기지 않는다. 다음 행동: 필요한 변수의 이름만 사용자에게 묻는다."
fi

if has 'gh[[:space:]]+pr[[:space:]]+create' && ! has '(^|[[:space:]])(--base|-B)([[:space:]=]|$)'; then
  decide deny "gh pr create 에 --base 가 없다. 다음 행동: 어느 브랜치로 들어갈 PR 인지 --base <브랜치> 로 적는다."
fi

exit 0
