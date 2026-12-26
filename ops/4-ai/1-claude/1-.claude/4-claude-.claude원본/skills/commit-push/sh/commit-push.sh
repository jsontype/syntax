#!/usr/bin/env bash
# /cm 用: 指定ファイルだけを安全にコミットしてプッシュする。
#   1. 変更サービスに応じたフォーマット（company-web は pnpm run format）
#   2. 指定ファイルのみを git add（-A / . は使わない＝巻き込み事故防止）
#   3. git commit -m <message>（--no-verify は使わない）
#   4. git push origin <現在のブランチ>
#   5. 現在ブランチの PR があれば表示
#
# 「どのファイルを・どんなメッセージで」コミットするかは判断（引数で受け取る）。
# それ以外の手順とガードレール（add -A 禁止・main 直コミット中断・フォーマット順序）は
# 決定的にスクリプトへ固定し、プロンプトの推論由来のブレを排除する。
#
# 使い方:
#   bash .claude/skills/commit-push/sh/commit-push.sh -m "<コミットメッセージ>" <file> [<file> ...]
#
# オプション:
#   -m <message>   コミットメッセージ（必須）
#   --allow-main   main / master への直コミットを許可（既定は中断）
#   -h, --help     このヘルプを表示する
#
# 終了コード: 0 正常 / 非0 は中断（引数不備・保護ブランチ・add 対象なし・各 git 失敗）。
#
# 禁止（このスクリプトでは行わない）:
#   git add -A / git add .（巻き込み防止のため個別ファイル指定のみ）
#   --no-verify / git push --force / git reset --hard
#
# モノレポ前提: リポジトリルートに npm scripts は無い。フォーマットは
# services/company-web 配下の変更がある場合のみ、そのディレクトリで実行する。
# external-api（Python）の整形チェックは lefthook / CI が担当する。

set -uo pipefail

MESSAGE=""
ALLOW_MAIN=false
FILES=()

usage() {
  awk 'NR==1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "$0"
  exit "${1:-0}"
}

log() { printf '\033[1;34m[cm]\033[0m %s\n' "$*"; }
err() { printf '\033[1;31m[cm:error]\033[0m %s\n' "$*" >&2; }

while [[ $# -gt 0 ]]; do
  case "$1" in
    -m)
      # $# が足りないと shift 2 は「何もシフトせず失敗」し無限ループになるため先に検査する
      if [[ $# -lt 2 ]]; then
        err "-m にはコミットメッセージが必要です。"
        usage 1
      fi
      MESSAGE="$2"
      shift 2
      ;;
    --allow-main) ALLOW_MAIN=true; shift ;;
    -h | --help) usage 0 ;;
    -A | --all | .)
      err "巻き込み防止のため '$1' は使用できません。個別ファイルを指定してください。"
      exit 1
      ;;
    -*) err "不明なオプション: $1"; usage 1 ;;
    *) FILES+=("$1"); shift ;;
  esac
done

if [[ -z "$MESSAGE" ]]; then
  err "コミットメッセージ（-m）は必須です。"
  usage 1
fi
if [[ "${#FILES[@]}" -eq 0 ]]; then
  err "コミット対象のファイルを 1 つ以上指定してください（-A / . は不可）。"
  usage 1
fi

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  err "git リポジトリ外で実行されました。"
  exit 1
fi
cd "$(git rev-parse --show-toplevel)"

CURRENT_BRANCH="$(git symbolic-ref --short -q HEAD || echo '')"
if [[ -z "$CURRENT_BRANCH" ]]; then
  err "detached HEAD 状態です。push 先が定まらないため、ブランチを checkout してから実行してください。"
  exit 1
fi
if [[ "$CURRENT_BRANCH" == "main" || "$CURRENT_BRANCH" == "master" ]]; then
  if [[ "$ALLOW_MAIN" == false ]]; then
    err "${CURRENT_BRANCH} への直接コミットは既定で中断します。"
    err "フィーチャーブランチを作成するか、意図的な場合は --allow-main を付けてください。"
    exit 1
  fi
  log "警告: ${CURRENT_BRANCH} へ直接コミットします（--allow-main 指定）。"
fi

# 0. 既存のステージ済み変更を検査（git commit はステージ全体を対象にするため、
#    このスクリプト外で staged にされた変更が指定ファイルと一緒にコミットされてしまう）
if ! git diff --cached --quiet; then
  err "既にステージ済みの変更があります。指定ファイル以外の巻き込みを防ぐため中断します。"
  err "git status で内容を確認し、先にコミットするか git restore --staged <file> で外してください。"
  exit 1
fi

# 1. フォーマット（add より前に実行し、整形後の内容をステージする）
#    リポジトリルートには npm scripts が無いため、company-web 配下の変更がある場合のみ実行する。
NEEDS_WEB_FORMAT=false
for f in "${FILES[@]}"; do
  case "$f" in
    services/company-web/*) NEEDS_WEB_FORMAT=true ;;
  esac
done

if [[ "$NEEDS_WEB_FORMAT" == true ]]; then
  log "pnpm run format (services/company-web)"
  if ! (cd services/company-web && pnpm run format); then
    err "format に失敗しました。"
    exit 1
  fi
else
  log "company-web 配下の変更が無いため format をスキップします。"
fi

# 2. 指定ファイルのみをステージ（-- 以降はパスとして扱う＝特殊文字も安全）
log "git add -- ${FILES[*]}"
git add -- "${FILES[@]}"

# 3. ステージ済みの変更があるか確認
if git diff --cached --quiet; then
  err "ステージされた変更がありません。指定ファイルに差分があるか確認してください。"
  exit 1
fi

# 4. コミット（--no-verify は使わない＝hook を通す）
log "git commit"
git commit -m "$MESSAGE"

# 5. 確認
git --no-pager log -1 --oneline

# 6. プッシュ（detached HEAD は事前に弾いているため CURRENT_BRANCH は非空）
log "git push origin ${CURRENT_BRANCH}"
git push origin "$CURRENT_BRANCH"

# 7. 関連 PR があれば表示（無ければ黙って続行）
if gh pr view "$CURRENT_BRANCH" --json url,title,state,number >/dev/null 2>&1; then
  log "関連 PR:"
  gh pr view "$CURRENT_BRANCH" --json url,title,state,number
else
  log "このブランチに対応する PR はまだありません（必要なら /pr で作成）。"
fi

log "完了しました"
