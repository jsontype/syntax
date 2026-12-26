#!/usr/bin/env bash
# commit-push.sh — 지정한 파일만 안전하게 커밋하고 푸시한다.
#
# 무엇을 어떤 메시지로 커밋할지는 사람(또는 AI)이 정해서 인자로 넘긴다.
# 그 밖의 순서와 안전장치는 이 스크립트에 고정한다. 누가 돌려도 같은 순서로 실행된다.
#
#   1. 안전 검사 : git 저장소인가 / 브랜치 위인가 / main 이 아닌가 / 미리 스테이징된 변경이 없는가
#   2. git add -- <지정한 파일>   (-A 와 . 은 받지 않는다)
#   3. git commit -m <메시지>     (--no-verify 를 쓰지 않는다)
#   4. git push origin <지금 브랜치>
#   5. gh 가 있으면 이 브랜치의 PR 을 보여 준다
#
# 사용법:
#   bash .claude/skills/commit-push/sh/commit-push.sh -m "<메시지>" <파일> [<파일> ...]
#
# 옵션:
#   -m <메시지>    커밋 메시지(필수)
#   --allow-main   main / master 에 직접 커밋하는 것을 허용한다(기본은 중단)
#   -h, --help     이 도움말
#
# 종료 코드:
#   0   커밋과 푸시 완료
#   1   안전장치에 걸려 중단(main, 미리 스테이징된 변경, 바뀐 내용 없음 등)
#   2   git 명령 실패(add, commit, push)
#   64  사용법 오류(-m 없음, 파일 없음, -A 지정 등)

set -uo pipefail

MESSAGE=""
ALLOW_MAIN=false
FILES=()

usage() { awk 'NR==1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "$0"; }
log() { printf '[cm] %s\n' "$*"; }
err() { printf '[cm:중단] %s\n' "$*" >&2; }

while [[ $# -gt 0 ]]; do
  case "$1" in
    -m)
      if [[ $# -lt 2 ]]; then
        err "-m 뒤에 커밋 메시지가 필요하다."
        exit 64
      fi
      MESSAGE="$2"
      shift 2
      ;;
    --allow-main)
      ALLOW_MAIN=true
      shift
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    -A | --all | .)
      err "'$1' 은 받지 않는다. 관계없는 파일이 같이 들어간다. 파일을 하나씩 지정한다."
      exit 64
      ;;
    -*)
      err "모르는 옵션: $1"
      exit 64
      ;;
    *)
      FILES+=("$1")
      shift
      ;;
  esac
done

if [[ -z "$MESSAGE" ]]; then
  err "커밋 메시지(-m)가 없다."
  exit 64
fi
if [[ "${#FILES[@]}" -eq 0 ]]; then
  err "커밋할 파일을 하나 이상 지정한다."
  exit 64
fi

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  err "git 저장소 안이 아니다."
  exit 1
fi
cd "$(git rev-parse --show-toplevel)" || exit 1

BRANCH="$(git symbolic-ref --short -q HEAD || true)"
if [[ -z "$BRANCH" ]]; then
  err "브랜치 위가 아니다(detached HEAD). 브랜치로 옮긴 뒤 다시 실행한다."
  exit 1
fi

if [[ "$BRANCH" == "main" || "$BRANCH" == "master" ]] && [[ "$ALLOW_MAIN" == false ]]; then
  err "${BRANCH} 에는 직접 커밋하지 않는다."
  err "다음 행동: git switch -c <작업 브랜치> 로 브랜치를 만든 뒤 다시 실행한다."
  exit 1
fi

# git commit 은 스테이징된 것을 전부 커밋한다.
# 미리 스테이징된 변경이 있으면 지정하지 않은 파일이 같이 들어가므로 여기서 멈춘다.
if ! git diff --cached --quiet; then
  err "이미 스테이징된 변경이 있다. 지정하지 않은 파일이 같이 커밋된다."
  err "다음 행동: git status 로 확인하고 git restore --staged <파일> 로 내린 뒤 다시 실행한다."
  exit 1
fi

log "git add -- ${FILES[*]}"
if ! git add -- "${FILES[@]}"; then
  err "git add 실패. 파일 경로를 확인한다."
  exit 2
fi

if git diff --cached --quiet; then
  err "지정한 파일에 바뀐 내용이 없다."
  exit 1
fi

log "git commit"
if ! git commit -q -m "$MESSAGE"; then
  err "git commit 실패. 커밋 훅의 출력을 읽고 고친 뒤 새로 커밋한다(--no-verify 금지)."
  exit 2
fi
git --no-pager log -1 --oneline

log "git push origin ${BRANCH}"
if ! git push -q origin "$BRANCH"; then
  err "git push 실패. 원격 주소와 권한을 확인한다."
  exit 2
fi

if command -v gh >/dev/null 2>&1 && gh pr view "$BRANCH" --json url >/dev/null 2>&1; then
  log "이 브랜치의 PR:"
  gh pr view "$BRANCH" --json number,title,state,url
else
  log "이 브랜치의 PR 은 아직 없다. 필요하면 /pr 로 만든다."
fi

log "완료"
