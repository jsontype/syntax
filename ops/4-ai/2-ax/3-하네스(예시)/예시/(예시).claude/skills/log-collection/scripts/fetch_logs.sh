#!/bin/bash
# fetch_logs.sh — 버그 조사용 통합 로그 취득 스크립트
#
# 원본 로그를 `.claude/logs/` 에 JSON 형식으로 가공 없이 저장한다.
# log-collector 에이전트에서 호출되는 것을 상정.
#
# Usage:
#   fetch_logs.sh <CATEGORY> <ENV> <START> <END> [EXTRA_FILTER]
#
# CATEGORY:
#   network           HTTP LB + Cloud Armor 로그(도달성·보안 차단 조사)
#   api               Cloud Run: api(Backend API, 면접 로직·인증 등)
#   api-videos        Cloud Run: concat-videos-api(녹화 결합)
#   web               Cloud Run: web(지원자 프런트)
#   web       Cloud Run: web(관리 화면, app2 계열만)
#   developers-api    Cloud Run: developers-api(app2 dev / entry-prod 만)
#   service:<name>    Cloud Run Service(임의의 서비스명을 직접 지정)
#   job:<name>        Cloud Run Job(잡 이름을 전체로 지정, 예: `job:db-migration-entry-interview-production`)
#   all-run           env 에 존재하는 주요 Cloud Run Service 를 일괄 취득
#   all               network + all-run
#
# ENV:
#   app2-dev               (project: app2-development)
#   app2-stg               (project: app2-staging)
#   app2-entry-prod        (project: app2-entry-interview-prod)
#   app1-service1-prod         (project: app1-service1-prod)
#   app1-service2-prod      (project: app1-service2-prod)
#
# 명명 규칙:
#   Cloud Run Service 명 = {service}-{project_name}-{env_name}
#   예: api-entry-interview-production, web-service1-production
#
# TIME FORMAT:
#   ISO8601(타임존 포함), 예: 2026-04-22T10:00:00+09:00
#
# EXTRA_FILTER (임의):
#   gcloud logging 의 추가 필터식. 예: 'httpRequest.userAgent=~"iPad"'
#
# 출력:
#   .claude/logs/{YYYYMMDDHHMMSS}_{env}_{category}.json
#
# 예:
#   fetch_logs.sh network app2-entry-prod \
#     "2026-04-14T00:00:00+09:00" "2026-04-22T00:00:00+09:00" \
#     'httpRequest.userAgent=~"iPad"'
#
#   fetch_logs.sh api app2-entry-prod \
#     "2026-04-22T10:00:00+09:00" "2026-04-22T11:00:00+09:00"
#
#   fetch_logs.sh job:auto-submission-entry-interview-production app2-entry-prod \
#     "2026-04-22T00:00:00+09:00" "2026-04-23T00:00:00+09:00"
#
#   fetch_logs.sh all-run app1-service1-prod \
#     "2026-04-22T10:00:00+09:00" "2026-04-22T11:00:00+09:00"

set -e

# -----------------------------------------------------------------------------
# Usage
# -----------------------------------------------------------------------------
usage() {
  grep -E '^#( |$)' "$0" | sed -E 's/^# ?//'
  exit 1
}

[[ $# -lt 4 ]] && usage

CATEGORY="$1"
ENV_KEY="$2"
START_TIME="$3"
END_TIME="$4"
EXTRA_FILTER="${5:-}"

# -----------------------------------------------------------------------------
# 환경 해석: ENV_KEY → PROJECT_ID, PROJECT_NAME, ENV_NAME
# -----------------------------------------------------------------------------
resolve_env() {
  case "$1" in
    app2-dev)
      PROJECT_ID="app2-development"
      PROJECT_NAME="app2"
      ENV_NAME="development"
      ;;
    app2-stg)
      PROJECT_ID="app2-staging"
      PROJECT_NAME="app2"
      ENV_NAME="staging"
      ;;
    app2-entry-prod)
      PROJECT_ID="app2-entry-interview-prod"
      PROJECT_NAME="entry-interview"
      ENV_NAME="production"
      ;;
    app1-service1-prod)
      PROJECT_ID="app1-service1-prod"
      PROJECT_NAME="service1"
      ENV_NAME="production"
      ;;
    app1-service2-prod)
      PROJECT_ID="app1-service2-prod"
      PROJECT_NAME="service2"
      ENV_NAME="production"
      ;;
    *)
      echo "Error: Unknown ENV '$1'" >&2
      usage
      ;;
  esac
}

# -----------------------------------------------------------------------------
# Cloud Run 서비스명 해석
# -----------------------------------------------------------------------------
resolve_service_name() {
  case "$1" in
    api)            echo "api-${PROJECT_NAME}-${ENV_NAME}" ;;
    api-videos)     echo "concat-videos-api-${PROJECT_NAME}-${ENV_NAME}" ;;
    web)            echo "web-${PROJECT_NAME}-${ENV_NAME}" ;;
    web)    echo "web-${PROJECT_NAME}-${ENV_NAME}" ;;
    developers-api) echo "developers-api-${PROJECT_NAME}-${ENV_NAME}" ;;
    *) echo "" ;;
  esac
}

# -----------------------------------------------------------------------------
# gcloud logging filter 조립
# -----------------------------------------------------------------------------
build_cloudrun_filter() {
  local service_name="$1"
  echo "resource.type=\"cloud_run_revision\" AND resource.labels.service_name=\"${service_name}\" AND timestamp>=\"${START_TIME}\" AND timestamp<=\"${END_TIME}\""
}

build_job_filter() {
  local job_name="$1"
  echo "resource.type=\"cloud_run_job\" AND resource.labels.job_name=\"${job_name}\" AND timestamp>=\"${START_TIME}\" AND timestamp<=\"${END_TIME}\""
}

build_lb_filter() {
  echo "resource.type=\"http_load_balancer\" AND timestamp>=\"${START_TIME}\" AND timestamp<=\"${END_TIME}\""
}

# -----------------------------------------------------------------------------
# 실행: gcloud logging read → 파일 저장
# -----------------------------------------------------------------------------
run_fetch() {
  local filter="$1"
  local out_file="$2"
  if [[ -n "$EXTRA_FILTER" ]]; then
    filter="${filter} AND ${EXTRA_FILTER}"
  fi
  echo "  Filter: $filter" >&2
  gcloud logging read "$filter" \
    --project="$PROJECT_ID" \
    --limit=1000 \
    --order=asc \
    --format=json \
    > "$out_file"
  local count
  count=$(grep -c '"insertId"' "$out_file" 2>/dev/null || echo 0)
  echo "  Saved: $out_file ($count entries)" >&2
}

# -----------------------------------------------------------------------------
# Main
# -----------------------------------------------------------------------------
resolve_env "$ENV_KEY"

# `.claude/logs/` 는 app1-frontend 프로젝트 루트 아래
# 스크립트는 `.claude/skills/log-collection/scripts/` 에 배치
# → 4계층 위가 프로젝트 루트
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../../../.." && pwd)"
OUTPUT_DIR="${PROJECT_ROOT}/.claude/logs"
mkdir -p "$OUTPUT_DIR"

TIMESTAMP=$(date +%Y%m%d%H%M%S)

echo "==> Project: $PROJECT_ID"
echo "==> Category: $CATEGORY"
echo "==> Time range: $START_TIME ~ $END_TIME"
[[ -n "$EXTRA_FILTER" ]] && echo "==> Extra filter: $EXTRA_FILTER"

# gcloud 프로젝트 전환
current_project=$(gcloud config get-value project 2>/dev/null || echo "")
if [[ "$current_project" != "$PROJECT_ID" ]]; then
  echo "==> Switching gcloud project: $current_project -> $PROJECT_ID"
  gcloud config set project "$PROJECT_ID" >/dev/null
fi

# 카테고리별 분기
case "$CATEGORY" in
  network)
    OUT="${OUTPUT_DIR}/${TIMESTAMP}_${ENV_KEY}_network.json"
    run_fetch "$(build_lb_filter)" "$OUT"
    ;;

  api|api-videos|web|web|developers-api)
    SVC=$(resolve_service_name "$CATEGORY")
    if [[ -z "$SVC" ]]; then
      echo "Error: Category '$CATEGORY' is not applicable for env '$ENV_KEY'" >&2
      exit 1
    fi
    OUT="${OUTPUT_DIR}/${TIMESTAMP}_${ENV_KEY}_${CATEGORY}.json"
    echo "--> Service: $SVC"
    run_fetch "$(build_cloudrun_filter "$SVC")" "$OUT"
    ;;

  service:*)
    SVC="${CATEGORY#service:}"
    SAFE_NAME=$(echo "$SVC" | tr '/' '_')
    OUT="${OUTPUT_DIR}/${TIMESTAMP}_${ENV_KEY}_service_${SAFE_NAME}.json"
    echo "--> Service: $SVC"
    run_fetch "$(build_cloudrun_filter "$SVC")" "$OUT"
    ;;

  job:*)
    JOB_NAME="${CATEGORY#job:}"
    SAFE_NAME=$(echo "$JOB_NAME" | tr '/' '_')
    OUT="${OUTPUT_DIR}/${TIMESTAMP}_${ENV_KEY}_job_${SAFE_NAME}.json"
    echo "--> Job: $JOB_NAME"
    run_fetch "$(build_job_filter "$JOB_NAME")" "$OUT"
    ;;

  all-run)
    # env 에 존재하는 Cloud Run 서비스군을 전부 취득
    CATS="api api-videos web"
    # app2 계열에만 web / developers-api 가 존재
    if [[ "$ENV_KEY" == app2-* ]]; then
      CATS="$CATS web developers-api"
    fi
    for cat in $CATS; do
      SVC=$(resolve_service_name "$cat")
      [[ -z "$SVC" ]] && continue
      OUT="${OUTPUT_DIR}/${TIMESTAMP}_${ENV_KEY}_${cat}.json"
      echo "--> $cat: $SVC"
      run_fetch "$(build_cloudrun_filter "$SVC")" "$OUT"
    done
    ;;

  all)
    # network + all-run 을 순차 실행
    "$0" network "$ENV_KEY" "$START_TIME" "$END_TIME" "$EXTRA_FILTER"
    "$0" all-run "$ENV_KEY" "$START_TIME" "$END_TIME" "$EXTRA_FILTER"
    ;;

  *)
    echo "Error: Unknown CATEGORY '$CATEGORY'" >&2
    usage
    ;;
esac

echo "==> Done"
