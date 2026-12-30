#!/usr/bin/env bash
# /pr 용: PR 의 base 브랜치를 정하기 위한 분류와 대조.
#
#   1. 이번 차분에 포함된 파일을 「프로덕션에 나가는 것 / 나가지 않는 것」으로 분류한다
#   2. open 상태인 release/* 를 날짜순으로 나열하고, 권장 base 를 출력한다
#   3. --base <branch> 를 넘기면, 그 base 로 괜찮은지 판정한다（부적절하면 종료 코드 2）
#
# 사용법:
#   bash .claude/skills/pr/sh/pr-base.sh                        # 분류와 권장 base 를 표시
#   bash .claude/skills/pr/sh/pr-base.sh --base release/20260915  # 예정된 base 를 판정
#
# 분류（프로덕션에 나가지 않는 것 = main 에 내도 되는 것）:
#   *.md / docs/ / .claude/ / .github/ / .vscode/ / .cursor/
#   *.test.* / *.spec.* / __tests__/ / e2e/ / *.stories.*
#   이 외에는 모두 「프로덕션에 나가는 것」. base 는 release/YYYYMMDD（QA 필수）.
#
# 어느 release 를 고를지는 기계적으로 정해지지 않는다. 아래 순서로 정하고, 애매하면 사용자에게 1 줄로 확인한다:
#   1. 사용자 / issue 가 릴리스 날짜를 지정했다면 그것
#   2. 기존 버그 수정은, 수정 대상 코드가 존재하는 가장 앞쪽 브랜치
#   3. 지정이 없으면 날짜가 가장 앞쪽인 open 상태의 release（후속 release 에는 backmerge 로 전달된다）
#
# 종료 코드:
#   0  --base 미지정, 또는 --base 가 분류와 정합한다
#   2  --base 가 부적절（프로덕션에 나가는 변경을 main 으로 낸다 / 존재하지 않는 브랜치 등）
#   1  실행 오류（git 저장소 밖·origin 미취득 등）
#
# 환경 변수: REMOTE(기본값 origin) / MAIN_BRANCH(기본값 main) / NO_FETCH=1 로 fetch 를 억제

set -uo pipefail

REMOTE="${REMOTE:-origin}"
MAIN_BRANCH="${MAIN_BRANCH:-main}"
INTENDED_BASE=""

log() { printf '\033[1;34m[pr-base]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[pr-base:warn]\033[0m %s\n' "$*"; }
err() { printf '\033[1;31m[pr-base:error]\033[0m %s\n' "$*" >&2; }

usage() {
  awk 'NR==1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "$0"
  exit "${1:-0}"
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --base | -B)
      if [[ $# -lt 2 ]]; then
        err "--base 에는 브랜치 이름이 필요합니다."
        exit 1
      fi
      INTENDED_BASE="${2#origin/}"
      shift 2
      ;;
    --base=*)
      INTENDED_BASE="${1#--base=}"
      INTENDED_BASE="${INTENDED_BASE#origin/}"
      shift
      ;;
    -h | --help) usage 0 ;;
    *)
      err "알 수 없는 인수: $1"
      usage 1
      ;;
  esac
done

case "$INTENDED_BASE" in
  live_*)
    err "--base $INTENDED_BASE 는 불가. 프로덕션 브랜치로 직접 PR 을 내지 않는다."
    exit 2
    ;;
esac

git rev-parse --is-inside-work-tree >/dev/null 2>&1 || {
  err "git 저장소 안에서 실행해 주세요."
  exit 1
}

if [[ -z "${NO_FETCH:-}" ]]; then
  git fetch "$REMOTE" --prune -q 2>/dev/null || warn "git fetch 에 실패했습니다（로컬 ref 로 판정합니다）."
fi

MAIN_REF="$REMOTE/$MAIN_BRANCH"
git rev-parse --verify -q "$MAIN_REF" >/dev/null || {
  err "$MAIN_REF 를 찾을 수 없습니다."
  exit 1
}

# ---- 장수 브랜치 목록（release 는 날짜순 = 앞쪽이 먼저） ----
RELEASES="$(git for-each-ref --format='%(refname:short)' "refs/remotes/$REMOTE/release/*" 2>/dev/null | sed "s#^$REMOTE/##" | sort)"
NEAREST_RELEASE="$(printf '%s\n' "$RELEASES" | sed '/^$/d' | head -1)"

# ---- 차분의 기준을 정한다（--base 지정 > HEAD 에 가장 가까운 장수 브랜치） ----
resolve_ref() {
  if git rev-parse --verify -q "$REMOTE/$1" >/dev/null; then
    printf '%s\n' "$REMOTE/$1"
  elif git rev-parse --verify -q "$1" >/dev/null; then
    printf '%s\n' "$1"
  fi
}

DIFF_BASE_REF=""
if [[ -n "$INTENDED_BASE" ]]; then
  DIFF_BASE_REF="$(resolve_ref "$INTENDED_BASE")"
  if [[ -z "$DIFF_BASE_REF" ]]; then
    err "지정된 base 를 찾을 수 없습니다: $INTENDED_BASE"
    exit 2
  fi
else
  best_count=""
  while IFS= read -r candidate; do
    [[ -z "$candidate" ]] && continue
    ref="$(resolve_ref "$candidate")"
    [[ -z "$ref" ]] && continue
    mb="$(git merge-base "$ref" HEAD 2>/dev/null)" || continue
    count="$(git rev-list --count "$mb..HEAD" 2>/dev/null)" || continue
    if [[ -z "$best_count" ]] || ((count < best_count)); then
      best_count="$count"
      DIFF_BASE_REF="$ref"
    fi
  done <<EOF
$MAIN_BRANCH
$RELEASES
EOF
  [[ -z "$DIFF_BASE_REF" ]] && DIFF_BASE_REF="$MAIN_REF"
fi

MERGE_BASE="$(git merge-base "$DIFF_BASE_REF" HEAD 2>/dev/null || git rev-parse HEAD)"

# ---- 변경 파일（커밋 완료 + 작업 트리 + 미추적） ----
CHANGED="$(
  {
    git diff --name-only "$MERGE_BASE" HEAD --
    git diff --name-only HEAD --
    git diff --name-only --cached HEAD --
    git ls-files --others --exclude-standard
  } 2>/dev/null | sed '/^$/d' | sort -u
)"

is_safe() {
  case "$1" in
    *.md | docs/* | */docs/* | .claude/* | */.claude/* | .github/* | */.github/* | .vscode/* | .cursor/*) return 0 ;;
    *.test.* | *.spec.* | */__tests__/* | e2e/* | */e2e/* | *.stories.*) return 0 ;;
  esac
  return 1
}

SAFE_FILES=""
PROD_FILES=""
while IFS= read -r f; do
  [[ -z "$f" ]] && continue
  if is_safe "$f"; then
    SAFE_FILES="${SAFE_FILES}${f}"$'\n'
  else
    PROD_FILES="${PROD_FILES}${f}"$'\n'
  fi
done <<EOF
$CHANGED
EOF

count_lines() { printf '%s' "$1" | sed '/^$/d' | wc -l | tr -d ' '; }
SAFE_COUNT="$(count_lines "$SAFE_FILES")"
PROD_COUNT="$(count_lines "$PROD_FILES")"

# ---- 출력 ----
log "차분의 기준: $DIFF_BASE_REF （merge-base $(git rev-parse --short "$MERGE_BASE")）"
log "변경 파일: 프로덕션에 나감 $PROD_COUNT 건 / 나가지 않음 $SAFE_COUNT 건"

if [[ "$PROD_COUNT" != "0" ]]; then
  printf '%s' "$PROD_FILES" | sed '/^$/d' | head -20 | sed 's/^/    [프로덕션] /'
  if ((PROD_COUNT > 20)); then
    printf '    [프로덕션] ... 외 %s 건\n' "$((PROD_COUNT - 20))"
  fi
fi

if [[ -n "$RELEASES" ]]; then
  log "open 상태의 release（날짜가 앞쪽인 것부터）:"
  while IFS= read -r r; do
    [[ -z "$r" ]] && continue
    ahead="$(git rev-list --count "$MAIN_REF..$REMOTE/$r" 2>/dev/null || echo '?')"
    last="$(git log -1 --format='%ci' "$REMOTE/$r" 2>/dev/null | cut -d' ' -f1)"
    printf '    %-22s main 으로부터 %5s commits / 최종 커밋 %s\n' "$r" "$ahead" "$last"
  done <<EOF
$RELEASES
EOF
fi

if [[ "$PROD_COUNT" == "0" ]]; then
  RECOMMENDED="$MAIN_BRANCH"
  log "권장 base: $MAIN_BRANCH （프로덕션에 나가는 파일이 없음）"
else
  RECOMMENDED="${NEAREST_RELEASE:-$MAIN_BRANCH}"
  log "권장 base: ${NEAREST_RELEASE:-（release 가 없음）} （프로덕션에 나가는 변경은 release 에서 QA 를 거친다）"
  log "  사용자 / issue 가 릴리스 날짜를 지정한 경우·수정 대상이 후속 release 에만 있는 경우는 그쪽을 고른다."
fi

# ---- 기존 PR 의 base 를 참고로 표시 ----
CURRENT_BRANCH="$(git branch --show-current 2>/dev/null || true)"
if [[ -n "$CURRENT_BRANCH" ]] && command -v gh >/dev/null 2>&1; then
  PR_INFO="$(gh pr view "$CURRENT_BRANCH" --json number,baseRefName,url --jq '"#\(.number) base:\(.baseRefName) \(.url)"' 2>/dev/null || true)"
  [[ -n "$PR_INFO" ]] && log "이 브랜치의 기존 PR: $PR_INFO"
fi

# ---- 판정 ----
if [[ -z "$INTENDED_BASE" ]]; then
  log "PR 작성 시에는 base 를 명시한다: gh pr create --draft --base $RECOMMENDED ..."
  exit 0
fi

if [[ "$PROD_COUNT" != "0" && "$INTENDED_BASE" == "$MAIN_BRANCH" ]]; then
  err "프로덕션에 나가는 변경 $PROD_COUNT 건이 있으므로 --base $MAIN_BRANCH 는 불가."
  err "release/YYYYMMDD 로 내서 QA 를 거친다（대상 릴리스가 불분명하면 사용자에게 1 줄로 확인한다）."
  exit 2
fi

if [[ "$PROD_COUNT" == "0" && "$INTENDED_BASE" != "$MAIN_BRANCH" ]]; then
  warn "프로덕션에 나가는 파일이 없으므로 $MAIN_BRANCH 로 충분하다（$INTENDED_BASE 여도 해는 없다）."
fi

if [[ "$PROD_COUNT" != "0" && -n "$NEAREST_RELEASE" && "$INTENDED_BASE" != "$NEAREST_RELEASE" ]]; then
  warn "$INTENDED_BASE 는 가장 앞쪽 release（${NEAREST_RELEASE}）가 아니다. 직근 릴리스에 실을 변경이라면 $NEAREST_RELEASE 를 고른다."
fi

log "base: $INTENDED_BASE 로 PR 을 작성해도 된다."
exit 0
