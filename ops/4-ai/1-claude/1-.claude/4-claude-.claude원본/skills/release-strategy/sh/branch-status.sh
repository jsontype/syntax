#!/usr/bin/env bash
# 長命ブランチ（main / release/* / live_*）の位置関係と、指定パス・文字列の所在を出す。
#
# 使い方:
#   bash .claude/skills/release-strategy/sh/branch-status.sh                   # 位置関係だけ
#   bash .claude/skills/release-strategy/sh/branch-status.sh <path> [<path>]   # 指定パスの差分がどのブランチに在るか
#   bash .claude/skills/release-strategy/sh/branch-status.sh --grep <pattern>  # 文字列がどのブランチに在るか
#
# 目的: main だけを見て「差分がない」「未実装」と断定する事故を防ぐ。
#       機能は release/* に先に入り、main へ戻るのはリリース時の PR のときであるため、
#       main の内容は各 release より数百コミット遅れていることがある。
#
# 環境変数: REMOTE(既定 origin) / MAIN_BRANCH(既定 main) / NO_FETCH=1 で fetch を抑止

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
        err "--grep には検索文字列が必要です。"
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
  err "git リポジトリの中で実行してください。"
  exit 1
}

if [[ -z "${NO_FETCH:-}" ]]; then
  git fetch "$REMOTE" --prune -q 2>/dev/null || err "git fetch に失敗しました（ローカルの ref で表示します）。"
fi

MAIN_REF="$REMOTE/$MAIN_BRANCH"
git rev-parse --verify -q "$MAIN_REF" >/dev/null || {
  err "$MAIN_REF が見つかりません。"
  exit 1
}

BRANCHES="$(
  {
    git for-each-ref --format='%(refname:short)' "refs/remotes/$REMOTE/release/*" 2>/dev/null | sort
    git for-each-ref --format='%(refname:short)' "refs/remotes/$REMOTE/live_*" 2>/dev/null | sort
  } | sed '/^$/d'
)"

log "$MAIN_REF: $(git log -1 --format='%h %ci %s' "$MAIN_REF" | cut -c1-100)"
log "位置関係（$MAIN_REF 基準。+ = main に無いコミット数 / - = main にあって未取込のコミット数）"
while IFS= read -r b; do
  [[ -z "$b" ]] && continue
  ahead="$(git rev-list --count "$MAIN_REF..$b" 2>/dev/null || echo '?')"
  behind="$(git rev-list --count "$b..$MAIN_REF" 2>/dev/null || echo '?')"
  last="$(git log -1 --format='%ci' "$b" 2>/dev/null | cut -d' ' -f1)"
  note=""
  [[ "$behind" != "0" && "$behind" != "?" && "$b" == "$REMOTE/release/"* ]] && note="  ← /backmerge 未実施"
  printf '    %-45s +%-5s -%-5s 最終 %s%s\n' "${b#"$REMOTE"/}" "$ahead" "$behind" "$last" "$note"
done <<EOF
$BRANCHES
EOF

if [[ ${#PATHS[@]} -gt 0 ]]; then
  log "指定パスの差分（$MAIN_REF との比較）: ${PATHS[*]}"
  main_last="$(git log -1 --format='%ci %s' "$MAIN_REF" -- "${PATHS[@]}" 2>/dev/null | cut -c1-80)"
  printf '    %-45s %s\n' "$MAIN_BRANCH" "最終更新 ${main_last:-（履歴なし）}"
  while IFS= read -r b; do
    [[ -z "$b" ]] && continue
    if git diff --quiet "$MAIN_REF" "$b" -- "${PATHS[@]}" 2>/dev/null; then
      printf '    %-45s %s\n' "${b#"$REMOTE"/}" "差分なし"
    else
      b_last="$(git log -1 --format='%ci %s' "$b" -- "${PATHS[@]}" 2>/dev/null | cut -c1-80)"
      printf '    %-45s %s\n' "${b#"$REMOTE"/}" "差分あり  最終更新 ${b_last:-（履歴なし）}"
    fi
  done <<EOF
$BRANCHES
EOF
fi

if [[ -n "$GREP_PATTERN" ]]; then
  log "文字列の所在: $GREP_PATTERN"
  while IFS= read -r b; do
    [[ -z "$b" ]] && continue
    hits="$(git grep -l -e "$GREP_PATTERN" "$b" -- 2>/dev/null | wc -l | tr -d ' ')"
    printf '    %-45s %s 件\n' "${b#"$REMOTE"/}" "$hits"
  done <<EOF
$MAIN_REF
$BRANCHES
EOF
fi

exit 0
