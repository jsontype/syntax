#!/usr/bin/env bash
# PreToolUse(Bash) hook: `gh pr create` に --base が無ければ拒否する。
#
# 目的: base 未指定の PR は main に作られる。機能変更が main に入ると
#       release/YYYYMMDD の QA を飛ばして本番へ向かうため、base の明示を強制する。
#
# 判定は「--base / -B があるか」だけ。どの base が正しいかは
# .claude/skills/pr/sh/pr-base.sh が差分から判定する（このフックは cwd に依存しない）。
#
# 出力: 拒否のときだけ JSON を返す。それ以外は無音で exit 0。

set -uo pipefail

input="$(cat)"
command -v jq >/dev/null 2>&1 || exit 0

cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // ""' 2>/dev/null)" || exit 0
[[ -z "$cmd" ]] && exit 0

case "$cmd" in
  *"gh pr create"*) ;;
  *) exit 0 ;;
esac

if printf '%s' "$cmd" | grep -qE '(^|[[:space:]])(--base|-B)([[:space:]=]|$)'; then
  exit 0
fi

read -r -d '' reason <<'REASON' || true
gh pr create に --base がありません。base 未指定の PR は main に作られます。

  本番に出ない変更のみ（*.md / docs/ / .claude/ / .github/ / テスト / stories）→ --base main
  本番に出る変更（src・prisma・infra・依存やビルド設定）→ --base release/YYYYMMDD（QA 必須）

判定と推奨 base:
  bash .claude/skills/pr/sh/pr-base.sh --base <予定の base>
どの release かが決まらない場合は、ユーザーに 1 行で確認してから作成してください。
REASON

jq -n --arg r "$reason" '{
  hookSpecificOutput: {
    hookEventName: "PreToolUse",
    permissionDecision: "deny",
    permissionDecisionReason: $r
  }
}'
exit 0
