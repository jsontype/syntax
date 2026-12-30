#!/usr/bin/env bash
# /qa-review 용: 이 세션 대화에 나온 Slack 링크를 출처와 앞뒤 문장과 함께 나열한다.
#
# 「관련 slack」 열에는 기억이 아니라 여기 나온 URL 을 그대로 옮긴다.
# 대화가 길어져 요약된 뒤에도 찾아낼 수 있고, 게시물 ID 를 잘못 옮기는 일도 없다.
#
# 사용법:
#   bash .claude/skills/qa-review/sh/slack-links.sh               # 현재 세션
#   bash .claude/skills/qa-review/sh/slack-links.sh <sessionId>   # 세션 지정
#
# 출력(게시물별. 대화에 나온 순):
#   <URL>
#     첫 등장: 2026-11-12  출처: user×1 tool×2
#     앞뒤: <처음 나온 곳의 앞뒤 문장. 링크 위치는 ⟨URL⟩>
#
#   첫 등장   대화에 처음 나온 날(일본 시간). 몇 주씩 이어지는 세션에서 어느 작업의 링크인지 구분한다
#   출처      user=사용자 발언 / tool=도구 결과(읽은 파일·Slack 검색 결과 등) /
#             assistant=Claude 의 발언과 도구 호출 / summary=대화가 길어졌을 때의 요약
#
# 같은 게시물은 1건으로 합친다(?thread_ts= 유무로 형태가 달라도 같은 게시물). URL 은 요약 외에 나온 형태 중
# 가장 긴 것을 출력한다. 요약은 URL 을 중간에서 자를 수 있으므로 요약에만 있는 게시물에는 그 취지를 덧붙인다.
#
# 읽는 것은 사용자와 Claude 가 주고받은 내용뿐이다. CLAUDE.md·메모리 색인·스킬 본문 등
# 자동으로 삽입되는 내용은 대상으로 하지 않는다.
#
# 종료 코드:
#   0  읽기 성공(0건일 때는 아무것도 출력하지 않는다)
#   1  대화 기록을 찾을 수 없음·jq 가 없음(Claude Code 외에서 실행한 경우 등)

# app1·app1-frontend·app1-ai-backend 의 .claude/skills/qa-review/sh/ 에 같은 파일을 두고 있다. 고칠 때는 3개 모두 같은 내용으로 맞춘다.
set -uo pipefail

err() { printf '\033[1;31m[slack-links:error]\033[0m %s\n' "$*" >&2; }

SESSION_ID="${1:-${CLAUDE_CODE_SESSION_ID:-}}"
if [[ -z "$SESSION_ID" ]]; then
  err "세션 ID 를 알 수 없습니다(CLAUDE_CODE_SESSION_ID 가 없음). 인자로 전달해 주세요"
  exit 1
fi
command -v jq > /dev/null || { err "jq 커맨드가 없습니다"; exit 1; }

# 대화 기록은 projects/<작업 디렉터리에서 만든 이름>/<sessionId>.jsonl 에 있다
TRANSCRIPT="$(ls "${CLAUDE_CONFIG_DIR:-$HOME/.claude}"/projects/*/"${SESSION_ID}".jsonl 2> /dev/null | head -1)"
if [[ -z "$TRANSCRIPT" ]]; then
  err "대화 기록을 찾을 수 없습니다(sessionId=${SESSION_ID})"
  exit 1
fi

# 게시물 고정 링크(/archives/<채널>/p<게시물>)만 수집한다. 스레드 안의 게시물에는 ?thread_ts= 가 붙는다
URL_RE='https://[a-z0-9-]+\.slack\.com/archives/[A-Z0-9]+/p[0-9]+(?:\?[A-Za-z0-9=&._%-]+)?'

# 1행 = 게시물 키(/archives/<채널>/p<게시물>)<TAB> URL <TAB> 출처 <TAB> 날짜 <TAB> 앞뒤 문장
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
  # 도구 결과에는 JSON 그대로 들어간 https:\/\/... 형태도 있으므로 원래 형태로 되돌린 뒤 찾는다
  | gsub("\\\\/"; "/")
  | gsub("\\s+"; " ")
  | match("(.{0,60})(" + $re + ")(?=(.{0,40}))"; "g")
  | (.captures[1].string | sub("[.?&]+$"; "")) as $url
  | [($url | sub("\\?.*$"; "") | sub("^https://[^/]+"; "")), $url, $src, $date,
     (.captures[0].string + "⟨URL⟩" + (.captures[2].string // ""))]
  | @tsv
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
        printf "%s\n  첫 등장: %s  출처:%s\n  앞뒤: %s\n", url[key], date[key], from, ctx[key]
      } else {
        printf "%s\n  첫 등장: %s  출처:%s\n  앞뒤: %s\n", s_url[key], s_date[key], from, s_ctx[key]
        print "  (요약에만 남아 있는 링크입니다. URL 이 중간에서 잘렸을 수 있으므로 그대로 쓰지 말고 사용자에게 확인해 주세요)"
      }
    }
  }
'
