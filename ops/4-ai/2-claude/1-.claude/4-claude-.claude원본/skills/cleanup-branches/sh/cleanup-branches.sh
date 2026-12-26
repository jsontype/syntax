#!/usr/bin/env bash
# /cleanup-branches 用: マージ / クローズ済みの PR に対応する worktree とローカルブランチを片付ける。
#   1. git fetch --prune
#   2. worktree とローカルブランチを列挙し、各ブランチの PR 状態を gh で取得
#   3. PR が MERGED / CLOSED のブランチだけを削除対象にする
#   4. 対象の worktree を git worktree remove → ローカルブランチを git branch -d
#      （main に無くても release/* 等 origin のどこかに入っていれば、upstream をそこへ向けて -d する）
#   5. どの origin ref にも無いコミットを持つブランチは --discard-local 指定時だけ -D で消す
#   6. --remote 指定時のみリモートブランチも削除する
#   7. 「削除した worktree / 削除したブランチ / スキップした対象と理由」を出力する
#
# 「マージ後の後片付けを毎回やる」ことはプロンプトの記憶では守れないと実証済みのため、
# 削除条件と保護条件を決定的にスクリプトへ固定する。
#
# 絶対に触らないもの（削除の安全側条件）:
#   main / master / release/*（リリース系は PR の有無に関わらず保護する）
#   現在 checkout 中のブランチ / 主作業ツリーで checkout 中のブランチ
#   PR が OPEN のブランチ
#   PR が 1 件も存在しないブランチ（作業予定のブランチを消す事故を防ぐ）
#   未コミット変更を含む worktree（スキップして理由を報告）
#   別の OPEN な PR が base にしているブランチ（--closed を付けても消さない）
#
# 使い方:
#   bash .claude/skills/cleanup-branches/sh/cleanup-branches.sh [--dry-run] [--closed] [--remote]
#
# オプション:
#   --dry-run   削除せず、対象一覧とスキップ理由だけを出力する
#   --discard-local
#               どの origin ref からも辿れないコミットを持つブランチも削除する（git branch -D）。
#               消すとそのコミットは GitHub 側にも残らないため、既定では削除せず報告する。
#               削除前に元の SHA を出すので、必要なら git branch <名前> <SHA> で戻せる。
#               --closed も同じ意味で受け付ける
#   --remote    ローカル削除に成功したブランチのリモート追跡ブランチも削除する（既定は削除しない）
#   -h, --help  このヘルプを表示する
#
# 終了コード:
#   0   正常終了（削除対象 0 件を含む。個別のスキップは失敗として扱わない）
#   1   中断（引数不備・gh / jq 未インストール・git リポジトリ外・git fetch の失敗）、
#       および PR の状態を取得できないブランチがあった場合（そのブランチは触らずに続行する）
#
# 禁止（このスクリプトでは行わない）:
#   git worktree remove --force
#   PR の無いブランチの削除 / OPEN な PR のブランチの削除
#   git branch -D を無条件に使うこと（--discard-local を付けたときに限る）

set -uo pipefail

DRY_RUN=false
DELETE_REMOTE=false
DISCARD_LOCAL=false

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
    --discard-local | --closed) DISCARD_LOCAL=true; shift ;;
    -h | --help) usage 0 ;;
    -D | --force | -f)
      err "一括の強制削除は行いません。'$1' は使用できません（失うコミットを承知で消すなら --discard-local）。"
      exit 1
      ;;
    *) err "不明な引数: $1"; usage 1 ;;
  esac
done

for cmd in gh jq; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    err "${cmd} コマンドが見つかりません。PR の状態を判定できないため中断します。"
    exit 1
  fi
done

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  err "git リポジトリ外で実行されました。"
  exit 1
fi
cd "$(git rev-parse --show-toplevel)"

# 主作業ツリー（git worktree list の先頭）は削除対象から必ず外す。
MAIN_WORKTREE="$(git worktree list --porcelain | awk '/^worktree /{ print substr($0, 10); exit }')"
CURRENT_BRANCH="$(git symbolic-ref --short -q HEAD || echo '')"

WT_MAP="$(mktemp -t cleanup-branches-wt.XXXXXX)"
WT_PATHS="$(mktemp -t cleanup-branches-paths.XXXXXX)"
DETACHED_MAP="$(mktemp -t cleanup-branches-detached.XXXXXX)"
trap 'rm -f "$WT_MAP" "$WT_PATHS" "$DETACHED_MAP"' EXIT

# 1. リモートの最新状態を取得（削除済みリモートブランチの追跡も外す）
log "git fetch --prune"
if ! git fetch --prune; then
  err "git fetch --prune に失敗しました。"
  exit 1
fi

# 2. worktree を列挙し「ブランチ → worktree パス」の対応表を作る
wt_path=""
while IFS= read -r line; do
  case "$line" in
    "worktree "*)
      wt_path="${line#worktree }"
      printf '%s\n' "$wt_path" >>"$WT_PATHS"
      ;;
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

# ブランチの取り込み先を origin の ref から 1 つ返す。
# git branch -d の判定は「HEAD、または upstream に取り込まれているか」なので、
# main にまだ無くても release/* 等に入っていれば、upstream をそこへ向ければ -d で消せる
# （このリポジトリの通常の流れは feature → release/YYYYMMDD → main で、
#  release 止まりの期間は main に入っていない）。
# 見つからなければ 1 を返す ＝ 消すとコミットがどこにも残らない。
containing_remote_ref() {
  local branch="refs/heads/$1" ref

  # 取り込み先として自然な順に見る（main → 新しい release → その他の origin ref）
  if git merge-base --is-ancestor "$branch" refs/remotes/origin/main 2>/dev/null; then
    printf 'origin/main'
    return 0
  fi
  while IFS= read -r ref; do
    [[ -z "$ref" ]] && continue
    if git merge-base --is-ancestor "$branch" "$ref" 2>/dev/null; then
      printf '%s' "${ref#refs/remotes/}"
      return 0
    fi
  done < <(git for-each-ref --sort=-refname --format='%(refname)' 'refs/remotes/origin/release/*')

  # 別の作業ブランチに積まれている場合（スタック PR の土台など）
  ref="$(git for-each-ref --contains "$branch" --count=1 --format='%(refname)' refs/remotes/origin 2>/dev/null)"
  [[ -n "$ref" ]] || return 1
  printf '%s' "${ref#refs/remotes/}"
}

# PR の head は GitHub 側に refs/pull/<番号>/head として残り続ける（ブランチを消した後も）。
# ローカルの tip がそれと同じなら、消しても内容は失われない（git fetch origin refs/pull/N/head で戻せる）。
# -d に検証させるため、その ref を remote-tracking に取り込んでから upstream に指定する。
# 取り込んだ ref は片付けの最後に消す。
pull_head_ref() {
  local branch="$1" tip n remote
  shift
  tip="$(git rev-parse "refs/heads/${branch}" 2>/dev/null)" || return 1
  for n in "$@"; do
    remote="$(git ls-remote origin "refs/pull/${n}/head" 2>/dev/null | cut -f1)"
    [[ "$remote" == "$tip" ]] || continue
    git fetch -q origin "refs/pull/${n}/head:refs/remotes/origin/pull/${n}" 2>/dev/null || continue
    printf 'origin/pull/%s' "$n"
    return 0
  done
  return 1
}

# 中に別の worktree を抱えている worktree は消さない。
# worktree の中に別の worktree を作る運用（作業用クローンの配下に worktree を並べる形）だと、
# 親を消した時点で内側が全部壊れる。git worktree remove はこの入れ子を検知しない。
nested_worktrees_of() {
  awk -v parent="$1/" 'index($0, parent) == 1 { print }' "$WT_PATHS"
}

GH_FAILED=false

# PR の状態を取得する。1 度だけ再試行し、それでも取れなければ 1 を返す
# （1 本の一時的な API エラーで片付け全体を止めない。ただし終了コードには反映する）。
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
TARGET_FORCE=()
TARGET_UPSTREAM=()
TARGET_LABELS=()
TEMP_PULL_REFS=()
FORCE_DELETED=false
REMOTE_LEFT=()

# 3. ローカルブランチを 1 本ずつ判定する
while IFS= read -r branch; do
  [[ -z "$branch" ]] && continue

  # main / master / release/* は PR の状態に関わらず保護する（長命ブランチ）
  case "$branch" in
    main | master) continue ;;
    release/*)
      SKIPPED+=("${branch}: リリースブランチのため保護")
      continue
      ;;
  esac

  if [[ "$branch" == "$CURRENT_BRANCH" ]]; then
    SKIPPED+=("${branch}: 現在 checkout 中のブランチ")
    continue
  fi

  wt="$(worktree_of "$branch")"
  if [[ -n "$wt" && "$wt" == "$MAIN_WORKTREE" ]]; then
    SKIPPED+=("${branch}: 主作業ツリー（${wt}）で checkout 中")
    continue
  fi

  if ! pr_json="$(pr_state_json "$branch")"; then
    err "gh pr list に失敗しました（branch: ${branch}）。このブランチは触らずに続行します。"
    SKIPPED+=("${branch}: PR の状態を取得できなかった（gh pr list 失敗）")
    GH_FAILED=true
    continue
  fi

  pr_count="$(printf '%s' "$pr_json" | jq 'length')"
  if [[ "$pr_count" == "0" ]]; then
    SKIPPED+=("${branch}: PR が存在しない（作業予定の可能性があるため削除しない）")
    continue
  fi

  open_pr="$(printf '%s' "$pr_json" | jq -r '[.[] | select(.state == "OPEN") | .number] | first // empty')"
  if [[ -n "$open_pr" ]]; then
    SKIPPED+=("${branch}: PR #${open_pr} が OPEN")
    continue
  fi

  pr_label="$(printf '%s' "$pr_json" | jq -r '[.[] | "#\(.number) \(.state)"] | join(", ")')"

  # git branch -d は「HEAD か upstream に取り込まれているか」で判定するため、
  # main にまだ入っていないブランチ（release 止まり・スタック PR の枝）は素の -d では消せない。
  # origin のどこかに取り込まれていれば upstream をそこへ向けて -d する。
  # どこにも無い ＝ 消すとコミットが GitHub 側にも残らないので、既定では消さない。
  needs_force=false
  merged_into=""
  local_only=""
  if ! git merge-base --is-ancestor "refs/heads/${branch}" origin/main 2>/dev/null; then
    merged_into="$(containing_remote_ref "$branch")" || merged_into=""

    if [[ -z "$merged_into" ]]; then
      # 取り込み先が無くても、tip が PR の head と同じなら GitHub 側に残っている
      pr_numbers="$(printf '%s' "$pr_json" | jq -r '.[].number')"
      # shellcheck disable=SC2086
      if merged_into="$(pull_head_ref "$branch" $pr_numbers)"; then
        TEMP_PULL_REFS+=("refs/remotes/${merged_into}")
      else
        merged_into=""
      fi
    fi

    if [[ -z "$merged_into" ]]; then
      needs_force=true

      # 消して失うもの ＝ どの origin ref からも辿れないコミット。
      # ref を先に置くこと（`--not --remotes=origin <ref>` と書くと ref 自身も除外側に入り、
      # 常に 0 件になる）。
      local_only="$(git rev-list --count "refs/heads/${branch}" --not --remotes=origin 2>/dev/null || printf '?')"

      if [[ "$DISCARD_LOCAL" != true ]]; then
        tip="$(git rev-parse --short "refs/heads/${branch}" 2>/dev/null || printf '?')"
        SKIPPED+=("${branch}: PR ${pr_label}（PR の head とも違い、origin のどこにも無いコミット ${local_only} 件・tip ${tip}）。捨ててよければ --discard-local を付けて再実行")
        continue
      fi

      # 他の OPEN な PR が base にしているなら、まだ使うブランチなので残す
      base_users="$(gh pr list --base "$branch" --state open --json number --jq '[.[] | "#\(.number)"] | join(", ")' 2>/dev/null)"
      if [[ -n "$base_users" && "$base_users" != "null" ]]; then
        SKIPPED+=("${branch}: OPEN な PR (${base_users}) が base にしているため残します")
        continue
      fi
    fi
  fi

  if [[ -n "$wt" ]]; then
    if [[ ! -d "$wt" ]]; then
      SKIPPED+=("${branch}: worktree のパスが存在しない（${wt}）。git worktree prune を実行してください")
      continue
    fi
    nested="$(nested_worktrees_of "$wt")"
    if [[ -n "$nested" ]]; then
      nested_count="$(printf '%s\n' "$nested" | grep -c .)"
      SKIPPED+=("${branch}: この worktree の中に別の worktree が ${nested_count} 本あるため残します（${wt}）")
      continue
    fi
    if [[ -n "$(git -C "$wt" status --porcelain 2>/dev/null)" ]]; then
      SKIPPED+=("${branch}: worktree に未コミット変更あり（${wt}）")
      continue
    fi
  fi

  TARGET_BRANCHES+=("$branch")
  TARGET_FORCE+=("$needs_force")
  TARGET_UPSTREAM+=("$merged_into")
  if [[ "$needs_force" == true ]]; then
    note=" ← origin に無いコミット ${local_only} 件を捨てて -D"
  elif [[ "$merged_into" == "origin/${branch}" ]]; then
    note=" ← origin に同名ブランチが残っている"
  elif [[ "$merged_into" == origin/pull/* ]]; then
    note=" ← GitHub の ${merged_into#origin/} に残っている"
  elif [[ -n "$merged_into" ]]; then
    note=" ← ${merged_into} に取り込み済み"
  else
    note=""
  fi
  TARGET_LABELS+=("${branch} [${pr_label}]${wt:+ worktree: ${wt}}${note}")
done < <(git for-each-ref --format='%(refname:short)' refs/heads/)

# 4. 対象が無ければここで終了（正常終了）
if [[ "${#TARGET_BRANCHES[@]}" -eq 0 ]]; then
  log "削除対象はありません（PR が MERGED / CLOSED のブランチが見つかりませんでした）。"
else
  log "削除対象 ${#TARGET_BRANCHES[@]} 件:"
  for label in "${TARGET_LABELS[@]}"; do
    printf '  - %s\n' "$label"
  done
fi

if [[ "$DRY_RUN" == true ]]; then
  log "--dry-run のため削除は行いません。"
else
  for i in "${!TARGET_BRANCHES[@]}"; do
    branch="${TARGET_BRANCHES[$i]}"
    force="${TARGET_FORCE[$i]}"
    upstream="${TARGET_UPSTREAM[$i]}"
    wt="$(worktree_of "$branch")"

    # 4-1. worktree を先に外す（ブランチを掴んだままだと branch -d が失敗する）
    if [[ -n "$wt" ]]; then
      log "git worktree remove ${wt}"
      if git worktree remove "$wt"; then
        REMOVED_WORKTREES+=("$wt")
      else
        SKIPPED+=("${branch}: worktree の削除に失敗（${wt}）。ブランチも残します")
        continue
      fi
    fi

    # 4-2. ローカルブランチを削除する。
    #      取り込み先が origin にあるなら upstream をそこへ向けて -d（git 自身に検証させる）。
    #      -D は --discard-local を付けたときだけ。
    #      削除前の SHA を控えておき、取り違えたときに git branch <名前> <SHA> で戻せるようにする。
    sha="$(git rev-parse --short "refs/heads/${branch}" 2>/dev/null || printf '')"
    if [[ "$force" == true ]]; then
      del_flag="-D"
    else
      del_flag="-d"
      if [[ -n "$upstream" ]]; then
        # -d は upstream に取り込まれていれば通る。削除するブランチの設定なので副作用は残らない
        git branch --set-upstream-to="$upstream" "$branch" >/dev/null 2>&1 || true
      fi
    fi

    log "git branch ${del_flag} ${branch}${upstream:+ (upstream: ${upstream})}"
    if git branch "$del_flag" "$branch"; then
      if [[ -n "$upstream" && "$upstream" != "origin/${branch}" ]]; then
        DELETED_BRANCHES+=("${branch}${sha:+ (削除前: ${sha})} / ${upstream} に取り込み済み")
      else
        DELETED_BRANCHES+=("${branch}${sha:+ (削除前: ${sha})}")
      fi
      [[ "$force" == true ]] && FORCE_DELETED=true
    else
      SKIPPED+=("${branch}: -d が拒否しました。git fetch 後に再実行するか、捨ててよければ --discard-local を付けてください")
      continue
    fi

    # 4-3. リモートブランチ。--remote 指定時のみ削除し、残る場合は残っていることを報告する
    if git ls-remote --exit-code --heads origin "$branch" >/dev/null 2>&1; then
      if [[ "$DELETE_REMOTE" == true ]]; then
        log "git push origin --delete ${branch}"
        if git push origin --delete "$branch"; then
          DELETED_REMOTES+=("$branch")
        else
          SKIPPED+=("${branch}: リモートブランチの削除に失敗")
        fi
      else
        REMOTE_LEFT+=("$branch")
      fi
    fi
  done
fi

# 5. -d の検証のために取り込んだ refs/pull/* を消す（残すと remote-tracking が増え続ける）
for ref in ${TEMP_PULL_REFS[@]+"${TEMP_PULL_REFS[@]}"}; do
  git update-ref -d "$ref" 2>/dev/null || true
done

# 6. 参考情報: detached HEAD の worktree はブランチ判定ができないため対象外として報告する
if [[ -s "$DETACHED_MAP" ]]; then
  while IFS= read -r dwt; do
    [[ -z "$dwt" ]] && continue
    SKIPPED+=("(detached) ${dwt}: detached HEAD の worktree（ブランチ不明のため対象外）")
  done <"$DETACHED_MAP"
fi

# 7. サマリ
printf '\n'
log "===== サマリ ====="

if [[ "${#REMOVED_WORKTREES[@]}" -gt 0 ]]; then
  log "削除した worktree (${#REMOVED_WORKTREES[@]}):"
  for w in "${REMOVED_WORKTREES[@]}"; do printf '  - %s\n' "$w"; done
else
  log "削除した worktree: なし"
fi

if [[ "${#DELETED_BRANCHES[@]}" -gt 0 ]]; then
  log "削除したブランチ (${#DELETED_BRANCHES[@]}):"
  for b in "${DELETED_BRANCHES[@]}"; do printf '  - %s\n' "$b"; done
else
  log "削除したブランチ: なし"
fi

if [[ "$DELETE_REMOTE" == true ]]; then
  if [[ "${#DELETED_REMOTES[@]}" -gt 0 ]]; then
    log "削除したリモートブランチ (${#DELETED_REMOTES[@]}):"
    for b in "${DELETED_REMOTES[@]}"; do printf '  - %s\n' "$b"; done
  else
    log "削除したリモートブランチ: なし"
  fi
fi

if [[ "${#REMOTE_LEFT[@]}" -gt 0 ]]; then
  log "リモートブランチが残っています（--remote を付けると消します）:"
  for b in "${REMOTE_LEFT[@]}"; do printf '  - origin/%s\n' "$b"; done
fi

if [[ "$FORCE_DELETED" == true ]]; then
  log "origin に無いコミットを含むブランチを -D で削除しました。戻すなら git branch <名前> <削除前の SHA>"
fi

if [[ "${#SKIPPED[@]}" -gt 0 ]]; then
  log "スキップ (${#SKIPPED[@]}):"
  for s in "${SKIPPED[@]}"; do warn "$s"; done
else
  log "スキップ: なし"
fi

log "完了しました"

if [[ "$GH_FAILED" == true ]]; then
  err "PR の状態を取得できないブランチがありました。gh auth status / ネットワークを確認して再実行してください。"
  exit 1
fi
