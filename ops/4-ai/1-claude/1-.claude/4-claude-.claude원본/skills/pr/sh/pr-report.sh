#!/usr/bin/env bash
# PR の報告行を、リンクが壊れない形で・実際の状態つきで出力する。出力をそのまま報告に貼る。
#
# 使い方:
#   bash .claude/skills/pr/sh/pr-report.sh                              # 現在のブランチの PR
#   bash .claude/skills/pr/sh/pr-report.sh 2557 2558                    # PR 番号・ブランチ名・URL を複数指定
#   bash .claude/skills/pr/sh/pr-report.sh --repo jsontyper/ilink-frontend 5610
#
# 出力形式（1 PR につき 1 行。番号が URL へのリンクになっている）:
#   [#2557](https://github.com/jsontyper/ilink/pull/2557) Draft / base: release/20260915 ← fix/xxx / fix(security): 〜
#   [#2712](https://github.com/jsontyper/ilink/pull/2712) MERGED 2026-09-20 15:39 JST / base: release/20260929 ← fix/yyy / fix(company-web): 〜
#
# 状態は gh から毎回取り直す。記憶や前回の出力から「未マージ」「マージ済み」を書かない
# （マージ済みの PR を未マージと報告する事故が実際に起きている）。
#
# 番号を Markdown のリンクにして URL を括弧で閉じるため、直後に和文や記号が続いても
# リンクが壊れない（生の URL を裸で置くと、後ろの `（Draft）`・`**`・句読点まで
# URL の一部として解釈されて 404 になる）。
#
# 最後に、MERGED / CLOSED なのにローカルに残っているブランチ / worktree を列挙する
# （片付け忘れの検出。削除はしない。実行するのは /cleanup-branches）。
#
# 終了コード: 0 正常 / 1 PR が見つからない・gh が無い

set -uo pipefail

command -v gh >/dev/null 2>&1 || {
  printf '[pr-report:error] gh CLI が見つかりません。\n' >&2
  exit 1
}
command -v jq >/dev/null 2>&1 || {
  printf '[pr-report:error] jq が見つかりません。\n' >&2
  exit 1
}

REPO=""
TARGETS=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --repo)
      [[ $# -ge 2 ]] || { printf '[pr-report:error] --repo の値がありません。\n' >&2; exit 1; }
      REPO="$2"
      shift 2
      ;;
    -h | --help)
      awk 'NR==1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "$0"
      exit 0
      ;;
    *)
      TARGETS+=("$1")
      shift
      ;;
  esac
done

if [[ "${#TARGETS[@]}" -eq 0 ]]; then
  branch="$(git branch --show-current 2>/dev/null || true)"
  if [[ -z "$branch" ]]; then
    printf '[pr-report:error] PR 番号かブランチ名を指定してください。\n' >&2
    exit 1
  fi
  TARGETS=("$branch")
fi

# 現在のリポジトリ。--repo でこれ以外を見ているときは、ローカルの残骸判定を行わない
CURRENT_REPO="$(git config --get remote.origin.url 2>/dev/null |
  sed -E 's#^(git@|https://|ssh://git@)?github\.com[:/]##; s#\.git$##')"

# gh が返す ISO8601(UTC) を JST の "YYYY-MM-DD HH:MM" にする。
# 一度 epoch 秒に落としてから JST で書き戻す（TZ を付けずに解釈させると UTC のまま出る）。
# GNU date / BSD date の両方に対応する。
to_jst() {
  local iso="$1" epoch=""
  [[ -z "$iso" || "$iso" == "null" ]] && return 0
  if epoch="$(date -u -d "$iso" '+%s' 2>/dev/null)" && [[ -n "$epoch" ]]; then
    TZ=Asia/Tokyo date -d "@${epoch}" '+%Y-%m-%d %H:%M' 2>/dev/null && return 0
  fi
  if epoch="$(date -ju -f '%Y-%m-%dT%H:%M:%SZ' "$iso" '+%s' 2>/dev/null)" && [[ -n "$epoch" ]]; then
    TZ=Asia/Tokyo date -r "$epoch" '+%Y-%m-%d %H:%M' 2>/dev/null && return 0
  fi
  printf '%s' "$iso"
}

status=0
LEFTOVERS=()

for target in "${TARGETS[@]}"; do
  if [[ -n "$REPO" ]]; then
    json="$(gh pr view "$target" --repo "$REPO" --json number,title,baseRefName,headRefName,isDraft,state,url,mergedAt 2>/dev/null)"
  else
    json="$(gh pr view "$target" --json number,title,baseRefName,headRefName,isDraft,state,url,mergedAt 2>/dev/null)"
  fi
  if [[ -z "$json" ]]; then
    printf '[pr-report:error] PR が見つかりません: %s\n' "$target" >&2
    status=1
    continue
  fi

  state="$(printf '%s' "$json" | jq -r '.state')"
  is_draft="$(printf '%s' "$json" | jq -r '.isDraft')"
  merged_at="$(to_jst "$(printf '%s' "$json" | jq -r '.mergedAt // empty')")"
  head_ref="$(printf '%s' "$json" | jq -r '.headRefName')"

  # OPEN かつ Draft のときだけ Draft と書く。それ以外は GitHub の状態をそのまま出す
  label="$state"
  [[ "$state" == "OPEN" && "$is_draft" == "true" ]] && label="Draft"
  [[ -n "$merged_at" ]] && label="${label} ${merged_at} JST"

  printf '%s' "$json" | jq -r --arg label "$label" '
    "[#\(.number)](\(.url)) \($label) / base: \(.baseRefName) ← \(.headRefName) / \(.title)"
  '

  # MERGED / CLOSED なのにローカルにブランチや worktree が残っていないか
  # （main / master / release/* が head の PR もあるが、長命ブランチは片付けの対象にしない）
  case "$head_ref" in main | master | release/*) is_long_lived=true ;; *) is_long_lived=false ;; esac
  if [[ "$state" != "OPEN" && "$is_long_lived" == "false" && ( -z "$REPO" || "$REPO" == "$CURRENT_REPO" ) ]]; then
    if git show-ref --verify --quiet "refs/heads/${head_ref}" 2>/dev/null; then
      wt="$(git worktree list --porcelain 2>/dev/null |
        awk -v b="refs/heads/${head_ref}" '
          /^worktree /{ p = substr($0, 10) }
          $0 == "branch " b { print p; exit }')"
      LEFTOVERS+=("#$(printf '%s' "$json" | jq -r '.number') ${state} ${head_ref}${wt:+ (worktree: ${wt})}")
    fi
  fi
done

if [[ "${#LEFTOVERS[@]}" -gt 0 ]]; then
  printf '\n[pr-report] マージ / クローズ済みなのにローカルに残っています:\n'
  for l in "${LEFTOVERS[@]}"; do
    printf '  - %s\n' "$l"
  done
  printf '  片付け: bash .claude/skills/cleanup-branches/sh/cleanup-branches.sh\n'
fi

exit "$status"
