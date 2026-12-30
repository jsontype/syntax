#!/usr/bin/env bash
# /backmerge 용 헬퍼: 원격 동기화 + stale 로컬 release/* 청소.
#   1. git fetch <remote> --prune 로 원격 추적 ref 를 최신화(stale 판정의 전제)
#   2. main 에 머지 완료되었고 원격에 대응하는 ref 가 없는 로컬 release/* 를 삭제
#
# 원래는 인라인의 `while; do; if; done` 복합 커맨드였으나,
# Claude Code 의 bash AST 파서가 복합 구조를 다루지 못해 허가 다이얼로그로 폴백하므로
# 스크립트로 떼어 냈다.
#
# 사용법:
#   bash .claude/skills/backmerge/sh/cleanup-stale-release-branches.sh
#   (backmerge.sh 에서 같은 디렉터리 안의 헬퍼로 호출된다)
#
# 환경 변수(선택): REMOTE(기본 origin) / MAIN_BRANCH(기본 main)
#
# 종료 코드: 0 정상 / 0 이외는 치명적(git 밖·fetch 실패).
# ※ 개별 브랜치 삭제 실패는 경고만 하며 치명적이지 않다(exit 에는 영향 없음).

set -euo pipefail

REMOTE="${REMOTE:-origin}"
MAIN_BRANCH="${MAIN_BRANCH:-main}"

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "에러: git 리포지터리 밖에서 실행했습니다." >&2
  exit 1
fi

# 원격 동기화(실패는 치명적: 오래된 추적 ref 로 stale 판정하면 잘못 삭제할 수 있기 때문)
echo "==> git fetch ${REMOTE} --prune"
git fetch "$REMOTE" --prune

remote_refs=$(git branch -r)

deleted=()
skipped_remote=()

while IFS= read -r raw; do
  # `git branch` 출력 첫머리의 "* " 나 "  " 를 제거
  branch=${raw#"${raw%%[![:space:]]*}"}
  branch=${branch#\* }
  [ -z "$branch" ] && continue

  case "$branch" in
    release/*) ;;
    *) continue ;;
  esac

  if printf '%s\n' "$remote_refs" | grep -qE "^[[:space:]]*${REMOTE}/${branch}\$"; then
    skipped_remote+=("$branch")
    continue
  fi

  if git branch -d "$branch" >/dev/null 2>&1; then
    deleted+=("$branch")
  else
    echo "  ! $branch 삭제에 실패했습니다(머지되지 않은 차이가 남아 있을 가능성)" >&2
  fi
done < <(git branch --merged "$MAIN_BRANCH")

if [ "${#deleted[@]}" -eq 0 ]; then
  echo "삭제 대상인 로컬 release/* 브랜치는 없습니다."
else
  echo "삭제한 로컬 release/* 브랜치: ${#deleted[@]} 건"
  printf '  - %s\n' "${deleted[@]}"
fi

if [ "${#skipped_remote[@]}" -gt 0 ]; then
  echo "원격에 있으므로 건너뜀: ${#skipped_remote[@]} 건"
fi
