#!/usr/bin/env bash
# Stop hook: origin/main 에 이미 반영된 브랜치를 붙잡고 있는 worktree 를 1행으로 알린다.
#
# 목적: agent 의 worktree 가 브랜치를 계속 붙잡아 사용자의 git checkout 이
#       'already checked out' 으로 실패하는 사고를 알아차릴 수 있는 상태를 만든다.
#
# 방침:
#   - 매 턴 실행되므로 gh 나 네트워크는 쓰지 않고 로컬 ref 조작만으로 판정한다
#   - 반영 완료 브랜치 목록은 git for-each-ref --merged 로 1회만 가져온다
#     (worktree 마다 merge-base 를 호출하면 worktree 50개에 1.8초 걸린다. 1회면 0.03초)
#   - 보고만 한다. detach 도 삭제도 하지 않는다(파괴적 조작은 /cleanup-branches 를 입력했을 때만)
#   - 대상이 0건이면 완전히 무음
#   - git 리포지터리 밖 / origin/main 미취득 / 그 밖의 실패에는 조용히 exit 0
#
# 출력: jq 로 hook 의 JSON 을 조립해 공통 필드 systemMessage 에 1행을 넣는다
#       (Stop hook 은 additionalContext 를 갖지 않으므로 쓰지 않는다). jq 가 없으면
#       표준 출력에 사람이 읽을 수 있는 1행을 낸다. 어느 쪽이든 exit 0.

set -uo pipefail

exit_quietly() { exit 0; }

git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit_quietly
git rev-parse --verify -q origin/main >/dev/null 2>&1 || exit_quietly

# 이 리포지터리는 merge commit 방식이므로 origin/main 반영 여부는 ancestor 판정으로 알 수 있다.
MERGED_BRANCHES="$(git for-each-ref --merged origin/main --format='%(refname:short)' refs/heads/ 2>/dev/null || true)"
[[ -z "$MERGED_BRANCHES" ]] && exit_quietly

MAIN_WORKTREE="$(git worktree list --porcelain 2>/dev/null | awk '/^worktree /{ print substr($0, 10); exit }')"

stale_branches=""
stale_count=0

wt_path=""
while IFS= read -r line; do
  case "$line" in
    "worktree "*) wt_path="${line#worktree }" ;;
    "branch "*)
      branch="${line#branch }"
      branch="${branch#refs/heads/}"

      # 주 작업 트리 / main / master / release/* 는 대상 외
      [[ "$wt_path" == "$MAIN_WORKTREE" ]] && continue
      case "$branch" in
        main | master | release/*) continue ;;
      esac

      # 반영 완료 목록에 완전 일치로 포함되는지(외부 커맨드를 호출하지 않고 판정한다)
      case $'\n'"${MERGED_BRANCHES}"$'\n' in
        *$'\n'"${branch}"$'\n'*)
          stale_count=$((stale_count + 1))
          if [[ "$stale_count" -le 3 ]]; then
            stale_branches="${stale_branches:+${stale_branches}, }${branch}"
          fi
          ;;
      esac
      ;;
  esac
done < <(git worktree list --porcelain 2>/dev/null)

[[ "$stale_count" -eq 0 ]] && exit_quietly

if [[ "$stale_count" -gt 3 ]]; then
  stale_branches="${stale_branches} 외 $((stale_count - 3))개"
fi

message="[worktree] origin/main 에 반영 완료된 브랜치를 붙잡은 worktree 가 ${stale_count} 개 있습니다(${stale_branches}). /cleanup-branches 로 정리할 수 있습니다."

if command -v jq >/dev/null 2>&1; then
  jq -n --arg message "$message" '{ systemMessage: $message }'
else
  printf '%s\n' "$message"
fi

exit 0
