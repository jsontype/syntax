#!/usr/bin/env bash
# /cleanup-branches 용: main 에 머지 완료된 로컬 브랜치를 안전하게 삭제한다.
#   1. git fetch <remote> --prune 로 원격 추적 ref 를 최신화(머지 판정·stale 판정의 전제)
#   2. origin/<main> 에 머지 완료된 로컬 브랜치를 열거(main/master·현재 브랜치는 제외)
#   3. git branch -d(안전 삭제)로 삭제한다
#   4. 원격은 사라졌는데 로컬에 남는 추적 브랜치(stale)를 보고한다
#
# 절차가 결정적이므로 프롬프트로 절차를 해석시키지 않고 스크립트로 고정한다.
# 판정은 「로컬 main」이 아니라 fetch 한 「origin/<main>」 기준이므로,
# main 을 checkout 하지 않은 worktree 에서도 안전하게 실행할 수 있다.
#
# 사용법:
#   bash .claude/scripts/cleanup-merged-branches.sh [--dry-run]
#
# 옵션:
#   --dry-run   삭제하지 않고 삭제 대상 목록만 표시한다
#   -h, --help  이 도움말을 표시한다
#
# 환경 변수(선택): REMOTE(기본 origin) / MAIN_BRANCH(기본 main)
#
# 종료 코드: 0 정상 / 0 이외는 치명적(git 밖·fetch 실패).
# ※ 개별 브랜치 삭제 실패(미머지 등으로 -d 가 거부)는 경고만 하며 치명적이지 않다.

set -euo pipefail

REMOTE="${REMOTE:-origin}"
MAIN_BRANCH="${MAIN_BRANCH:-main}"
DRY_RUN=false

usage() {
  awk 'NR==1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "$0"
  exit "${1:-0}"
}

log() { printf '\033[1;34m[cleanup]\033[0m %s\n' "$*"; }
err() { printf '\033[1;31m[cleanup:error]\033[0m %s\n' "$*" >&2; }

for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=true ;;
    -h | --help) usage 0 ;;
    *) err "알 수 없는 옵션: $arg"; usage 1 ;;
  esac
done

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  err "git 리포지터리 밖에서 실행했습니다."
  exit 1
fi

cd "$(git rev-parse --show-toplevel)"

# 원격 동기화(실패는 치명적: 오래된 추적 ref 로 머지 판정하면 잘못 삭제할 수 있기 때문)
log "git fetch ${REMOTE} --prune"
git fetch "${REMOTE}" --prune

REMOTE_MAIN="${REMOTE}/${MAIN_BRANCH}"
if ! git rev-parse --verify --quiet "$REMOTE_MAIN" >/dev/null; then
  err "${REMOTE_MAIN} 를 찾을 수 없습니다. REMOTE / MAIN_BRANCH 를 확인해 주세요."
  exit 1
fi

CURRENT_BRANCH="$(git symbolic-ref --short -q HEAD || echo '')"

# 제외 패턴(main / master / 현재 브랜치).
# detached HEAD 면 CURRENT_BRANCH 가 비게 되고, 끝에 빈 선택지를 가진
# 정규 표현식(`main|master|`)은 grep 구현에 따라 에러가 되므로 분기한다.
EXCLUDE_PATTERN="${MAIN_BRANCH}|master"
if [[ -n "$CURRENT_BRANCH" ]]; then
  EXCLUDE_PATTERN="${EXCLUDE_PATTERN}|${CURRENT_BRANCH}"
fi

# origin/<main> 에 머지 완료된 로컬 브랜치를 열거.
# main / master / 현재 브랜치는 보호를 위해 제외한다.
# ※ mapfile 은 macOS 표준 bash 3.2 에 없으므로 while read 로 읽는다.
MERGED=()
while IFS= read -r branch; do
  [[ -n "$branch" ]] && MERGED+=("$branch")
done < <(
  git branch --format='%(refname:short)' --merged "$REMOTE_MAIN" \
    | grep -vxE "$EXCLUDE_PATTERN" || true
)

if [[ "${#MERGED[@]}" -eq 0 ]]; then
  log "삭제 대상인 머지 완료 브랜치는 없습니다."
else
  log "머지 완료 브랜치 ${#MERGED[@]} 건:"
  printf '  - %s\n' "${MERGED[@]}"

  DELETED=0
  FAILED=0
  for b in "${MERGED[@]}"; do
    if [[ "$DRY_RUN" == true ]]; then
      log "[dry-run] 삭제 대상: ${b}"
      continue
    fi
    if git branch -d "$b" >/dev/null 2>&1; then
      log "삭제: ${b}"
      DELETED=$((DELETED + 1))
    else
      err "삭제 실패(미머지 등으로 보류): ${b}"
      FAILED=$((FAILED + 1))
    fi
  done

  if [[ "$DRY_RUN" == false ]]; then
    log "삭제 ${DELETED} 건 / 실패 ${FAILED} 건"
  fi
fi

# 원격은 사라졌는데 로컬에 남는 추적 브랜치(stale)를 보고(삭제는 하지 않는다)
# 행 머리가 `*`(현재 브랜치) / `+`(다른 worktree 에서 checkout 중)인 경우는
# $1 이 기호가 되므로 $2 를 브랜치 이름으로 가져온다.
GONE=()
while IFS= read -r branch; do
  [[ -n "$branch" ]] && GONE+=("$branch")
done < <(
  git branch -vv \
    | awk '/\[.*: gone\]/ { if ($1 == "*" || $1 == "+") print $2; else print $1 }' \
    || true
)
if [[ "${#GONE[@]}" -gt 0 ]]; then
  log "원격에서는 삭제됐지만 로컬에 남은 추적 브랜치(확인 필요·자동 삭제하지 않습니다):"
  printf '  - %s\n' "${GONE[@]}"
fi

log "완료했습니다"
