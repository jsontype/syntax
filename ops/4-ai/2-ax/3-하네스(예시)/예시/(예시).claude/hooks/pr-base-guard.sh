#!/usr/bin/env bash
# PreToolUse(Bash) hook: `gh pr create` --base가 없으면 거부한다.
#
# 목적: base가 지정되지 않은 PR은 main에 생성된다. 기능 변경이 main에 들어가면
# release/YYYYMMDD QA를 건너뛰고 본격적으로 진행하기 위해 base 명시를 강제한다.
#
# 판정은 "--base / -B가 있는지"만. 어떤 base가 올바른지는
# .claude/skills/pr/sh/pr-base.sh 가 차이점으로부터 판정합니다(이 훅은 cwd에 의존하지 않습니다).
#
# 출력: 거부할 때만 JSON을 반환한다. 그 외에는 무음으로 exit 0.

set -uo pipefail

input="$(cat)"
command -v jq >/dev/null 2>&1 || exit 0

cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // ""' 2>/dev/null)" || exit 0
[[ -z "$cmd" ]] && exit 0

case "$cmd" in
  *"gh pr create"*) ;;
  *) exit 0 ;;
esac

if printf '%s' "$cmd" | grep -qE '(^|[[:space:]])(--base|-B)([[:space:]=]|$)'; then
  exit 0
fi

read -r -d '' reason <<'REASON' || true
gh pr create에 --base가 없습니다. base 미지정 PR은 main에 생성됩니다.

  실제 운영에 반영되지 않는 변경 사항만（*.md / docs / .claude / .github / 테스트 / stories）→ --base main
  본격적으로 적용할 변경 사항(src·prisma·infra·의존성 및 빌드 설정)→ --base release/YYYYMMDD(QA 필수)

판정 및 권장 base:
  bash .claude/skills/pr/sh/pr-base.sh --base <예정 base>
어떤 release로 할지 정해지지 않은 경우에는, 사용자에게 1줄로 확인한 후 생성해 주세요.
REASON

jq -n --arg r "$reason" '{
  hookSpecificOutput: {
    hookEventName: "PreToolUse",
    permissionDecision: "deny",
    permissionDecisionReason: $r
  }
}'
exit 0
