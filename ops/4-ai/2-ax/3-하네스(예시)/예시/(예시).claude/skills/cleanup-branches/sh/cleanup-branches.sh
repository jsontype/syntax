#!/usr/bin/env bash
# /cleanup-branches 용: 머지 / 클로즈된 PR 에 대응하는 worktree 와 로컬 브랜치를 정리한다.
#   1. git fetch --prune
#   2. worktree 와 로컬 브랜치를 나열하고 각 브랜치의 PR 상태를 gh 로 조회
#   3. PR 이 MERGED / CLOSED 인 브랜치만 삭제 대상으로 삼는다
#   4. 대상 worktree 를 git worktree remove → 로컬 브랜치를 git branch -d
#      (-d 는 「현재 HEAD 에 반영되어 있는가」로 판정하므로 release 브랜치에
#       머지된 브랜치는 거부된다. 반영 대상을 HEAD 로 한 임시 worktree 에서
#       -d 를 다시 실행해 강제 삭제에 기대지 않고 판정이 성립하게 한다)
#   5. --remote 를 지정했을 때만 원격 브랜치도 삭제한다
#   6. 「삭제한 worktree / 삭제한 브랜치 / 건너뛴 대상과 이유」를 출력한다
#   7. 원격은 사라졌는데 로컬에 남은 추적 브랜치(stale)를 보고한다(삭제는 하지 않는다)
#
# 「머지 후 뒷정리를 매번 한다」는 것은 프롬프트의 기억으로는 지켜지지 않음이 실증되었으므로,
# 삭제 조건과 보호 조건을 결정적으로 스크립트에 고정한다.
#
# 절대 건드리지 않는 것(삭제의 안전 조건):
#   main / master / release/*(릴리스 계열은 PR 유무와 관계없이 보호한다)
#   현재 checkout 중인 브랜치 / 주 작업 트리에서 checkout 중인 브랜치
#   PR 이 OPEN 인 브랜치
#   PR 이 1건도 없는 브랜치(작업 예정인 브랜치를 지우는 사고를 막는다)
#   미커밋 변경이 있는 worktree(건너뛰고 이유를 보고)
#
# 사용법:
#   bash .claude/skills/cleanup-branches/sh/cleanup-branches.sh [--dry-run] [--remote]
#
# 옵션:
#   --dry-run   삭제하지 않고 대상 목록과 건너뛴 이유만 출력한다
#   --remote    로컬 삭제에 성공한 브랜치의 원격 추적 브랜치도 삭제한다(기본은 삭제하지 않음)
#   -h, --help  이 도움말을 표시한다
#
# 종료 코드:
#   0   정상 종료(삭제 대상 0건 포함. 개별 건너뛰기는 실패로 보지 않는다)
#   1   중단(인수 오류 · gh / jq 미설치 · git 저장소 밖 · git fetch 실패),
#       그리고 PR 상태를 조회하지 못한 브랜치가 있었던 경우(그 브랜치는 건드리지 않고 계속한다)
#
# 금지(이 스크립트에서는 하지 않는다):
#   git branch -D(강제 삭제)
#   PR 없는 브랜치 삭제 / OPEN 인 PR 의 브랜치 삭제
#   git worktree remove --force
#     예외: 이 스크립트가 -d 를 위해 직접 만든 임시 worktree 를 치울 때만 사용한다.
#     --no-checkout 으로 만들기 때문에 index 가 「전체 파일 삭제」 상태로 보여 --force 없이는
#     제거할 수 없다. 사용자의 worktree 에는 사용하지 않는다.

set -uo pipefail

DRY_RUN=false
DELETE_REMOTE=false

usage() {
  awk 'NR==1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "$0"
  exit "${1:-0}"
}

log() { printf '\033[1;34m[cleanup]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[cleanup:skip]\033[0m %s\n' "$*"; }
err() { printf '\033[1;31m[cleanup:error]\033[0m %s\n' "$*" >&2; }

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) DRY_RUN=true; shift ;;
    --remote) DELETE_REMOTE=true; shift ;;
    -h | --help) usage 0 ;;
    -D | --force | -f)
      err "강제 삭제는 하지 않습니다. '$1' 는 사용할 수 없습니다."
      exit 1
      ;;
    *) err "알 수 없는 인수: $1"; usage 1 ;;
  esac
done

for cmd in gh jq; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    err "${cmd} 명령을 찾을 수 없습니다. PR 상태를 판정할 수 없어 중단합니다."
    exit 1
  fi
done

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  err "git 저장소 밖에서 실행되었습니다."
  exit 1
fi
cd "$(git rev-parse --show-toplevel)"

# 주 작업 트리(git worktree list 의 맨 앞)는 삭제 대상에서 반드시 제외한다.
MAIN_WORKTREE="$(git worktree list --porcelain | awk '/^worktree /{ print substr($0, 10); exit }')"
CURRENT_BRANCH="$(git symbolic-ref --short -q HEAD || echo '')"

WT_MAP="$(mktemp -t cleanup-branches-wt.XXXXXX)"
DETACHED_MAP="$(mktemp -t cleanup-branches-detached.XXXXXX)"
trap 'rm -f "$WT_MAP" "$DETACHED_MAP"' EXIT

# 1. 원격의 최신 상태를 가져온다(삭제된 원격 브랜치의 추적도 제거)
log "git fetch --prune"
if ! git fetch --prune; then
  err "git fetch --prune 에 실패했습니다."
  exit 1
fi

# 2. worktree 를 나열해 「브랜치 → worktree 경로」 대응표를 만든다
wt_path=""
while IFS= read -r line; do
  case "$line" in
    "worktree "*) wt_path="${line#worktree }" ;;
    "branch "*)
      wt_branch="${line#branch }"
      printf '%s\t%s\n' "${wt_branch#refs/heads/}" "$wt_path" >>"$WT_MAP"
      ;;
    "detached") printf '%s\n' "$wt_path" >>"$DETACHED_MAP" ;;
  esac
done < <(git worktree list --porcelain)

worktree_of() {
  awk -F'\t' -v b="$1" '$1 == b { print $2; exit }' "$WT_MAP"
}

GH_FAILED=false

# PR 상태를 조회한다. 한 번만 재시도하고, 그래도 가져오지 못하면 1 을 반환한다
# (일시적인 API 에러 하나로 정리 전체를 멈추지 않는다. 다만 종료 코드에는 반영한다).
pr_state_json() {
  local b="$1" out=""
  local attempt
  for attempt in 1 2; do
    out="$(gh pr list --head "$b" --state all --json number,state 2>/dev/null)"
    if [[ -n "$out" ]]; then
      printf '%s' "$out"
      return 0
    fi
  done
  return 1
}

REMOVED_WORKTREES=()
DELETED_BRANCHES=()
DELETED_REMOTES=()
SKIPPED=()
TARGET_BRANCHES=()
TARGET_LABELS=()

# 3. 로컬 브랜치를 하나씩 판정한다
while IFS= read -r branch; do
  [[ -z "$branch" ]] && continue

  # main / master / release/* 는 PR 상태와 관계없이 보호한다(장수 브랜치)
  case "$branch" in
    main | master) continue ;;
    release/*)
      SKIPPED+=("${branch}: 릴리스 브랜치이므로 보호")
      continue
      ;;
  esac

  if [[ "$branch" == "$CURRENT_BRANCH" ]]; then
    SKIPPED+=("${branch}: 현재 checkout 중인 브랜치")
    continue
  fi

  wt="$(worktree_of "$branch")"
  if [[ -n "$wt" && "$wt" == "$MAIN_WORKTREE" ]]; then
    SKIPPED+=("${branch}: 주 작업 트리(${wt})에서 checkout 중")
    continue
  fi

  if ! pr_json="$(pr_state_json "$branch")"; then
    err "gh pr list 에 실패했습니다(branch: ${branch}). 이 브랜치는 건드리지 않고 계속합니다."
    SKIPPED+=("${branch}: PR 상태를 조회하지 못함(gh pr list 실패)")
    GH_FAILED=true
    continue
  fi

  pr_count="$(printf '%s' "$pr_json" | jq 'length')"
  if [[ "$pr_count" == "0" ]]; then
    SKIPPED+=("${branch}: PR 이 없음(작업 예정일 수 있어 삭제하지 않음)")
    continue
  fi

  open_pr="$(printf '%s' "$pr_json" | jq -r '[.[] | select(.state == "OPEN") | .number] | first // empty')"
  if [[ -n "$open_pr" ]]; then
    SKIPPED+=("${branch}: PR #${open_pr} 이 OPEN")
    continue
  fi

  pr_label="$(printf '%s' "$pr_json" | jq -r '[.[] | "#\(.number) \(.state)"] | join(", ")')"

  if [[ -n "$wt" ]]; then
    if [[ ! -d "$wt" ]]; then
      SKIPPED+=("${branch}: worktree 경로가 없음(${wt}). git worktree prune 을 실행해 주세요")
      continue
    fi
    if [[ -n "$(git -C "$wt" status --porcelain 2>/dev/null)" ]]; then
      SKIPPED+=("${branch}: worktree 에 미커밋 변경 있음(${wt})")
      continue
    fi
  fi

  TARGET_BRANCHES+=("$branch")
  TARGET_LABELS+=("${branch} [${pr_label}]${wt:+ worktree: ${wt}}")
done < <(git for-each-ref --format='%(refname:short)' refs/heads/)

# 4. 대상이 없으면 여기서 종료(정상 종료)
if [[ "${#TARGET_BRANCHES[@]}" -eq 0 ]]; then
  log "삭제 대상이 없습니다(PR 이 MERGED / CLOSED 인 브랜치를 찾지 못했습니다)."
else
  log "삭제 대상 ${#TARGET_BRANCHES[@]} 건:"
  for label in "${TARGET_LABELS[@]}"; do
    printf '  - %s\n' "$label"
  done
fi

# 브랜치 끝을 반영하고 있는 원격 브랜치(main / master / release/*)를 하나 반환한다.
# 반영 대상이 없으면 1 을 반환한다(=정말로 미머지이므로 삭제하지 않는다).
merge_target_of() {
  local branch="$1" ref
  for ref in $(git for-each-ref --format='%(refname)' \
    refs/remotes/origin/main refs/remotes/origin/master 'refs/remotes/origin/release/*'); do
    if git merge-base --is-ancestor "refs/heads/${branch}" "$ref" 2>/dev/null; then
      printf '%s\n' "$ref"
      return 0
    fi
  done
  return 1
}

# 반영 대상을 detached HEAD 로 한 임시 worktree 에서 git branch -d 를 실행한다.
# -d 의 판정 기준을 「현재 브랜치」에서 「반영 대상」으로 옮기기 위한 발판일 뿐이며,
# --no-checkout 이므로 파일은 펼치지 않는다(큰 저장소에서도 순식간에 끝난다).
delete_branch_from_target() {
  local branch="$1" target="$2" wt rc=0
  wt="$(mktemp -d)/wt"
  if ! git worktree add --no-checkout --detach "$wt" "$target" >/dev/null 2>&1; then
    return 1
  fi
  git -C "$wt" branch -d "$branch" >/dev/null 2>&1 || rc=1
  # --no-checkout 의 worktree 는 index 가 전체 파일 삭제 상태로 보이므로 --force 가 필요하다.
  # 직접 만든 임시 worktree 에만 사용한다(헤더의 금지 사항에 대한 예외).
  git worktree remove --force "$wt" >/dev/null 2>&1 || true
  git worktree prune >/dev/null 2>&1 || true
  return "$rc"
}

if [[ "$DRY_RUN" == true ]]; then
  log "--dry-run 이므로 삭제는 하지 않습니다."
else
  for branch in ${TARGET_BRANCHES[@]+"${TARGET_BRANCHES[@]}"}; do
    wt="$(worktree_of "$branch")"

    # 4-1. worktree 를 먼저 제거한다(브랜치를 잡고 있는 상태로는 branch -d 가 실패한다)
    if [[ -n "$wt" ]]; then
      log "git worktree remove ${wt}"
      if git worktree remove "$wt"; then
        REMOVED_WORKTREES+=("$wt")
      else
        SKIPPED+=("${branch}: worktree 삭제 실패(${wt}). 브랜치도 남겨 둡니다")
        continue
      fi
    fi

    # 4-2. 로컬 브랜치를 삭제(-d 만 사용. -D 는 쓰지 않는다)
    log "git branch -d ${branch}"
    if git branch -d "$branch"; then
      DELETED_BRANCHES+=("$branch")
    else
      # -d 는 「현재 HEAD 에 반영되어 있는가」로 판정한다. release 브랜치에
      # 머지된 브랜치는 로컬 HEAD 가 다른 계통이면 거부되므로,
      # 반영 대상을 HEAD 로 한 임시 worktree 에서 -d 를 다시 실행한다.
      if target="$(merge_target_of "$branch")"; then
        log "git branch -d ${branch}(${target#refs/remotes/} 를 HEAD 로 한 임시 worktree 에서)"
        if delete_branch_from_target "$branch" "$target"; then
          DELETED_BRANCHES+=("$branch")
        else
          SKIPPED+=("${branch}: ${target#refs/remotes/} 에는 반영되었으나 -d 가 거부. 내용을 확인하고 수동으로 삭제해 주세요")
          continue
        fi
      else
        SKIPPED+=("${branch}: main / release 어디에도 반영되지 않아 -d 가 거부(PR 이 CLOSED 일 수 있음). 내용을 확인하고 수동으로 삭제해 주세요")
        continue
      fi
    fi

    # 4-3. --remote 를 지정했을 때만 원격 브랜치를 삭제한다
    if [[ "$DELETE_REMOTE" == true ]]; then
      if git ls-remote --exit-code --heads origin "$branch" >/dev/null 2>&1; then
        log "git push origin --delete ${branch}"
        if git push origin --delete "$branch"; then
          DELETED_REMOTES+=("$branch")
        else
          SKIPPED+=("${branch}: 원격 브랜치 삭제 실패")
        fi
      fi
    fi
  done
fi

# 5. 참고 정보: detached HEAD 의 worktree 는 브랜치 판정이 불가능하므로 대상 외로 보고한다
if [[ -s "$DETACHED_MAP" ]]; then
  while IFS= read -r dwt; do
    [[ -z "$dwt" ]] && continue
    SKIPPED+=("(detached) ${dwt}: detached HEAD 의 worktree(브랜치를 알 수 없어 대상 외)")
  done <"$DETACHED_MAP"
fi

# 6. 원격은 사라졌는데 로컬에 남은 추적 브랜치(stale)를 모은다(보고만 · 삭제하지 않음)
# 행 머리가 `*`(현재 브랜치) / `+`(다른 worktree 에서 checkout 중)인 경우는
# $1 이 기호가 되므로 $2 를 브랜치명으로 가져온다.
GONE=()
while IFS= read -r gone_branch; do
  [[ -n "$gone_branch" ]] && GONE+=("$gone_branch")
done < <(
  git branch -vv |
    awk '/\[.*: gone\]/ { if ($1 == "*" || $1 == "+") print $2; else print $1 }' || true
)

# 7. 요약
printf '\n'
log "===== 요약 ====="

if [[ "${#REMOVED_WORKTREES[@]}" -gt 0 ]]; then
  log "삭제한 worktree (${#REMOVED_WORKTREES[@]}):"
  for w in "${REMOVED_WORKTREES[@]}"; do printf '  - %s\n' "$w"; done
else
  log "삭제한 worktree: 없음"
fi

if [[ "${#DELETED_BRANCHES[@]}" -gt 0 ]]; then
  log "삭제한 브랜치 (${#DELETED_BRANCHES[@]}):"
  for b in "${DELETED_BRANCHES[@]}"; do printf '  - %s\n' "$b"; done
else
  log "삭제한 브랜치: 없음"
fi

if [[ "$DELETE_REMOTE" == true ]]; then
  if [[ "${#DELETED_REMOTES[@]}" -gt 0 ]]; then
    log "삭제한 원격 브랜치 (${#DELETED_REMOTES[@]}):"
    for b in "${DELETED_REMOTES[@]}"; do printf '  - %s\n' "$b"; done
  else
    log "삭제한 원격 브랜치: 없음"
  fi
fi

if [[ "${#GONE[@]}" -gt 0 ]]; then
  log "원격에서 삭제되었으나 로컬에 남은 추적 브랜치 (${#GONE[@]})(보고만 · 자동 삭제하지 않습니다):"
  for b in "${GONE[@]}"; do printf '  - %s\n' "$b"; done
fi

if [[ "${#SKIPPED[@]}" -gt 0 ]]; then
  log "건너뜀 (${#SKIPPED[@]}):"
  for s in "${SKIPPED[@]}"; do warn "$s"; done
else
  log "건너뜀: 없음"
fi

log "완료했습니다"

if [[ "$GH_FAILED" == true ]]; then
  err "PR 상태를 조회하지 못한 브랜치가 있었습니다. gh auth status / 네트워크를 확인하고 다시 실행해 주세요."
  exit 1
fi
