#!/usr/bin/env bash
# PreToolUse(Bash) hook: git 훅(pre-commit / pre-push)을 우회하는 명령을 거부한다.
#
# 목적: lint·테스트가 실패했을 때 AI 가 --no-verify 로 검증을 건너뛰고 커밋·푸시하는 것을 막는다.
#   예시: lint 가 실패하자 AI 가 --no-verify 로 커밋하려 한다 → 이 훅이 거부한다.
#   이 훅은 1차 방어선일 뿐이다. 빠져나간 경우는 CI 와 브랜치 보호가 막는다.
#
# 거부 대상:
#   1. git ... --no-verify            (commit / push / merge 등)
#   2. git commit -n                  (-n 은 commit 에서 --no-verify 의 단축형. -anm 같은 묶음도 포함)
#   3. HUSKY=0 git ...                (husky 비활성화)
#   4. core.hooksPath 변경            (git -c core.hooksPath=... / git config core.hooksPath ...)
#
# 판정은 따옴표 안의 문자열을 지운 뒤에 한다(커밋 메시지에 "--no-verify" 라고 적은 것은 통과).
#
# 출력: 거부할 때만 JSON 을 반환한다. 그 외에는 무음으로 exit 0.

set -uo pipefail

input="$(cat)"
command -v jq >/dev/null 2>&1 || exit 0

cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // ""' 2>/dev/null)" || exit 0
[[ -z "$cmd" ]] && exit 0

case "$cmd" in
  *git*) ;;
  *) exit 0 ;;
esac

# 따옴표로 감싼 부분(커밋 메시지 등)을 제거한다.
stripped="$(printf '%s' "$cmd" | sed -E "s/\"[^\"]*\"//g; s/'[^']*'//g")"

found=""

if printf '%s' "$stripped" | grep -qE '(^|[[:space:]])--no-verify([[:space:]=]|$)'; then
  found="--no-verify"
elif printf '%s' "$stripped" | grep -qE '(^|[[:space:]])HUSKY=0([[:space:]]|$)'; then
  found="HUSKY=0"
elif printf '%s' "$stripped" | grep -qiE 'core\.hookspath'; then
  found="core.hooksPath 변경"
else
  # git commit 의 단축 플래그 -n 은 명령 단위(&& || ; | 로 구분)로 본다.
  # git push -n(dry-run) / git merge -n(no-stat) 은 우회가 아니므로 commit 만 대상.
  while IFS= read -r segment; do
    if printf '%s' "$segment" | grep -qE '(^|[[:space:]])git([[:space:]].*)?[[:space:]]commit([[:space:]]|$)' \
      && printf '%s' "$segment" | grep -qE '[[:space:]]-[a-zA-Z]*n[a-zA-Z]*([[:space:]]|$)'; then
      found="git commit -n"
      break
    fi
  done < <(printf '%s\n' "$stripped" | sed -E 's/(&&|\|\||;|\|)/\n/g')
fi

[[ -z "$found" ]] && exit 0

read -r -d '' reason <<'REASON' || true
git 훅 우회는 금지되어 있습니다.

  훅이 실패했다면 우회하지 말고 원인을 고쳐 주세요.
    lint 실패        → pnpm lint 로 확인하고 코드를 수정
    type-check 실패  → pnpm type-check 로 확인하고 수정
    테스트 실패      → 실패한 테스트를 고치거나, 테스트가 틀렸다면 그 근거를 사용자에게 설명

  스스로 고칠 수 없거나 훅 자체가 잘못되었다고 판단되면, 우회하지 말고 사용자에게 상황을 보고해 주세요.
REASON

jq -n --arg r "$reason" --arg f "$found" '{
  hookSpecificOutput: {
    hookEventName: "PreToolUse",
    permissionDecision: "deny",
    permissionDecisionReason: ("검출: " + $f + "\n" + $r)
  }
}'
exit 0
