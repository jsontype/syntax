#!/usr/bin/env bash
# PR 보고 줄을 링크가 깨지지 않는 형태로 출력한다. 출력을 그대로 사용자에게 보내는 보고에 붙여 넣는다.
#
# 사용법:
#   bash .claude/skills/pr/sh/pr-report.sh                  # 현재 브랜치의 PR
#   bash .claude/skills/pr/sh/pr-report.sh 2557 2558        # PR 번호·브랜치명·URL을 여러 개 지정
#
# 출력 형식 (PR 1건당 2줄):
#   #2557 Draft / base: release/20260915 ← fix/xxx / fix(security): 〜
#   https://github.com/company1/app1/pull/2557
#
# URL을 반드시 줄 끝에 단독으로 두기 위한 script.
# URL 바로 뒤에 （Draft）·**·전각 괄호·일본어 문장·구두점을 붙이면,
# 터미널이 그것들을 URL의 일부로 해석해서 링크가 404가 된다.
# 상태·base·제목은 URL 앞 줄에 둔다.
#
# 종료 코드: 0 정상 / 1 PR을 찾을 수 없음·gh가 없음

set -uo pipefail

command -v gh >/dev/null 2>&1 || {
  printf '[pr-report:error] gh CLI를 찾을 수 없습니다.\n' >&2
  exit 1
}

TARGETS=("$@")
if [[ ${#TARGETS[@]} -eq 0 ]]; then
  branch="$(git branch --show-current 2>/dev/null || true)"
  if [[ -z "$branch" ]]; then
    printf '[pr-report:error] PR 번호나 브랜치명을 지정해 주세요.\n' >&2
    exit 1
  fi
  TARGETS=("$branch")
fi

status=0
for target in "${TARGETS[@]}"; do
  json="$(gh pr view "$target" --json number,title,baseRefName,headRefName,isDraft,state,url 2>/dev/null)" || {
    printf '[pr-report:error] PR을 찾을 수 없습니다: %s\n' "$target" >&2
    status=1
    continue
  }
  printf '%s\n' "$json" | jq -r '
    "#\(.number) " +
    (if .isDraft then "Draft" else .state end) +
    " / base: \(.baseRefName) ← \(.headRefName) / \(.title)",
    .url
  '
done

exit "$status"
