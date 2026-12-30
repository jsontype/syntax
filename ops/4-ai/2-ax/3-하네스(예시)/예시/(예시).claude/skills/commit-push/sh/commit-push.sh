#!/usr/bin/env bash
# /cm 용: 지정한 파일만 안전하게 커밋해 푸시한다.
#   1. pnpm format(커밋 전 정리. pre-commit hook 과 같은 규약)
#   2. 지정한 파일만 git add(-A / . 는 쓰지 않음=혼입 사고 방지)
#   3. git commit -m <message>(--no-verify 는 쓰지 않음)
#   4. git push origin <현재 브랜치>
#   5. 현재 브랜치의 PR 이 있으면 표시
#
# 「어떤 파일을·어떤 메시지로」 커밋할지는 판단 사항(인수로 받는다).
# 그 외의 절차와 가드레일(add -A 금지·main 직접 커밋 경고·포맷 순서)은
# 결정적으로 스크립트에 고정해 프롬프트 추론에서 오는 편차를 없앤다.
#
# 사용법:
#   bash .claude/skills/commit-push/sh/commit-push.sh -m "<커밋 메시지>" <file> [<file> ...]
#
# 옵션:
#   -m <message>   커밋 메시지(필수)
#   --allow-main   main / master 직접 커밋을 허용(기본은 경고하고 중단)
#   -h, --help     이 도움말을 표시한다
#
# 종료 코드: 0 정상 / 비0 은 중단(인수 오류·보호 브랜치·add 대상 없음·각 git 실패).
#
# 금지(이 스크립트에서는 하지 않는다):
#   git add -A / git add .(혼입 방지를 위해 개별 파일 지정만)
#   --no-verify / git push --force / git reset --hard

set -uo pipefail

MESSAGE=""
ALLOW_MAIN=false
FILES=()

usage() {
  awk 'NR==1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "$0"
  exit "${1:-0}"
}

log() { printf '\033[1;34m[cm]\033[0m %s\n' "$*"; }
err() { printf '\033[1;31m[cm:error]\033[0m %s\n' "$*" >&2; }

while [[ $# -gt 0 ]]; do
  case "$1" in
    -m)
      # $# 가 부족하면 shift 2 는 「아무것도 shift 하지 않고 실패」해 무한 루프가 되므로 먼저 검사한다
      if [[ $# -lt 2 ]]; then
        err "-m 에는 커밋 메시지가 필요합니다."
        usage 1
      fi
      MESSAGE="$2"
      shift 2
      ;;
    --allow-main) ALLOW_MAIN=true; shift ;;
    -h | --help) usage 0 ;;
    -A | --all | .)
      err "혼입 방지를 위해 '$1' 는 사용할 수 없습니다. 개별 파일을 지정해 주세요."
      exit 1
      ;;
    -*) err "알 수 없는 옵션: $1"; usage 1 ;;
    *) FILES+=("$1"); shift ;;
  esac
done

if [[ -z "$MESSAGE" ]]; then
  err "커밋 메시지(-m)는 필수입니다."
  usage 1
fi
if [[ "${#FILES[@]}" -eq 0 ]]; then
  err "커밋할 파일을 1개 이상 지정해 주세요(-A / . 는 불가)."
  usage 1
fi

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  err "git 저장소 밖에서 실행되었습니다."
  exit 1
fi
cd "$(git rev-parse --show-toplevel)"

CURRENT_BRANCH="$(git symbolic-ref --short -q HEAD || echo '')"
if [[ -z "$CURRENT_BRANCH" ]]; then
  err "detached HEAD 상태입니다. push 대상이 정해지지 않으므로 브랜치를 checkout 한 뒤 실행해 주세요."
  exit 1
fi
if [[ "$CURRENT_BRANCH" == "main" || "$CURRENT_BRANCH" == "master" ]]; then
  if [[ "$ALLOW_MAIN" == false ]]; then
    err "${CURRENT_BRANCH} 직접 커밋은 기본적으로 중단합니다."
    err "피처 브랜치를 만들거나, 의도한 것이라면 --allow-main 을 붙여 주세요."
    exit 1
  fi
  log "경고: ${CURRENT_BRANCH} 에 직접 커밋합니다(--allow-main 지정)."
fi

# 0. 기존의 스테이지된 변경을 검사(git commit 은 스테이지 전체가 대상이므로,
#    이 스크립트 밖에서 staged 된 변경이 지정 파일과 함께 커밋되어 버린다)
if ! git diff --cached --quiet; then
  err "이미 스테이지된 변경이 있습니다. 지정 파일 외의 혼입을 막기 위해 중단합니다."
  err "git status 로 내용을 확인하고, 먼저 커밋하거나 git restore --staged <file> 로 제거해 주세요."
  exit 1
fi

# 1. 포맷(add 보다 먼저 실행해 정리된 내용을 스테이지한다)
log "pnpm format"
if ! pnpm format; then
  err "format 에 실패했습니다."
  exit 1
fi

# 2. 지정한 파일만 스테이지(-- 이후는 경로로 취급=특수 문자도 안전)
log "git add -- ${FILES[*]}"
git add -- "${FILES[@]}"

# 3. 스테이지된 변경이 있는지 확인
if git diff --cached --quiet; then
  err "스테이지된 변경이 없습니다. 지정한 파일에 차이가 있는지 확인해 주세요."
  exit 1
fi

# 4. 커밋(--no-verify 는 쓰지 않음=hook 을 통과시킨다)
log "git commit"
git commit -m "$MESSAGE"

# 5. 확인
git --no-pager log -1 --oneline

# 6. 푸시(detached HEAD 는 미리 막았으므로 CURRENT_BRANCH 는 비어 있지 않음)
log "git push origin ${CURRENT_BRANCH}"
git push origin "$CURRENT_BRANCH"

# 7. 관련 PR 이 있으면 표시(없으면 조용히 계속)
if gh pr view "$CURRENT_BRANCH" --json url,title,state,number >/dev/null 2>&1; then
  log "관련 PR:"
  gh pr view "$CURRENT_BRANCH" --json url,title,state,number
else
  log "이 브랜치에 대응하는 PR 은 아직 없습니다(필요하면 /pr 로 생성)."
fi

log "완료했습니다"
