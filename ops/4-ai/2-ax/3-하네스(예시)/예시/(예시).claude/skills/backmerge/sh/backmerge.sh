#!/usr/bin/env bash
# Main → Release 연쇄 백머지
#
# main 의 변경을 release/* 브랜치에 날짜순으로 연쇄 머지하고, 진행된 브랜치만 push 한다.
#   main → release/YYYYMMDD(가장 오래됨) → release/YYYYMMDD → ... → release/YYYYMMDD(최신)
#
# 연쇄의 시작점은 origin/main(로컬 main 이 워크트리에서 checkout 되어 있거나 뒤처져 있어도
# 안전하게 반영할 수 있도록 원격 추적 ref 를 직접 머지 원본으로 삼는다). 2번째 이후는 직전의
# release 브랜치를 머지 원본으로 삼는다.
#
# 「복합 bash 를 직접 쓰면 Claude Code 의 AST 파서에 걸려 매번 허가 다이얼로그가 뜬다」 때문에
# 연쇄 로직을 스크립트로 떼어 냈다(cleanup-stale-release-branches.sh 와 같은 이유).
#
# 사용법:
#   bash .claude/skills/backmerge/sh/backmerge.sh
#
# 환경 변수(선택):
#   MAIN_BRANCH  머지 원본인 main 브랜치 이름(기본: main)
#   REMOTE       원격 이름(기본: origin)
#
# 종료 코드:
#   0  정상 종료(머지·push 완료, 또는 반영할 차이 없음)
#   1  전제 에러(git 밖／추적 파일에 커밋하지 않은 변경 있음／release 브랜치 없음 등)
#   3  충돌로 연쇄를 중단(머지 진행 중인 상태로 정지. 수동 해결 필요)
#
# GitHub Actions(.github/workflows/backmerge.yaml)에서도 같은 스크립트를 실행한다.
# GITHUB_STEP_SUMMARY 가 있을 때만 결과를 job summary 에도 쓴다.

set -uo pipefail  # -e 는 쓰지 않는다(merge 실패를 직접 처리하기 위해)

MAIN_BRANCH="${MAIN_BRANCH:-main}"
REMOTE="${REMOTE:-origin}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

die() {
  echo "에러: $*" >&2
  exit 1
}

# job summary 에 인수 1개당 1행으로 추가한다. GitHub Actions 밖에서는 아무것도 하지 않는다.
write_summary() {
  [ -n "${GITHUB_STEP_SUMMARY:-}" ] || return 0
  printf '%s\n' "$@" >>"$GITHUB_STEP_SUMMARY"
}

# 연쇄를 도중에 멈췄을 때의 job summary.
#   $1: 멈춘 브랜치의 첨자  $2: 제목  $3: 멈춘 브랜치의 결과 칸
# 멈춘 브랜치보다 뒤는 연쇄의 성질상 모두 미처리가 된다.
write_stop_summary() {
  local stopped="$1" heading="$2" result="$3" j
  write_summary "## backmerge: ${heading}" "" "| 브랜치 | 결과 |" "|---|---|"
  for j in "${!BRANCHES[@]}"; do
    if [ "$j" -lt "$stopped" ]; then
      write_summary "| \`${BRANCHES[$j]}\` | ${RESULTS[$j]} |"
    elif [ "$j" -eq "$stopped" ]; then
      write_summary "| \`${BRANCHES[$j]}\` | **${result}** |"
    else
      write_summary "| \`${BRANCHES[$j]}\` | 미처리 |"
    fi
  done
  write_summary ""
}

# ---- 0. git 리포지터리 안인지 확인 ------------------------------------------------
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || die "git 리포지터리 밖에서 실행했습니다."

# ---- 1. 원래 브랜치를 기록 ----------------------------------------------------
ORIGINAL="$(git symbolic-ref --short -q HEAD || true)"
[ -n "$ORIGINAL" ] || die "detached HEAD 입니다. 브랜치 위에서 실행해 주세요."

# ---- 2. 커밋하지 않은 변경 점검(추적 파일만. 미추적 파일은 허용) -----
if ! git diff --quiet || ! git diff --cached --quiet; then
  echo "에러: 추적 파일에 커밋하지 않은 변경이 있습니다. stash 하거나 커밋한 뒤 다시 실행해 주세요." >&2
  git status --short >&2
  exit 1
fi

# ---- 3. 원격 동기화 + stale 로컬 release/* 청소 -------------------------
#   fetch --prune 은 cleanup 스크립트 쪽에서 실시한다(stale 판정의 전제이기도 해서 통합).
#   fetch 실패는 치명적이므로 헬퍼가 0 이외로 종료하면 그대로 die 한다(브랜치 삭제 실패는
#   헬퍼 안에서 경고에 그치며 치명적이지 않다).
echo "==> 원격 동기화 & stale 로컬 release/* 브랜치를 청소"
if ! REMOTE="$REMOTE" MAIN_BRANCH="$MAIN_BRANCH" bash "$SCRIPT_DIR/cleanup-stale-release-branches.sh"; then
  die "원격 동기화 / stale 브랜치 청소에 실패했습니다(fetch 실패 가능성)."
fi

# ---- 4. 대상 release/* 브랜치를 날짜순으로 열거 ---------------------------------
BRANCHES=()
while IFS= read -r b; do
  [ -n "$b" ] && BRANCHES+=("$b")
done < <(git branch -r | grep "${REMOTE}/release/" | sed "s#${REMOTE}/##" | sed 's/^[[:space:]]*//' | sort -u)

if [ "${#BRANCHES[@]}" -eq 0 ]; then
  echo "release/* 브랜치가 없습니다. 처리를 종료합니다."
  exit 0
fi

echo "==> 연쇄 대상: ${MAIN_BRANCH}(${REMOTE}) → $(printf '%s ' "${BRANCHES[@]}")"

# ---- 5. 로컬 main 을 가능하면 최신화(best-effort·비치명적) ---------------
#   다른 워크트리에서 checkout 중이라는 등의 이유로 갱신할 수 없으면 조용히 건너뛴다.
#   실제 머지 원본은 항상 ${REMOTE}/${MAIN_BRANCH} 이므로 이것은 편의를 위한 동기화.
git fetch . "${REMOTE}/${MAIN_BRANCH}:${MAIN_BRANCH}" >/dev/null 2>&1 || true

# ---- 6. 연쇄 백머지 ------------------------------------------------------
PUSHED=()
UPTODATE=()
RESULTS=()
PREV=""

for i in "${!BRANCHES[@]}"; do
  BR="${BRANCHES[$i]}"
  if [ "$i" -eq 0 ]; then
    SRC="${REMOTE}/${MAIN_BRANCH}"
    SRC_LABEL="${MAIN_BRANCH}(${REMOTE})"
  else
    SRC="$PREV"
    SRC_LABEL="$PREV"
  fi

  echo ""
  echo "=== ${BR} ← ${SRC_LABEL} ==="

  if ! git checkout "$BR"; then
    write_stop_summary "$i" "checkout 에 실패해 중단" "checkout 실패"
    git checkout "$ORIGINAL" >/dev/null 2>&1 || true
    die "${BR} 의 checkout 에 실패했습니다(다른 워크트리에서 사용 중일 가능성)."
  fi

  # 절차 3 에서 fetch 한 원격 추적 ref 로 fast-forward 한다.
  # git pull 은 머지 대상을 FETCH_HEAD(워크트리 단위의 가변 파일)에서 가져오므로,
  # 같은 워크트리에서 다른 프로세스가 fetch 하면 여러 헤드를 잡아 fatal 로 죽거나
  # (Cannot fast-forward to multiple branches), 다른 브랜치 끝으로 fast-forward 할 수 있다.
  # ref 이름을 직접 지정하는 이 형태라면 FETCH_HEAD 상태의 영향을 받지 않는다.
  if ! git merge --ff-only "${REMOTE}/${BR}"; then
    echo "${BR} 를 ${REMOTE}/${BR} 로 fast-forward 할 수 없었습니다. 연쇄를 중단합니다." >&2
    echo "(${BR} 에 push 하지 않은 로컬 커밋이 있을 수 있습니다)" >&2
    write_stop_summary "$i" "fast-forward 할 수 없어 중단" "${REMOTE}/${BR} 로 fast-forward 불가"
    exit 3
  fi

  if git merge "$SRC" --no-edit; then
    : # 머지 성공(fast-forward / merge commit / Already up to date)
  else
    echo "" >&2
    echo "!!! ${BR} 로의 머지에서 충돌이 발생했습니다. 연쇄를 중단합니다." >&2
    echo "--- 충돌 파일 ---" >&2
    CONFLICT_FILES="$(git diff --name-only --diff-filter=U)"
    printf '%s\n' "$CONFLICT_FILES" >&2
    echo "" >&2
    echo "현재 ${BR} 에서 머지가 진행 중인 상태입니다. 다음 중 하나로 대응해 주세요:" >&2
    echo "  [해결 후 계속] 수동으로 충돌 해결 → git add <files> → git commit --no-edit" >&2
    echo "                 → git push ${REMOTE} ${BR} → 다시 backmerge.sh 실행(멱등)" >&2
    echo "  [취소]         git merge --abort && git checkout ${ORIGINAL}" >&2
    echo "" >&2
    echo "※ 연쇄의 성질상 ${BR} 이후의 브랜치는 미처리입니다." >&2
    write_stop_summary "$i" "충돌로 중단" "충돌(\`${SRC_LABEL}\` 를 반영할 수 없음)"
    write_summary "### 충돌한 파일(\`${BR}\` ← \`${SRC_LABEL}\`)" ""
    while IFS= read -r f; do
      [ -n "$f" ] && write_summary "- \`${f}\`"
    done <<<"$CONFLICT_FILES"
    write_summary "" "자동 해결은 하지 않았습니다. 로컬에서 \`/backmerge\` 를 실행해 충돌을 해결하고 push 해 주세요."
    exit 3
  fi

  # push 는 origin 보다 앞서 있는 경우에만(no-op push 를 피한다)
  AHEAD="$(git rev-list --count "${REMOTE}/${BR}..${BR}" 2>/dev/null || echo 0)"
  if [ "${AHEAD:-0}" -gt 0 ]; then
    echo "--> ${BR} 는 ${REMOTE} 보다 ${AHEAD} 커밋 앞서 있습니다. push 합니다."
    if ! git push "$REMOTE" "$BR"; then
      write_stop_summary "$i" "push 에 실패해 중단" "push 실패(이유는 잡 로그)"
      git checkout "$ORIGINAL" >/dev/null 2>&1 || true
      die "${BR} 의 push 에 실패했습니다."
    fi
    PUSHED+=("$BR")
    RESULTS+=("push 완료(\`${SRC_LABEL}\` 를 반영)")
  else
    echo "--> ${BR} 는 ${REMOTE} 와 같습니다(반영할 차이 없음). push 불필요."
    UPTODATE+=("$BR")
    RESULTS+=("차이 없음")
  fi

  PREV="$BR"
done

# ---- 7. 원래 브랜치로 복귀 ----------------------------------------------------
echo ""
echo "==> 원래 브랜치 ${ORIGINAL} 로 돌아갑니다"
git checkout "$ORIGINAL" || die "${ORIGINAL} 로의 복귀에 실패했습니다."

# ---- 8. 결과 리포트 ----------------------------------------------------------
echo ""
echo "==================== 백머지 결과 ===================="
echo "연쇄: ${MAIN_BRANCH}(${REMOTE}) → $(printf '%s → ' "${BRANCHES[@]}" | sed 's/ → $//')"
echo ""
echo "[push 완료(머지 반영)]"
if [ "${#PUSHED[@]}" -gt 0 ]; then printf '  - %s\n' "${PUSHED[@]}"; else echo "  (없음)"; fi
echo ""
echo "[차이 없음(push 불필요)]"
if [ "${#UPTODATE[@]}" -gt 0 ]; then printf '  - %s\n' "${UPTODATE[@]}"; else echo "  (없음)"; fi
echo "=========================================================="

write_stop_summary "${#BRANCHES[@]}" "완료" ""
