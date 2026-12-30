#!/usr/bin/env bash
# /qa-review·/qa-share 용: ▪️ URL 에 쓸 모집을 DB 로 확인한다.
#
# seed 나 과거 QA 관점에 있는 모집 코드는 모집 기간이 끝났거나 설정이 바뀌어 있을 수 있다.
# URL 을 쓰기 전에 지금 입장할 수 있는지(enterable)와 관점을 확인할 수 있는 설정인지를 여기서 확인한다.
#
# 사용법:
#   bash .claude/skills/qa-review/sh/qa-jobs.sh dev --company company1
#       기업의 모집을 목록으로 출력한다(입장할 수 없는 모집도 state 와 함께 나온다)
#   bash .claude/skills/qa-review/sh/qa-jobs.sh dev --url /v2/interview/ap
#       해당 면접 화면으로 가는 모집을 기업 횡단으로 찾는다(입장할 수 있는 모집만)
#   bash .claude/skills/qa-review/sh/qa-jobs.sh dev --company company1 --url /interview/trial-career
#       기업 안에서 해당 면접 화면으로 가는 모집으로 좁힌다
#   bash .claude/skills/qa-review/sh/qa-jobs.sh dev --step myPage
#       채용 플로우 순서에 해당 종류의 화면이 있는 모집을 찾는다(--company·--url 과 함께 쓸 수 있다)
#       종류(job_route_urls.flow_step_type): myPage / personalInfo / form / chat / entryMovie / movieSeminar /
#       introduction / aiInterview / ending / entryManagementSurvey 등
#   bash .claude/skills/qa-review/sh/qa-jobs.sh prod --job company1-v1
#       1건의 설정을 모두 출력한다(entry_url 포함)
#   목록은 최대 30건(입장할 수 있는 모집 우선, 갱신 최신순). 모집이 많은 기업은 --url 로 좁힌다.
#
# 환경:
#   dev   QA 환경(https://app.development.app2.app0-dev.example/)의 DB
#   prod  운영 환경(https://app.entry-interview.app0.example/)의 DB(읽기 전용 레플리카)
#   둘 다 BigQuery 의 EXTERNAL_QUERY 로 읽기만 하며 쓰기는 하지 않는다.
#
# enterable(입장 가능) 조건은 입장할 때 호출되는 모집 조회 API
# (app1-frontend 의 src/app/api/companies/[companyCode]/jobs/[jobCode]/route.ts)와 같다:
#   기업·모집이 삭제되지 않고 유효(is_active)하며, 모집 기간이 있으면 현재가 그 기간 안
#
# state:
#   within_period / no_period(모집 기간 없음)                          입장 가능
#   company_inactive / job_inactive / before_period / after_period    입장 불가
#
# 목록의 열:
#   period_end_jst    모집 기간의 끝(일본 시간)
#   interview_screen  실제로 이동하는 면접 화면의 URL. --url 은 이 열과 대조한다
#   source            interview_screen 이 정해지는 방식
#                       flow  채용 플로우(job_route_urls)의 순서. 면접 계열 URL 을 순서대로 나열한다(튜토리얼 포함)
#                       job   모집 설정의 면접 URL(jobs.interview_url). 비어 있으면 환경의 기본 면접 화면
#                     채용 플로우가 있는 모집은 모집 설정의 면접 URL 이 아니라 플로우 순서대로 진행한다
#                     (app1-frontend 의 src/libs/job-route-urls.server.ts 의 findJobRouteUrls)
#   limit             응시 횟수 상한(jobs.interview_limit. 비어 있으면 상한 없음)
#   smartphone / tutorial / db_agenda / ats
#                     스마트폰 대응 / 튜토리얼 / DB 아젠다(job_interview_configs) 유무 /
#                     기업의 ATS 연동(companies.ats_integration)
#
# 상세(--job)의 주요 항목:
#   entry_url                     ▪️ URL 에 그대로 옮겨 적는 입구. 입장할 수 없는 모집은 URL 대신 이유가 나온다
#   job_ats_config                자동 제출 설정(job_ats_configs. 일수·on/off·ATS 로 보낼지 여부). 행이 없으면 null
#   interview_screen / source     목록과 같다
#   route_urls                    채용 플로우 순서 전체(맨 끝의 ending 이 면접 후 화면)
#   job.interview_end_url         면접 후 도착 화면 설정
#   job.interview_limit           응시 횟수 상한
#   job.requires_submission / job.shows_feedback_report / job.interview_setup_url / job.skip_email_login
#   db_agenda_sections            DB 아젠다의 섹션(순서와 심층 질문 설정)
#
# 종료 코드:
#   0  읽기 성공(0건이어도 0)
#   1  인자 오류·bq 나 jq 가 없음·DB 를 읽지 못함

# app1·app1-frontend·app1-ai-backend 의 .claude/skills/qa-review/sh/ 에 같은 파일을 두고 있다. 고칠 때는 3개 모두 같은 내용으로 맞춘다.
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
      err "알 수 없는 인자: $1"
      usage 1
      ;;
  esac
done

case "$ENV_KEY" in
  dev)
    PROJECT="app2-development"
    CONNECTION="100000000019.asia-northeast1.app2_replica"
    APP_ORIGIN="https://app.development.app2.app0-dev.example"
    ;;
  prod)
    PROJECT="app2-entry-interview-prod"
    CONNECTION="100000000020.asia-northeast1.entry_interview_replica"
    APP_ORIGIN="https://app.entry-interview.app0.example"
    ;;
  *)
    err "환경(dev 또는 prod)을 지정해 주세요"
    usage 1
    ;;
esac

if [[ -z "$COMPANY" && -z "$JOB" && -z "$URL_PART" && -z "$STEP" ]]; then
  err "--company / --job / --url / --step 중 하나를 지정해 주세요"
  usage 1
fi

# 값은 SQL 에 삽입하므로 코드와 URL 에 쓰이는 문자만 통과시킨다
[[ -z "$COMPANY" || "$COMPANY" =~ ^[A-Za-z0-9_-]+$ ]] || { err "--company 에 사용할 수 없는 문자가 있습니다: $COMPANY"; exit 1; }
[[ -z "$JOB" || "$JOB" =~ ^[A-Za-z0-9_-]+$ ]] || { err "--job 에 사용할 수 없는 문자가 있습니다: $JOB"; exit 1; }
[[ -z "$URL_PART" || "$URL_PART" =~ ^[A-Za-z0-9/_.?=\&-]+$ ]] || { err "--url 에 사용할 수 없는 문자가 있습니다: $URL_PART"; exit 1; }
[[ -z "$STEP" || "$STEP" =~ ^[A-Za-z]+$ ]] || { err "--step 에 사용할 수 없는 문자가 있습니다: $STEP"; exit 1; }

command -v bq > /dev/null || { err "bq 커맨드가 없습니다(Google Cloud SDK 를 설치해 주세요)"; exit 1; }
command -v jq > /dev/null || { err "jq 커맨드가 없습니다"; exit 1; }

# 아래는 PostgreSQL 쪽 SQL 조각. BigQuery 의 r"""...""" 에 넣으므로 문자열은 $$ 로 감싼다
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
# 모집 조회 API 는 usage_periods 를 deleted 로 거르지 않고 읽으므로 여기서도 거르지 않는다
FROM_JOBS='FROM jobs j
  JOIN companies c ON c.id = j.company_id
  LEFT JOIN usage_periods up ON up.job_id = j.id
  WHERE c.deleted = false AND j.deleted = false'

WHERE_EXTRA=""
[[ -n "$COMPANY" ]] && WHERE_EXTRA+=" AND c.code = \$\$${COMPANY}\$\$"
[[ -n "$JOB" ]] && WHERE_EXTRA+=" AND j.code = \$\$${JOB}\$\$"
[[ -n "$URL_PART" ]] && WHERE_EXTRA+=" AND (${INTERVIEW_SCREEN}) LIKE \$\$%${URL_PART}%\$\$"
[[ -n "$STEP" ]] && WHERE_EXTRA+=" AND EXISTS (SELECT 1 FROM job_route_urls r WHERE r.job_id = j.id AND r.deleted = false AND r.flow_step_type = \$\$${STEP}\$\$)"
# 기업을 정하지 않고 찾을 때는 입장할 수 있는 모집으로만 좁힌다
[[ -z "$COMPANY" && -z "$JOB" ]] && WHERE_EXTRA+=" AND ${ENTERABLE}"

run_bq() {
  local format="$1" pg_sql="$2"
  bq --quiet --project_id="$PROJECT" query --use_legacy_sql=false --format="$format" --max_rows="$LIST_LIMIT" \
    "SELECT * FROM EXTERNAL_QUERY(\"${CONNECTION}\", r\"\"\"${pg_sql}\"\"\")"
}

if [[ -n "$JOB" ]]; then
  # 1건의 상세. 열의 증감에 영향받지 않도록 행을 통째로 JSON 으로 반환한다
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

  RESULT="$(run_bq json "$PG_SQL")" || { err "DB 를 읽지 못했습니다(${ENV_KEY})"; printf '%s\n' "$RESULT" >&2; exit 1; }
  if [[ "$(jq 'length' <<< "$RESULT")" == "0" ]]; then
    echo "해당하는 모집이 없습니다(${ENV_KEY} / job_code=${JOB}. 삭제되었거나 모집 코드가 잘못되었습니다)"
    exit 0
  fi
  # 설정 확인에 필요 없는 ID·일시는 빼고, 순서와 아젠다는 1행씩으로 정리한다.
  # 입장할 수 없는 모집은 entry_url 을 출력하지 않는다(기간 밖의 URL 을 그대로 옮겨 적지 않도록)
  jq --arg origin "$APP_ORIGIN" '
    def trim_row: del(.id, .company_id, .company_code, .job_id, .job_code, .created_at, .updated_at, .deleted, .deleted_at);
    .[] |
    (.company | fromjson) as $c | (.job | fromjson) as $j | (.enterable == "true") as $enterable |
    (.job_ats_config // "null" | fromjson) as $jac |
    {
      entry_url: (if $enterable then "\($origin)/?company_code=\($c.code)&job_code=\($j.code)"
                  else "(입장할 수 없는 모집. 지원자 입구 URL 로는 쓰지 않는다)" end),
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

RESULT="$(run_bq pretty "$PG_SQL")" || { err "DB 를 읽지 못했습니다(${ENV_KEY})"; printf '%s\n' "$RESULT" >&2; exit 1; }
if [[ -z "$RESULT" ]]; then
  echo "해당하는 모집이 없습니다(${ENV_KEY})"
  exit 0
fi
printf '%s\n' "$RESULT"
# 표의 행은 | 로 시작한다(머리글 1행을 뺀 수가 모집 건수)
ROWS=$(($(grep -c '^|' <<< "$RESULT") - 1))
if ((ROWS >= LIST_LIMIT)); then
  echo "(${LIST_LIMIT}건에서 잘렸습니다. 모집이 더 있습니다. --url·--step 으로 좁혀 주세요)"
fi
echo "(URL 에 쓸 모집은 --job 으로 1건씩 확인해 주세요)"
