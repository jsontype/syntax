#!/usr/bin/env bash
# /qa-review・/qa-share 用: PR の変更が QA環境のブランチまで届いているか（backmerge 済みか）を確かめる。
#
# QA環境は、いちばん新しい release/* ブランチからビルドされる。それより前の release や main に
# マージした変更は、backmerge（main → release/最古 → … → release/最新）で最新の release まで
# 運ばれて初めて QA環境に出る。マージしただけでは出ない。
#
# 使い方:
#   bash .claude/skills/qa-review/sh/qa-env.sh <PR の URL>...
#       ilink・ilink-frontend・ilink-ai-backend のどの PR でもよい（GitHub の API で調べるので、手元の checkout は要らない）
#   bash .claude/skills/qa-review/sh/qa-env.sh --qa-branch release/20261215 <PR の URL>...
#       QA環境のブランチが最新の release でないときに指定する
#       （QAシート「リリース管理」の D2〜D4 に、現在の QA環境のブランチが書かれている）
#
# 出力（PR ごと）:
#   状態（未マージ / マージ済みと反映先ブランチ）、QA環境のブランチに入っているか、
#   反映先より後ろの release ブランチごとの「入っている / 入っていない」、次にすること
#
# 終了コード:
#   0  すべての PR が QA環境のブランチに入っている
#   2  backmerge が要る PR がある
#   3  未マージの PR がある（backmerge が要る PR は無い）
#   1  引数の誤り・gh が無い・GitHub を読めなかった

# ilink・ilink-frontend・ilink-ai-backend の .claude/skills/qa-review/sh/ に同じファイルを置いている。直すときは 3 つとも同じ内容にする。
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
        err "PR の URL（https://github.com/<owner>/<repo>/pull/<番号>）で指定してください: $1"
        usage 1
      }
      PRS+=("$1")
      shift
      ;;
  esac
done

[[ ${#PRS[@]} -gt 0 ]] || { err "PR の URL を指定してください"; usage 1; }
[[ -z "$QA_BRANCH" || "$QA_BRANCH" =~ ^[A-Za-z0-9/_.-]+$ ]] || { err "--qa-branch に使えない文字があります: $QA_BRANCH"; exit 1; }
command -v gh > /dev/null || { err "gh コマンドがありません"; exit 1; }

NEED_BACKMERGE=0
UNMERGED=0

# sha がブランチに入っているか。compare の base をブランチ、head を sha にすると、
# sha がブランチの祖先（入っている）なら behind か identical になる
contains() {
  local repo="$1" branch="$2" sha="$3" status
  status="$(gh api "repos/${repo}/compare/${branch}...${sha}" --jq .status 2> /dev/null)" || return 2
  [[ "$status" == "behind" || "$status" == "identical" ]]
}

for pr in "${PRS[@]}"; do
  repo="$(sed -E 's#^https://github.com/([^/]+/[^/]+)/pull/.*#\1#' <<< "$pr")"
  echo "$pr"

  info="$(gh pr view "$pr" --json state,baseRefName,mergeCommit --jq '[.state, .baseRefName, (.mergeCommit.oid // "")] | @tsv')" || {
    err "PR を読めませんでした: $pr"
    exit 1
  }
  IFS=$'\t' read -r state base sha <<< "$info"

  # release/YYYYMMDD を日付順に並べる
  releases="$(gh api "repos/${repo}/git/matching-refs/heads/release/" --paginate --jq '.[].ref' \
    | sed -n -E 's#^refs/heads/(release/[0-9]{8})$#\1#p' | sort)" || { err "ブランチの一覧を読めませんでした: ${repo}"; exit 1; }
  qa_branch="${QA_BRANCH:-$(tail -1 <<< "$releases")}"
  [[ -n "$qa_branch" ]] || { err "release ブランチがありません: ${repo}"; exit 1; }
  grep -qx "$qa_branch" <<< "$releases" || { err "${repo} に ${qa_branch} がありません（ある release: $(tr '\n' ' ' <<< "$releases")）"; exit 1; }

  if [[ "$state" != "MERGED" ]]; then
    echo "  状態: 未マージ（${state}）→ ${base}"
    if [[ "$base" == "$qa_branch" ]]; then
      echo "  → マージされるまで QA環境には出ない。マージすれば QA環境のブランチ（${qa_branch}）に入る"
    else
      echo "  → マージされるまで QA環境には出ない。マージ後に backmerge も要る（QA環境のブランチは ${qa_branch}）"
    fi
    UNMERGED=1
    continue
  fi
  echo "  状態: マージ済み → ${base}（${sha:0:9}）"

  contains "$repo" "$qa_branch" "$sha"
  rc=$?
  [[ $rc -eq 2 ]] && { err "ブランチを比べられませんでした: ${qa_branch}"; exit 1; }
  if [[ $rc -eq 0 ]]; then
    echo "  QA環境のブランチ: ${qa_branch} … 入っている"
    echo "  → QA環境のブランチに届いている（QA環境に出るのは、このブランチのビルドが終わってから）"
    continue
  fi

  echo "  QA環境のブランチ: ${qa_branch} … 入っていない"
  # backmerge は古い release から新しい release へしか運ばない
  if [[ "$base" =~ ^release/[0-9]{8}$ && "$base" > "$qa_branch" ]]; then
    echo "  → 反映先が QA環境のブランチより後ろの release なので、backmerge では届かない（--qa-branch の指定を確かめる）"
    NEED_BACKMERGE=1
    continue
  fi
  # どこで止まっているかが分かるよう、反映先より後ろの release を順に見る
  while IFS= read -r branch; do
    [[ -n "$branch" ]] || continue
    [[ "$base" =~ ^release/[0-9]{8}$ && "$branch" < "$base" ]] && continue
    [[ "$branch" > "$qa_branch" ]] && continue
    contains "$repo" "$branch" "$sha"
    case $? in
      0) echo "    ${branch}  入っている" ;;
      1) echo "    ${branch}  入っていない" ;;
      *) echo "    ${branch}  （比べられなかった）" ;;
    esac
  done <<< "$releases"
  if [[ "$base" == "main" || "$base" =~ ^release/[0-9]{8}$ ]]; then
    echo "  → backmerge が要る（${repo##*/} のリポジトリで /backmerge）"
  else
    echo "  → ${base} の変更が main に入ってから、backmerge で届く（${repo##*/} のリポジトリ）"
  fi
  NEED_BACKMERGE=1
done

((NEED_BACKMERGE)) && exit 2
((UNMERGED)) && exit 3
exit 0
