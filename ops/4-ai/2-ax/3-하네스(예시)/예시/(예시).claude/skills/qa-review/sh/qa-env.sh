#!/usr/bin/env bash
# /qa-review·/qa-share 용: PR 의 변경이 QA 환경의 브랜치까지 도달했는지(backmerge 완료인지) 확인한다.
#
# QA 환경은 가장 새로운 release/* 브랜치에서 빌드된다. 그보다 이전의 release 나 main 에
# 머지한 변경은 backmerge(main → release/가장 오래된 것 → … → release/최신)로 최신 release 까지
# 옮겨져야 비로소 QA 환경에 나온다. 머지한 것만으로는 나오지 않는다.
#
# 사용법:
#   bash .claude/skills/qa-review/sh/qa-env.sh <PR 의 URL>...
#       app1·app1-frontend·app1-ai-backend 의 어느 PR 이든 된다(GitHub 의 API 로 조사하므로 로컬 checkout 은 필요 없다)
#   bash .claude/skills/qa-review/sh/qa-env.sh --qa-branch release/20261215 <PR 의 URL>...
#       QA 환경의 브랜치가 최신 release 가 아닐 때 지정한다
#       (QA 시트 「릴리스관리」의 D2~D4 에 현재 QA 환경의 브랜치가 적혀 있다)
#
# 출력(PR 별):
#   상태(미머지 / 머지 완료와 반영 대상 브랜치), QA 환경의 브랜치에 들어가 있는지,
#   반영 대상보다 뒤의 release 브랜치별 「들어가 있음 / 들어가 있지 않음」, 다음에 할 일
#
# 종료 코드:
#   0  모든 PR 이 QA 환경의 브랜치에 들어가 있음
#   2  backmerge 가 필요한 PR 이 있음
#   3  미머지 PR 이 있음(backmerge 가 필요한 PR 은 없음)
#   1  인수 오류·gh 가 없음·GitHub 를 읽지 못함

# app1·app1-frontend·app1-ai-backend 의 .claude/skills/qa-review/sh/ 에 같은 파일을 두고 있다. 고칠 때는 3개 모두 같은 내용으로 한다.
set -uo pipefail

err() { printf '\033[1;31m[qa-env:error]\033[0m %s\n' "$*" >&2; }

usage() {
  awk 'NR==1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "$0"
  exit "${1:-0}"
}

QA_BRANCH=""
PRS=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --qa-branch)
      QA_BRANCH="${2:-}"
      shift 2 || usage 1
      ;;
    -h | --help) usage 0 ;;
    *)
      [[ "$1" =~ ^https://github\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+/pull/[0-9]+$ ]] || {
        err "PR 의 URL(https://github.com/<owner>/<repo>/pull/<번호>)로 지정해 주세요: $1"
        usage 1
      }
      PRS+=("$1")
      shift
      ;;
  esac
done

[[ ${#PRS[@]} -gt 0 ]] || { err "PR 의 URL 을 지정해 주세요"; usage 1; }
[[ -z "$QA_BRANCH" || "$QA_BRANCH" =~ ^[A-Za-z0-9/_.-]+$ ]] || { err "--qa-branch 에 쓸 수 없는 문자가 있습니다: $QA_BRANCH"; exit 1; }
command -v gh > /dev/null || { err "gh 커맨드가 없습니다"; exit 1; }

NEED_BACKMERGE=0
UNMERGED=0

# sha 가 브랜치에 들어가 있는지. compare 의 base 를 브랜치, head 를 sha 로 하면,
# sha 가 브랜치의 조상(들어가 있음)이면 behind 나 identical 이 된다
contains() {
  local repo="$1" branch="$2" sha="$3" status
  status="$(gh api "repos/${repo}/compare/${branch}...${sha}" --jq .status 2> /dev/null)" || return 2
  [[ "$status" == "behind" || "$status" == "identical" ]]
}

for pr in "${PRS[@]}"; do
  repo="$(sed -E 's#^https://github.com/([^/]+/[^/]+)/pull/.*#\1#' <<< "$pr")"
  echo "$pr"

  info="$(gh pr view "$pr" --json state,baseRefName,mergeCommit --jq '[.state, .baseRefName, (.mergeCommit.oid // "")] | @tsv')" || {
    err "PR 을 읽지 못했습니다: $pr"
    exit 1
  }
  IFS=$'\t' read -r state base sha <<< "$info"

  # release/YYYYMMDD 를 날짜순으로 정렬한다
  releases="$(gh api "repos/${repo}/git/matching-refs/heads/release/" --paginate --jq '.[].ref' \
    | sed -n -E 's#^refs/heads/(release/[0-9]{8})$#\1#p' | sort)" || { err "브랜치 목록을 읽지 못했습니다: ${repo}"; exit 1; }
  qa_branch="${QA_BRANCH:-$(tail -1 <<< "$releases")}"
  [[ -n "$qa_branch" ]] || { err "release 브랜치가 없습니다: ${repo}"; exit 1; }
  grep -qx "$qa_branch" <<< "$releases" || { err "${repo} 에 ${qa_branch} 가 없습니다(있는 release: $(tr '\n' ' ' <<< "$releases"))"; exit 1; }

  if [[ "$state" != "MERGED" ]]; then
    echo "  상태: 미머지(${state}) → ${base}"
    if [[ "$base" == "$qa_branch" ]]; then
      echo "  → 머지되기 전까지 QA 환경에는 나오지 않습니다. 머지하면 QA 환경의 브랜치(${qa_branch})에 들어갑니다"
    else
      echo "  → 머지되기 전까지 QA 환경에는 나오지 않습니다. 머지 후 backmerge 도 필요합니다(QA 환경의 브랜치는 ${qa_branch})"
    fi
    UNMERGED=1
    continue
  fi
  echo "  상태: 머지 완료 → ${base}(${sha:0:9})"

  contains "$repo" "$qa_branch" "$sha"
  rc=$?
  [[ $rc -eq 2 ]] && { err "브랜치를 비교하지 못했습니다: ${qa_branch}"; exit 1; }
  if [[ $rc -eq 0 ]]; then
    echo "  QA 환경의 브랜치: ${qa_branch} … 들어가 있음"
    echo "  → QA 환경의 브랜치에 도달했습니다(QA 환경에 나오는 것은 이 브랜치의 빌드가 끝난 다음입니다)"
    continue
  fi

  echo "  QA 환경의 브랜치: ${qa_branch} … 들어가 있지 않음"
  # backmerge 는 오래된 release 에서 새 release 로만 옮긴다
  if [[ "$base" =~ ^release/[0-9]{8}$ && "$base" > "$qa_branch" ]]; then
    echo "  → 반영 대상이 QA 환경의 브랜치보다 뒤의 release 이므로, backmerge 로는 도달하지 않습니다(--qa-branch 지정을 확인해 주세요)"
    NEED_BACKMERGE=1
    continue
  fi
  # 어디에서 멈춰 있는지 알 수 있도록, 반영 대상보다 뒤의 release 를 순서대로 본다
  while IFS= read -r branch; do
    [[ -n "$branch" ]] || continue
    [[ "$base" =~ ^release/[0-9]{8}$ && "$branch" < "$base" ]] && continue
    [[ "$branch" > "$qa_branch" ]] && continue
    contains "$repo" "$branch" "$sha"
    case $? in
      0) echo "    ${branch}  들어가 있음" ;;
      1) echo "    ${branch}  들어가 있지 않음" ;;
      *) echo "    ${branch}  (비교하지 못함)" ;;
    esac
  done <<< "$releases"
  if [[ "$base" == "main" || "$base" =~ ^release/[0-9]{8}$ ]]; then
    echo "  → backmerge 가 필요합니다(${repo##*/} 리포지터리에서 /backmerge)"
  else
    echo "  → ${base} 의 변경이 main 에 들어간 뒤, backmerge 로 도달합니다(${repo##*/} 리포지터리)"
  fi
  NEED_BACKMERGE=1
done

((NEED_BACKMERGE)) && exit 2
((UNMERGED)) && exit 3
exit 0
