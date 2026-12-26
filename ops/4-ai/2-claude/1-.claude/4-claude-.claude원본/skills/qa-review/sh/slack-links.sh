#!/usr/bin/env bash
# /qa-review 用: このセッションの会話に出てきた Slack リンクを、出どころと前後の文つきで列挙する。
#
# 「関連slack」列には、記憶ではなくここに出た URL をそのまま写す。
# 会話が長くなって要約されたあとでも拾え、投稿 ID の写し間違いも起きない。
#
# 使い方:
#   bash .claude/skills/qa-review/sh/slack-links.sh               # いまのセッション
#   bash .claude/skills/qa-review/sh/slack-links.sh <sessionId>   # セッションを指定
#
# 出力（投稿ごと。会話に出てきた順）:
#   <URL>
#     初出: 2026-11-12  出どころ: user×1 tool×2
#     前後: <最初に出てきた箇所の前後の文。リンクの位置は ⟨URL⟩>
#
#   初出      会話に最初に出てきた日（日本時間）。何週間も続くセッションで、どの作業のリンクかを見分ける
#   出どころ  user=ユーザーの発言 / tool=ツールの結果（読んだファイル・Slack の検索結果など）/
#             assistant=Claude の発言とツール呼び出し / summary=会話が長くなったときの要約
#
# 同じ投稿は 1 件にまとめる（?thread_ts= の有無で形が違っても同じ投稿）。URL は要約以外に出てきた形のうち
# いちばん長いものを出す。要約は URL を途中で切ることがあるので、要約にしか無い投稿にはその旨を添える。
#
# 読むのはユーザーと Claude のやりとりだけ。CLAUDE.md・メモリの索引・スキル本文など、
# 自動で差し込まれる内容は対象にしない。
#
# 終了コード:
#   0  読めた（0 件のときは何も出さない）
#   1  会話の記録が見つからない・jq が無い（Claude Code 以外で実行した場合など）

# wing・wing-frontend・wing-ai-backend の .claude/skills/qa-review/sh/ に同じファイルを置いている。直すときは 3 つとも同じ内容にする。
set -uo pipefail

err() { printf '\033[1;31m[slack-links:error]\033[0m %s\n' "$*" >&2; }

SESSION_ID="${1:-${CLAUDE_CODE_SESSION_ID:-}}"
if [[ -z "$SESSION_ID" ]]; then
  err "セッション ID が分かりません（CLAUDE_CODE_SESSION_ID が無い）。引数で渡してください"
  exit 1
fi
command -v jq > /dev/null || { err "jq コマンドがありません"; exit 1; }

# 会話の記録は projects/<作業ディレクトリ由来の名前>/<sessionId>.jsonl にある
TRANSCRIPT="$(ls "${CLAUDE_CONFIG_DIR:-$HOME/.claude}"/projects/*/"${SESSION_ID}".jsonl 2> /dev/null | head -1)"
if [[ -z "$TRANSCRIPT" ]]; then
  err "会話の記録が見つかりません（sessionId=${SESSION_ID}）"
  exit 1
fi

# 投稿への固定リンク（/archives/<チャンネル>/p<投稿>）だけを拾う。スレッド内の投稿は ?thread_ts= が付く
URL_RE='https://[a-z0-9-]+\.slack\.com/archives/[A-Z0-9]+/p[0-9]+(?:\?[A-Za-z0-9=&._%-]+)?'

# 1 行 = 投稿のキー（/archives/<チャンネル>/p<投稿>）<TAB> URL <TAB> 出どころ <TAB> 日付 <TAB> 前後の文
jq -r --arg re "$URL_RE" '
  def blocks: if type == "string" then [{type: "text", text: .}] elif type == "array" then . else [] end;
  def body:
    if .type == "text" then (.text // "")
    elif .type == "tool_result" then
      (.content | if type == "string" then . elif type == "array" then (map(.text? // "") | join(" ")) else tostring end)
    elif .type == "tool_use" then (.input | tostring)
    else "" end;
  select((.type == "user" or .type == "assistant") and .isSidechain != true and .isMeta != true)
  | .type as $role
  | (.isCompactSummary == true) as $summary
  | (try (.timestamp | sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601 + 32400 | strftime("%Y-%m-%d")) catch "-") as $date
  | (.message.content | blocks)[]
  | (if $summary then "summary" elif .type == "tool_result" then "tool" else $role end) as $src
  | body
  # ツールの結果には JSON のまま入った https:\/\/... の形もあるので、元の形に戻してから探す
  | gsub("\\\\/"; "/")
  | gsub("\\s+"; " ")
  | match("(.{0,60})(" + $re + ")(?=(.{0,40}))"; "g")
  | (.captures[1].string | sub("[.?&]+$"; "")) as $url
  | [($url | sub("\\?.*$"; "") | sub("^https://[^/]+"; "")), $url, $src, $date,
     (.captures[0].string + "⟨URL⟩" + (.captures[2].string // ""))]
  | @member-9
' "$TRANSCRIPT" | awk -F'\t' '
  {
    key = $1
    if (!(key in seen)) { order[++n] = key; seen[key] = 1 }
    count[key SUBSEP $3]++
    if ($3 == "summary") {
      if (!(key in s_url)) { s_url[key] = $2; s_date[key] = $4; s_ctx[key] = $5 }
    } else {
      if (!(key in ctx)) { date[key] = $4; ctx[key] = $5 }
      if (length($2) > length(url[key])) url[key] = $2
    }
  }
  END {
    split("user tool assistant summary", srcs, " ")
    for (i = 1; i <= n; i++) {
      key = order[i]; from = ""
      for (k = 1; k <= 4; k++) if (count[key SUBSEP srcs[k]]) from = from " " srcs[k] "×" count[key SUBSEP srcs[k]]
      if (key in ctx) {
        printf "%s\n  初出: %s  出どころ:%s\n  前後: %s\n", url[key], date[key], from, ctx[key]
      } else {
        printf "%s\n  初出: %s  出どころ:%s\n  前後: %s\n", s_url[key], s_date[key], from, s_ctx[key]
        print "  （要約にだけ残っているリンク。URL が途中で切れていることがあるので、そのまま書かずユーザーに確認する）"
      }
    }
  }
'
