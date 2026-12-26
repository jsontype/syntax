#!/usr/bin/env bash
# /qa-review・/qa-share 用: ▪️ URL に書く募集を DB で確かめる。
#
# seed や過去の QA 観点にある募集コードは、募集期間が切れていたり設定が変わっていたりする。
# URL を書く前に、いま入場できること（enterable）と、観点を確かめられる設定であることをここで確かめる。
#
# 使い方:
#   bash .claude/skills/qa-review/sh/qa-jobs.sh dev --company jsontyper
#       企業の募集を一覧する（入場できない募集も state つきで出る）
#   bash .claude/skills/qa-review/sh/qa-jobs.sh dev --url /v2/interview/ap
#       その面接画面へ進む募集を、企業をまたいで探す（入場できる募集だけ）
#   bash .claude/skills/qa-review/sh/qa-jobs.sh dev --company jsontyper --url /interview/trial-career
#       企業の中で、その面接画面へ進む募集に絞る
#   bash .claude/skills/qa-review/sh/qa-jobs.sh dev --step myPage
#       採用フローの順路にその種類の画面がある募集を探す（--company・--url と併用できる）
#       種類（job_route_urls.flow_step_type）: myPage / personalInfo / form / chat / entryMovie / movieSeminar /
#       introduction / aiInterview / ending / entryManagementSurvey など
#   bash .claude/skills/qa-review/sh/qa-jobs.sh prod --job jsontyper-v1
#       1 件の設定をすべて出す（entry_url つき）
#   一覧は最大 30 件（入場できる募集を先に、更新が新しい順）。募集の多い企業は --url で絞る。
#
# 環境:
#   dev   QA環境（https://app.development.nest.tsubasa-dev.example/）の DB
#   prod  本番環境（https://app.entry-interview.tsubasa.example/）の DB（読み取り用レプリカ）
#   どちらも BigQuery の EXTERNAL_QUERY で読むだけで、書き込みはしない。
#
# enterable（入場できる）の条件は、入場時に呼ばれる募集取得 API
# （wing-frontend の src/app/api/companies/[companyCode]/jobs/[jobCode]/route.ts）と同じ:
#   企業・募集が削除されておらず有効（is_active）で、募集期間があるなら現在がその期間内
#
# state:
#   within_period / no_period（募集期間なし）                          入場できる
#   company_inactive / job_inactive / before_period / after_period    入場できない
#
# 一覧の列:
#   period_end_jst    募集期間の終わり（日本時間）
#   interview_screen  実際に進む面接画面の URL。--url はこの列と照合する
#   source            interview_screen の決まり方
#                       flow  採用フロー（job_route_urls）の順路。面接系の URL を順に並べる（チュートリアルを含む）
#                       job   募集設定の面接 URL（jobs.interview_url）。空なら環境の既定の面接画面
#                     採用フローがある募集は、募集設定の面接 URL ではなく順路で進む
#                     （wing-frontend の src/libs/job-route-urls.server.ts の findJobRouteUrls）
#   limit             受験回数の上限（jobs.interview_limit。空は上限なし）
#   smartphone / tutorial / db_agenda / ats
#                     スマホ対応 / チュートリアル / DB アジェンダ（job_interview_configs）の有無 /
#                     企業の ATS 連携（companies.ats_integration）
#
# 詳細（--job）の主な項目:
#   entry_url                     ▪️ URL にそのまま写す入口。入場できない募集では URL の代わりに理由が出る
#   job_ats_config                自動提出の設定（job_ats_configs。日数・オン/オフ・ATS へ送るか）。行が無ければ null
#   interview_screen / source     一覧と同じ
#   route_urls                    採用フローの順路の全体（末尾の ending が面接後の画面）
#   job.interview_end_url         面接後の着地画面の設定
#   job.interview_limit           受験回数の上限
#   job.requires_submission / job.shows_feedback_report / job.interview_setup_url / job.skip_email_login
#   db_agenda_sections            DB アジェンダのセクション（順番と深掘りの設定）
#
# 終了コード:
#   0  読めた（0 件でも 0）
#   1  引数の誤り・bq や jq が無い・DB を読めなかった

# wing・wing-frontend・wing-ai-backend の .claude/skills/qa-review/sh/ に同じファイルを置いている。直すときは 3 つとも同じ内容にする。
set -uo pipefail

LIST_LIMIT=30

err() { printf '\033[1;31m[qa-jobs:error]\033[0m %s\n' "$*" >&2; }

usage() {
  awk 'NR==1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "$0"
  exit "${1:-0}"
}

ENV_KEY=""
COMPANY=""
JOB=""
URL_PART=""
STEP=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    dev | prod)
      ENV_KEY="$1"
      shift
      ;;
    --company)
      COMPANY="${2:-}"
      shift 2 || usage 1
      ;;
    --job)
      JOB="${2:-}"
      shift 2 || usage 1
      ;;
    --url)
      URL_PART="${2:-}"
      shift 2 || usage 1
      ;;
    --step)
      STEP="${2:-}"
      shift 2 || usage 1
      ;;
    -h | --help) usage 0 ;;
    *)
      err "不明な引数: $1"
      usage 1
      ;;
  esac
done

case "$ENV_KEY" in
  dev)
    PROJECT="nest-development"
    CONNECTION="561750815405.asia-northeast1.nest_replica"
    APP_ORIGIN="https://app.development.nest.tsubasa-dev.example"
    ;;
  prod)
    PROJECT="nest-entry-interview-prod"
    CONNECTION="588741146294.asia-northeast1.entry_interview_replica"
    APP_ORIGIN="https://app.entry-interview.tsubasa.example"
    ;;
  *)
    err "環境（dev か prod）を指定してください"
    usage 1
    ;;
esac

if [[ -z "$COMPANY" && -z "$JOB" && -z "$URL_PART" && -z "$STEP" ]]; then
  err "--company / --job / --url / --step のどれかを指定してください"
  usage 1
fi

# 値は SQL に埋め込むので、コードと URL に使われる文字だけを通す
[[ -z "$COMPANY" || "$COMPANY" =~ ^[A-Za-z0-9_-]+$ ]] || { err "--company に使えない文字があります: $COMPANY"; exit 1; }
[[ -z "$JOB" || "$JOB" =~ ^[A-Za-z0-9_-]+$ ]] || { err "--job に使えない文字があります: $JOB"; exit 1; }
[[ -z "$URL_PART" || "$URL_PART" =~ ^[A-Za-z0-9/_.?=\&-]+$ ]] || { err "--url に使えない文字があります: $URL_PART"; exit 1; }
[[ -z "$STEP" || "$STEP" =~ ^[A-Za-z]+$ ]] || { err "--step に使えない文字があります: $STEP"; exit 1; }

command -v bq > /dev/null || { err "bq コマンドがありません（Google Cloud SDK を入れてください）"; exit 1; }
command -v jq > /dev/null || { err "jq コマンドがありません"; exit 1; }

# 以下は PostgreSQL 側の SQL の部品。BigQuery の r"""...""" に入れるので、文字列は $$ で囲む
# shellcheck disable=SC2016
ENTERABLE='(c.is_active AND j.is_active AND (up.id IS NULL OR now() BETWEEN up.start_date AND up.end_date))'
# shellcheck disable=SC2016
STATE='CASE
    WHEN NOT c.is_active THEN $$company_inactive$$
    WHEN NOT j.is_active THEN $$job_inactive$$
    WHEN up.id IS NULL THEN $$no_period$$
    WHEN now() < up.start_date THEN $$before_period$$
    WHEN now() > up.end_date THEN $$after_period$$
    ELSE $$within_period$$
  END'
HAS_FLOW='EXISTS (SELECT 1 FROM job_route_urls r WHERE r.job_id = j.id AND r.deleted = false)'
# shellcheck disable=SC2016
FLOW_INTERVIEW_URLS='(SELECT string_agg(r.url, $$ > $$ ORDER BY r."order") FROM job_route_urls r
      WHERE r.job_id = j.id AND r.deleted = false AND r.url LIKE $$%/interview/%$$)'
INTERVIEW_SCREEN="CASE WHEN ${HAS_FLOW} THEN ${FLOW_INTERVIEW_URLS} ELSE j.interview_url END"
SCREEN_SOURCE="CASE WHEN ${HAS_FLOW} THEN \$\$flow\$\$ ELSE \$\$job\$\$ END"
# 募集取得 API は usage_periods を deleted で絞らずに読むので、ここでも絞らない
FROM_JOBS='FROM jobs j
  JOIN companies c ON c.id = j.company_id
  LEFT JOIN usage_periods up ON up.job_id = j.id
  WHERE c.deleted = false AND j.deleted = false'

WHERE_EXTRA=""
[[ -n "$COMPANY" ]] && WHERE_EXTRA+=" AND c.code = \$\$${COMPANY}\$\$"
[[ -n "$JOB" ]] && WHERE_EXTRA+=" AND j.code = \$\$${JOB}\$\$"
[[ -n "$URL_PART" ]] && WHERE_EXTRA+=" AND (${INTERVIEW_SCREEN}) LIKE \$\$%${URL_PART}%\$\$"
[[ -n "$STEP" ]] && WHERE_EXTRA+=" AND EXISTS (SELECT 1 FROM job_route_urls r WHERE r.job_id = j.id AND r.deleted = false AND r.flow_step_type = \$\$${STEP}\$\$)"
# 企業を決めずに探すときは、入場できる募集だけに絞る
[[ -z "$COMPANY" && -z "$JOB" ]] && WHERE_EXTRA+=" AND ${ENTERABLE}"

run_bq() {
  local format="$1" pg_sql="$2"
  bq --quiet --project_id="$PROJECT" query --use_legacy_sql=false --format="$format" --max_rows="$LIST_LIMIT" \
    "SELECT * FROM EXTERNAL_QUERY(\"${CONNECTION}\", r\"\"\"${pg_sql}\"\"\")"
}

if [[ -n "$JOB" ]]; then
  # 1 件の詳細。列の増減に左右されないよう、行をまるごと JSON にして返す
  PG_SQL="SELECT
  ${ENTERABLE} AS enterable,
  ${STATE} AS state,
  to_char(up.start_date AT TIME ZONE \$\$Asia/Tokyo\$\$, \$\$YYYY-MM-DD HH24:MI\$\$) AS period_start_jst,
  to_char(up.end_date AT TIME ZONE \$\$Asia/Tokyo\$\$, \$\$YYYY-MM-DD HH24:MI\$\$) AS period_end_jst,
  ${INTERVIEW_SCREEN} AS interview_screen,
  ${SCREEN_SOURCE} AS source,
  (to_jsonb(c) - \$\$description\$\$::text - \$\$ats_webhook_url\$\$::text)::text AS company,
  (to_jsonb(j) - \$\$description\$\$::text)::text AS job,
  (SELECT to_jsonb(a)::text FROM job_ats_configs a WHERE a.job_id = j.id AND a.deleted = false LIMIT 1) AS job_ats_config,
  (SELECT json_agg(json_build_object(\$\$order\$\$, r.\"order\", \$\$type\$\$, r.flow_step_type, \$\$url\$\$, r.url) ORDER BY r.\"order\")::text
     FROM job_route_urls r WHERE r.job_id = j.id AND r.deleted = false) AS route_urls,
  (SELECT json_agg(json_build_object(\$\$code\$\$, m.code, \$\$name\$\$, m.name, \$\$depth_mode\$\$, s.depth_mode,
            \$\$depth_min\$\$, s.depth_min, \$\$depth_max\$\$, s.depth_max) ORDER BY s.sort_order)::text
     FROM job_interview_configs ic
     JOIN job_interview_sections s ON s.job_interview_config_id = ic.id AND s.deleted = false
     JOIN interview_section_masters m ON m.id = s.section_master_id
    WHERE ic.job_id = j.id AND ic.deleted = false) AS db_agenda_sections
  ${FROM_JOBS}${WHERE_EXTRA}"

  RESULT="$(run_bq json "$PG_SQL")" || { err "DB を読めませんでした（${ENV_KEY}）"; printf '%s\n' "$RESULT" >&2; exit 1; }
  if [[ "$(jq 'length' <<< "$RESULT")" == "0" ]]; then
    echo "該当する募集がありません（${ENV_KEY} / job_code=${JOB}。削除済みか、募集コードの誤り）"
    exit 0
  fi
  # 設定の確認に要らない ID・日時は落とし、順路とアジェンダは 1 行ずつにまとめる。
  # 入場できない募集は entry_url を出さない（期間外の URL をそのまま写してしまわないように）
  jq --arg origin "$APP_ORIGIN" '
    def trim_row: del(.id, .company_id, .company_code, .job_id, .job_code, .created_at, .updated_at, .deleted, .deleted_at);
    .[] |
    (.company | fromjson) as $c | (.job | fromjson) as $j | (.enterable == "true") as $enterable |
    (.job_ats_config // "null" | fromjson) as $jac |
    {
      entry_url: (if $enterable then "\($origin)/?company_code=\($c.code)&job_code=\($j.code)"
                  else "（入場できない募集。応募者の入口の URL としては書かない）" end),
      enterable: $enterable, state, period_start_jst, period_end_jst,
      interview_screen, source,
      job_ats_config: (if $jac then ($jac | trim_row) else null end),
      company: ($c | trim_row),
      job: ($j | trim_row),
      route_urls: ((.route_urls // "[]" | fromjson)
        | map("\(.order) \(.url)" + (if .type then "  [\(.type)]" else "" end))),
      db_agenda_sections: ((.db_agenda_sections // "[]" | fromjson)
        | map("\(.code)（\(.name)） depth=\(.depth_mode // "-") \(.depth_min // "-")〜\(.depth_max // "-")"))
    }' <<< "$RESULT"
  exit 0
fi

PG_SQL="SELECT
  ${ENTERABLE} AS enterable,
  ${STATE} AS state,
  c.code AS company_code,
  j.code AS job_code,
  left(j.title, 30) AS title,
  to_char(up.end_date AT TIME ZONE \$\$Asia/Tokyo\$\$, \$\$YYYY-MM-DD\$\$) AS period_end_jst,
  ${INTERVIEW_SCREEN} AS interview_screen,
  ${SCREEN_SOURCE} AS source,
  j.interview_limit AS \"limit\",
  j.enable_smartphone_support AS smartphone,
  j.enable_tutorial AS tutorial,
  EXISTS (SELECT 1 FROM job_interview_configs ic WHERE ic.job_id = j.id AND ic.deleted = false) AS db_agenda,
  c.ats_integration AS ats
  ${FROM_JOBS}${WHERE_EXTRA}
  ORDER BY 1 DESC, j.updated_at DESC
  LIMIT ${LIST_LIMIT}"

RESULT="$(run_bq pretty "$PG_SQL")" || { err "DB を読めませんでした（${ENV_KEY}）"; printf '%s\n' "$RESULT" >&2; exit 1; }
if [[ -z "$RESULT" ]]; then
  echo "該当する募集がありません（${ENV_KEY}）"
  exit 0
fi
printf '%s\n' "$RESULT"
# 表の行は | で始まる（見出しの 1 行を除いた数が募集の件数）
ROWS=$(($(grep -c '^|' <<< "$RESULT") - 1))
if ((ROWS >= LIST_LIMIT)); then
  echo "（${LIST_LIMIT} 件で打ち切り。ほかにも募集がある。--url・--step で絞る）"
fi
echo "（URL に書く募集は --job で 1 件ずつ確かめる）"
