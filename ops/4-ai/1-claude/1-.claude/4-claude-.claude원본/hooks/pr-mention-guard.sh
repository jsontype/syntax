#!/usr/bin/env bash
# Stop hook: PR への言及を報告する前に、URL とマージ状態を実際の GitHub と突き合わせる。
#
# 目的: 報告に出てくる PR の表記と状態を、skill の発動に関係なく検査する。
#       表記の規則は pr skill にあるが、skill が読み込まれない文脈（過去の PR への言及・
#       進捗報告・一覧表）では効かない。
#
# 検査は 3 つ。どれかに当たったら stderr に指示を書いて exit 2（Stop をブロック）する。
#
#   1. リンクが無い   — 番号だけの参照は 1 クリックで開けず、どのリポジトリかも分からない
#   2. 状態が違う     — 「未マージ」「マージ済み」の言明が gh の実際の状態と食い違っている
#   3. 片付けていない — マージ / クローズ済みの PR のブランチがローカルに残っている
#                        （実行中のリポジトリの PR だけ。main / master / release/* は対象外）
#
# 2 は記憶で書いた状態が古くなると起きる。数分前のマージでも入れ違いになり、
# 受け取る側からは検証しようがない誤りになるため、言明のたびに gh と突き合わせる。
#
# 方針:
#   - 判定材料は last_assistant_message と gh だけ。本文の行単位で状態の言明を見る
#   - リンク / URL の PR は URL のリポジトリで照合する。リポジトリを書かない `#123` は実行中の
#     リポジトリと見なすが、本文に同じ番号の URL が他リポジトリにだけあるならそちらと見なす
#   - 番号が PR か issue かは不変なのでキャッシュする（issue は対象外）
#   - 状態は変わるのでキャッシュしない。gh の呼び出し回数には上限を設ける
#   - gh が無い / 未認証 / 番号を解決できない場合は黙って見逃す（作業を止めない側に倒す）
#   - stop_hook_active が true のときは何もしない（ブロックのループを避ける）
#   - 環境変数 PR_MENTION_GUARD=off で無効化できる
#
# 出力: 違反があるときだけ stderr に指示を書いて exit 2。それ以外は無音で exit 0。

set -uo pipefail

exit_quietly() { exit 0; }

[[ "${PR_MENTION_GUARD:-on}" == "off" ]] && exit_quietly

command -v jq >/dev/null 2>&1 || exit_quietly
command -v gh >/dev/null 2>&1 || exit_quietly

input="$(cat)"
[[ -z "$input" ]] && exit_quietly

# 既に 1 度ブロックした後なら何もしない（Stop hook のループ防止）
active="$(printf '%s' "$input" | jq -r '.stop_hook_active // false' 2>/dev/null)" || exit_quietly
[[ "$active" == "true" ]] && exit_quietly

msg="$(printf '%s' "$input" | jq -r '.last_assistant_message // empty' 2>/dev/null)"
if [[ -z "$msg" ]]; then
  # last_assistant_message を持たない版のための代替。transcript の最後の assistant テキストを読む
  transcript="$(printf '%s' "$input" | jq -r '.transcript_path // empty' 2>/dev/null)"
  [[ -n "$transcript" && -r "$transcript" ]] || exit_quietly
  msg="$(tail -n 400 "$transcript" 2>/dev/null | jq -rs '
    map(select(.type == "assistant")) | last
    | (.message.content // []) | map(select(.type == "text") | .text) | join("\n")
  ' 2>/dev/null)"
fi
[[ -z "$msg" || "$msg" == "null" ]] && exit_quietly

PROJECT_DIR="${CLAUDE_PROJECT_DIR:-$(pwd)}"
origin_url="$(git -C "$PROJECT_DIR" config --get remote.origin.url 2>/dev/null)" || exit_quietly
[[ -z "$origin_url" ]] && exit_quietly

# git@github.com:jsontyper/ilink.git / https://github.com/jsontyper/ilink.git → jsontyper/ilink
DEFAULT_REPO="$(printf '%s' "$origin_url" | sed -E 's#^(git@|https://|ssh://git@)?github\.com[:/]##; s#\.git$##')"
[[ "$DEFAULT_REPO" == */* ]] || exit_quietly
DEFAULT_OWNER="${DEFAULT_REPO%%/*}"

# 1 ターンで gh を呼ぶ上限。PR を大量に並べた一覧でも Stop が数秒で終わるようにする
# （種別はキャッシュするので、繰り返し出てくる番号はこの上限を消費しない）。
MAX_GH_CALLS=16

CACHE_DIR="${TMPDIR:-/tmp}/claude-pr-mention-kind"
mkdir -p "$CACHE_DIR" 2>/dev/null || CACHE_DIR=""

gh_calls=0
seen=""
missing_url=()
state_mismatch=()
leftovers=()

# 本文の行に含まれる「マージ状態の言明」を判定する。
# 「マージ済みではない」を「マージ済み」と取り違えないよう、否定側を先に見る。
claim_of_line() {
  local line="$1"
  if printf '%s' "$line" | grep -qE '未マージ|マージされていない|マージされてません|マージ待ち|まだマージ|マージ済みではない|未反映|OPEN のまま|open のまま'; then
    printf 'unmerged'
  elif printf '%s' "$line" | grep -qE 'マージ済み|マージされました|マージされている|マージ完了|merged'; then
    printf 'merged'
  fi
}

# gh が返す ISO8601(UTC) を JST にする。GNU date / BSD date の両方に対応する
to_jst() {
  local iso="$1" epoch=""
  [[ -z "$iso" ]] && return 0
  if epoch="$(date -u -d "$iso" '+%s' 2>/dev/null)" && [[ -n "$epoch" ]]; then
    TZ=Asia/Tokyo date -d "@${epoch}" '+%Y-%m-%d %H:%M JST' 2>/dev/null && return 0
  fi
  if epoch="$(date -ju -f '%Y-%m-%dT%H:%M:%SZ' "$iso" '+%s' 2>/dev/null)" && [[ -n "$epoch" ]]; then
    TZ=Asia/Tokyo date -r "$epoch" '+%Y-%m-%d %H:%M JST' 2>/dev/null && return 0
  fi
  printf '%s' "$iso"
}

# 本文にある PR の URL を `<owner>/<repo>#<番号>` の形で 1 行ずつ出す
pr_refs_in() {
  printf '%s' "$1" | grep -oE 'github\.com/[A-Za-z0-9._-]+/[A-Za-z0-9._-]+/pull/[0-9]+' |
    sed -E 's#^github\.com/([^/]+/[^/]+)/pull/([0-9]+)$#\1\#\2#'
}

URL_REFS=" $(pr_refs_in "$msg" | tr '\n' ' ')"

# リポジトリを書かない `#123` がどのリポジトリの番号か。
# 同じ番号は別リポジトリにもあるので、本文の URL が他リポジトリだけを指していればそちらと見なす
repo_of_bare_number() {
  local num="$1" found=""
  case "$URL_REFS" in *" ${DEFAULT_REPO}#${num} "*) printf '%s' "$DEFAULT_REPO"; return 0 ;; esac
  found="$(printf '%s' "$URL_REFS" | tr ' ' '\n' | grep -E "#${num}$" | head -n 1)"
  printf '%s' "${found%#*}"
  [[ -z "$found" ]] && printf '%s' "$DEFAULT_REPO"
  return 0
}

# 長命ブランチは PR の head になっていても片付けの対象にしない
is_long_lived_branch() {
  case "$1" in main | master | release/*) return 0 ;; *) return 1 ;; esac
}

# ローカルにブランチが残っているか。残っていれば worktree のパスも返す
local_leftover() {
  local branch="$1" wt=""
  git -C "$PROJECT_DIR" show-ref --verify --quiet "refs/heads/${branch}" 2>/dev/null || return 1
  wt="$(git -C "$PROJECT_DIR" worktree list --porcelain 2>/dev/null |
    awk -v b="refs/heads/${branch}" '
      /^worktree /{ p = substr($0, 10) }
      $0 == "branch " b { print p; exit }')"
  printf '%s' "$wt"
  return 0
}

while IFS= read -r line; do
  [[ -z "$line" ]] && continue
  claim="$(claim_of_line "$line")"

  # リンク / URL の PR は URL から `<owner>/<repo>#<番号>` で拾う。リンクの表示文字列（`[#2188]`）を
  # 番号だけで拾うと実行中のリポジトリと取り違えるため、URL を拾った後は行から取り除く
  text="$(printf '%s' "$line" | sed -E 's#\[[^]]*\]\(https?://github\.com/[^)]*\)##g; s#https?://github\.com/[^[:space:])]*##g')"

  # URL の PR と、`#1234` とその直前に続けて書かれた語（`ilink-frontend#5610` / `jsontyper/ilink#2712` / `PR #2557`）
  while IFS= read -r token; do
    [[ -z "$token" ]] && continue

    num="${token##*#}"
    prefix="${token%#*}"
    prefix="${prefix% }"

    case "$prefix" in
      */*) repo="$prefix" ;;                    # owner/repo#123
      *-*) repo="${DEFAULT_OWNER}/${prefix}" ;; # 兄弟リポジトリはハイフンを含む（ilink-frontend 等）
      *) repo="$(repo_of_bare_number "$num")" ;; # `#123` / `PR #123`
    esac
    ref_label="#${num}"
    [[ "$repo" != "$DEFAULT_REPO" ]] && ref_label="${repo}#${num}"

    key="${repo}#${num}"
    # 同じ番号は 1 度だけ見る。ただし状態の言明がある行は必ず検査したいので、
    # 「言明なしで見た番号」と「言明ありで見た番号」を別扱いにする
    seen_key="${key}@${claim:-none}"
    case " ${seen} " in *" ${seen_key} "*) continue ;; esac
    seen="${seen} ${seen_key}"

    # --- 種別（PR / issue）。不変なのでキャッシュする ---
    cache_key="$(printf '%s' "$key" | tr '/#' '__')"
    kind=""
    if [[ -n "$CACHE_DIR" && -r "${CACHE_DIR}/${cache_key}" ]]; then
      kind="$(cat "${CACHE_DIR}/${cache_key}" 2>/dev/null)"
    fi
    if [[ -z "$kind" ]]; then
      gh_calls=$((gh_calls + 1))
      [[ "$gh_calls" -gt "$MAX_GH_CALLS" ]] && break 2
      # PR も issue も /issues/<番号> で引ける。pull_request の有無で種別が分かる
      kind="$(gh api "repos/${repo}/issues/${num}" --jq 'if .pull_request then "pr" else "issue" end' 2>/dev/null)" || kind=""
      [[ -z "$kind" ]] && kind="unknown"
      if [[ -n "$CACHE_DIR" && "$kind" != "unknown" ]]; then
        printf '%s' "$kind" >"${CACHE_DIR}/${cache_key}" 2>/dev/null || true
      fi
    fi
    [[ "$kind" == "pr" ]] || continue

    # --- 検査 1: URL があるか ---
    case "$URL_REFS" in
      *" ${repo}#${num} "*) ;;
      *)
        link="[#${num}](https://github.com/${repo}/pull/${num})"
        case " ${missing_url[*]-} " in
          *" ${link} "*) ;;
          *) missing_url+=("$link") ;;
        esac
        ;;
    esac

    # --- 検査 2・3: 実際の状態。キャッシュしない ---
    gh_calls=$((gh_calls + 1))
    [[ "$gh_calls" -gt "$MAX_GH_CALLS" ]] && break 2
    pr_json="$(gh pr view "$num" --repo "$repo" --json state,isDraft,mergedAt,headRefName 2>/dev/null)" || pr_json=""
    [[ -z "$pr_json" ]] && continue

    state="$(printf '%s' "$pr_json" | jq -r '.state')"
    merged_at="$(to_jst "$(printf '%s' "$pr_json" | jq -r '.mergedAt // empty')")"
    head_ref="$(printf '%s' "$pr_json" | jq -r '.headRefName')"
    state_label="$state"
    [[ "$state" == "OPEN" && "$(printf '%s' "$pr_json" | jq -r '.isDraft')" == "true" ]] && state_label="OPEN(Draft)"

    if [[ "$claim" == "unmerged" && "$state" == "MERGED" ]]; then
      state_mismatch+=("${ref_label} は ${merged_at} にマージ済み（本文は未マージとして書いている）")
    elif [[ "$claim" == "merged" && "$state" != "MERGED" ]]; then
      state_mismatch+=("${ref_label} の状態は ${state_label}（本文はマージ済みとして書いている）")
    fi

    # 他リポジトリのブランチはこのリポジトリのローカルには無いので、実行中のリポジトリの PR だけ見る
    if [[ "$state" != "OPEN" && "$repo" == "$DEFAULT_REPO" ]] && ! is_long_lived_branch "$head_ref"; then
      if wt="$(local_leftover "$head_ref")"; then
        leftovers+=("#${num} ${state} のブランチ ${head_ref} がローカルに残っています${wt:+（worktree: ${wt}）}")
      fi
    fi
  done < <(
    pr_refs_in "$line"
    printf '%s' "$text" | grep -oE '[A-Za-z0-9._/-]*[ ]?#[0-9]{2,6}' || true
  )
done <<<"$msg"

[[ "${#missing_url[@]}" -eq 0 && "${#state_mismatch[@]}" -eq 0 && "${#leftovers[@]}" -eq 0 ]] && exit_quietly

{
  printf '[pr-mention] PR への言及を GitHub の実物と突き合わせたところ、直すところがあります。\n'

  if [[ "${#state_mismatch[@]}" -gt 0 ]]; then
    printf '\n■ 状態が実際と違います（記憶ではなく gh の値で書き直してください）\n'
    for m in "${state_mismatch[@]}"; do printf '  %s\n' "$m"; done
  fi

  if [[ "${#missing_url[@]}" -gt 0 ]]; then
    printf '\n■ 番号だけの PR 参照があります。この形に置き換えてください\n'
    for m in "${missing_url[@]}"; do printf '  %s\n' "$m"; done
  fi

  if [[ "${#leftovers[@]}" -gt 0 ]]; then
    printf '\n■ 片付いていません（マージ / クローズ済みの PR のブランチが残っています）\n'
    for m in "${leftovers[@]}"; do printf '  %s\n' "$m"; done
    printf '  片付け: bash .claude/skills/cleanup-branches/sh/cleanup-branches.sh\n'
  fi

  printf '\n報告行はこれで作れます（状態・マージ日時・ローカルの残骸まで出ます）:\n'
  printf '  bash .claude/skills/pr/sh/pr-report.sh <番号...>\n'
  printf '  bash .claude/skills/pr/sh/pr-report.sh --repo jsontyper/ilink-frontend <番号...>\n'
  printf '生の URL を裸で置かないこと（直後の 和文・記号まで URL と解釈されて 404 になる）。\n'
} >&2

exit 2
