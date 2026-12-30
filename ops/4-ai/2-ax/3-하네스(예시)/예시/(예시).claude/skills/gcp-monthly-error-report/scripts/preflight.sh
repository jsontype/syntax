#!/usr/bin/env bash
# 사전 점검. 실패한 단계에서 이유와 요청 문구를 표시하고 exit 1 한다(이후 처리로 진행하지 않는다).
#   usage: preflight.sh                 # (1) gcloud 인증 (2) logging-platform BQ 쿼리 권한
#          preflight.sh <PROJECT_ID>    # (1)(2) 에 더해 (3) 대상 GCP 의 알림 조회 권한
#          preflight.sh --alerts-only <PROJECT_ID>   # (3) 만
set -uo pipefail
BQP=${LOGGING_BQ_PROJECT:-company1-logging-platform-prod}
ONLY_ALERTS=0
if [[ "${1:-}" == "--alerts-only" ]]; then ONLY_ALERTS=1; shift; fi
PROJECT=${1:-}

ok()   { echo "  [OK]   $*"; }
fail() { echo "  [NG]   $*"; }

if [[ $ONLY_ALERTS -eq 0 ]]; then
  echo "== (1) gcloud 커맨드 사용 가능 여부"
  if ! command -v gcloud >/dev/null 2>&1; then
    fail "gcloud 커맨드를 찾을 수 없습니다. Google Cloud SDK 를 설치해 주세요."; exit 1
  fi
  ACCOUNT=$(gcloud auth list --filter=status:ACTIVE --format="value(account)" 2>/dev/null | head -1)
  if [[ -z "$ACCOUNT" ]] || ! gcloud auth print-access-token >/dev/null 2>&1; then
    fail "gcloud 에 로그인되어 있지 않습니다(유효한 계정이 없습니다)."
    cat <<MSG
  다음 커맨드로 로그인한 뒤 다시 실행해 주세요:
    gcloud auth login
  계정이 여러 개인 경우 사용할 계정을 지정:
    gcloud config set account <your-account>@company1.jp
MSG
    exit 1
  fi
  ok "gcloud 사용 가능(계정: $ACCOUNT)"

  echo "== (2) $BQP 의 BigQuery 에 대한 쿼리 실행 가능 여부"
  BQ_ERR=$(bq query --project_id="$BQP" --use_legacy_sql=false --dry_run --format=none \
    "SELECT 1 FROM \`$BQP.logging_app.raw_logs\` WHERE event_timestamp >= TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 1 DAY) LIMIT 1" 2>&1 >/dev/null)
  if [[ $? -ne 0 ]]; then
    fail "BigQuery($BQP)에 쿼리를 실행할 수 없습니다."
    echo "  에러: $(echo "$BQ_ERR" | grep -v '^$' | tail -2 | tr '\n' ' ')"
    cat <<MSG
  인프라 담당 부서에 GCP: $BQP 의 BQ 쿼리 권한을 부여해 달라고 요청해 주세요.
    필요한 IAM 역할:
      - roles/bigquery.user        (프로젝트 $BQP: 쿼리 Job 실행)
      - roles/bigquery.dataViewer  (데이터셋 logging_app / logging_db / logging_audit: SELECT)
    ※ developer Google 그룹에 부여된 역할과 같은 구성(company1-logging-platform 리포지토리 iam_group_developer_add)
MSG
    exit 1
  fi
  ok "BigQuery 쿼리 실행 가능($BQP.logging_app.raw_logs 에 dry-run 성공)"
fi

if [[ -n "$PROJECT" ]]; then
  echo "== (3) 대상 GCP 「$PROJECT」의 알림 정보 조회 가능 여부"
  POL_ERR=$(gcloud alpha monitoring policies list --project="$PROJECT" --limit=1 --format="value(name)" 2>&1 >/dev/null)
  if [[ $? -ne 0 ]]; then
    fail "대상 GCP 「$PROJECT」의 알림 정책을 가져올 수 없습니다."
    echo "  에러: $(echo "$POL_ERR" | grep -v '^$' | tail -2 | tr '\n' ' ')"
    cat <<MSG
  인프라 담당 부서에 <$PROJECT> 의 알림 조회 권한을 부여해 달라고 요청해 주세요.
    필요한 IAM 역할:
      - roles/monitoring.viewer  (프로젝트 $PROJECT: 알림 정책 목록·메트릭 시계열 조회)
    ※ 발생 횟수 추정(Monitoring API timeSeries.list)에도 같은 역할이 필요
MSG
    exit 1
  fi
  ok "알림 정책 조회 가능($PROJECT)"
fi
echo "preflight: 모두 OK"
