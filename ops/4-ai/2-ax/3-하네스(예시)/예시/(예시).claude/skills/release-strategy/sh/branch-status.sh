#!/usr/bin/env bash
# 장수 브랜치(main / release/* / live_*)의 위치 관계와 지정 경로·문자열의 소재를 출력한다.
#
# 사용법:
#   bash .claude/skills/release-strategy/sh/branch-status.sh                   # 위치 관계만
#   bash .claude/skills/release-strategy/sh/branch-status.sh <path> [<path>]   # 지정 경로의 차이가 어느 브랜치에 있는지
#   bash .claude/skills/release-strategy/sh/branch-status.sh --grep <pattern>  # 문자열이 어느 브랜치에 있는지
#
# 목적: main 만 보고 「차이가 없다」「미구현」이라고 단정하는 사고를 막는다.
#       기능은 release/* 에 먼저 들어가고 main 으로 돌아오는 것은 릴리스 PR 때이므로
#       main 의 내용은 각 release 보다 수백 커밋 뒤처져 있을 수 있다.
#
# 환경 변수: REMOTE(기본 origin) / MAIN_BRANCH(기본 main) / NO_FETCH=1 로 fetch 억제

set -uo pipefail

REMOTE="${REMOTE:-origin}"
MAIN_BRANCH="${MAIN_BRANCH:-main}"
GREP_PATTERN=""

log() { printf '\033[1;34m[branch-status]\033[0m %s\n' "$*"; }
err() { printf '\033[1;31m[branch-status:error]\033[0m %s\n' "$*" >&2; }

usage() {
  awk 'NR==1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "$0"
  exit "${1:-0}"
}

PATHS=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --grep)
      if [[ $# -lt 2 ]]; then
        err "--grep 에는 검색 문자열이 필요합니다."
        exit 1
      fi
      GREP_PATTERN="$2"
      shift 2
      ;;
    -h | --help) usage 0 ;;
    *)
      PATHS+=("$1")
      shift
      ;;
  esac
done

git rev-parse --is-inside-work-tree >/dev/null 2>&1 || {
  err "git 저장소 안에서 실행해 주세요."
  exit 1
}

if [[ -z "${NO_FETCH:-}" ]]; then
  git fetch "$REMOTE" --prune -q 2>/dev/null || err "git fetch 에 실패했습니다(로컬 ref 로 표시합니다)."
fi

MAIN_REF="$REMOTE/$MAIN_BRANCH"
git rev-parse --verify -q "$MAIN_REF" >/dev/null || {
  err "$MAIN_REF 를 찾을 수 없습니다."
  exit 1
}

BRANCHES="$(
  {
    git for-each-ref --format='%(refname:short)' "refs/remotes/$REMOTE/release/*" 2>/dev/null | sort
    git for-each-ref --format='%(refname:short)' "refs/remotes/$REMOTE/live_*" 2>/dev/null | sort
  } | sed '/^$/d'
)"

log "$MAIN_REF: $(git log -1 --format='%h %ci %s' "$MAIN_REF" | cut -c1-100)"
log "위치 관계($MAIN_REF 기준. + = main 에 없는 커밋 수 / - = main 에 있고 아직 반영되지 않은 커밋 수)"
while IFS= read -r b; do
  [[ -z "$b" ]] && continue
  ahead="$(git rev-list --count "$MAIN_REF..$b" 2>/dev/null || echo '?')"
  behind="$(git rev-list --count "$b..$MAIN_REF" 2>/dev/null || echo '?')"
  last="$(git log -1 --format='%ci' "$b" 2>/dev/null | cut -d' ' -f1)"
  note=""
  [[ "$behind" != "0" && "$behind" != "?" && "$b" == "$REMOTE/release/"* ]] && note="  ← /backmerge 미실시"
  printf '    %-45s +%-5s -%-5s 최종 %s%s\n' "${b#"$REMOTE"/}" "$ahead" "$behind" "$last" "$note"
done <<EOF
$BRANCHES
EOF

if [[ ${#PATHS[@]} -gt 0 ]]; then
  log "지정 경로의 차이($MAIN_REF 와 비교): ${PATHS[*]}"
  main_last="$(git log -1 --format='%ci %s' "$MAIN_REF" -- "${PATHS[@]}" 2>/dev/null | cut -c1-80)"
  printf '    %-45s %s\n' "$MAIN_BRANCH" "최종 갱신 ${main_last:-(이력 없음)}"
  while IFS= read -r b; do
    [[ -z "$b" ]] && continue
    if git diff --quiet "$MAIN_REF" "$b" -- "${PATHS[@]}" 2>/dev/null; then
      printf '    %-45s %s\n' "${b#"$REMOTE"/}" "차이 없음"
    else
      b_last="$(git log -1 --format='%ci %s' "$b" -- "${PATHS[@]}" 2>/dev/null | cut -c1-80)"
      printf '    %-45s %s\n' "${b#"$REMOTE"/}" "차이 있음  최종 갱신 ${b_last:-(이력 없음)}"
    fi
  done <<EOF
$BRANCHES
EOF
fi

if [[ -n "$GREP_PATTERN" ]]; then
  log "문자열의 소재: $GREP_PATTERN"
  while IFS= read -r b; do
    [[ -z "$b" ]] && continue
    hits="$(git grep -l -e "$GREP_PATTERN" "$b" -- 2>/dev/null | wc -l | tr -d ' ')"
    printf '    %-45s %s 건\n' "${b#"$REMOTE"/}" "$hits"
  done <<EOF
$MAIN_REF
$BRANCHES
EOF
fi

exit 0
