#!/usr/bin/env bash
# 대상 GCP 프로젝트·대상 월의 ERROR 로그를 logging-platform 의 BigQuery 에서 가져온다.
# usage: fetch_bq_errors.sh <PROJECT_ID> <YYYYMM> <OUT_DIR>
# env:   LOGGING_BQ_PROJECT (default company1-logging-platform-prod)
set -euo pipefail
PROJECT=${1:?PROJECT_ID}; YM=${2:?YYYYMM}; OUT=${3:?OUT_DIR}
BQP=${LOGGING_BQ_PROJECT:-company1-logging-platform-prod}
[[ "$YM" =~ ^[0-9]{6}$ ]] || { echo "YYYYMM 형식으로 지정해 주세요: $YM" >&2; exit 1; }
Y=${YM:0:4}; M=${YM:4:2}
START="$Y-$M-01 00:00:00+09"
END=$(python3 - "$Y" "$M" <<'PY'
import sys; y,m=int(sys.argv[1]),int(sys.argv[2]); nm=1 if m==12 else m+1; ny=y+1 if m==12 else y
print(f"{ny:04d}-{nm:02d}-01 00:00:00+09")
PY
)
mkdir -p "$OUT"
echo "project=$PROJECT month=$YM range=[$START, $END) bq_project=$BQP" | tee "$OUT/counts.txt"

q() { bq query --project_id="$BQP" --use_legacy_sql=false --format=json --max_rows=500000 "$1"; }

# --- app: Cloud Run service / job（severity >= ERROR）---
q "SELECT CAST(event_timestamp AS STRING) ts, severity, resource_type, service_name,
  JSON_VALUE(json_raw,'\$.resource.labels.revision_name') revision,
  JSON_VALUE(json_raw,'\$.resource.labels.job_name') job,
  REGEXP_EXTRACT(JSON_VALUE(json_raw,'\$.logName'), r'/logs/(.*)\$') log_id,
  SUBSTR(JSON_VALUE(json_raw,'\$.textPayload'),1,2000) text_payload,
  JSON_VALUE(json_raw,'\$.jsonPayload.message') jp_message,
  JSON_VALUE(json_raw,'\$.jsonPayload.msg') jp_msg,
  JSON_VALUE(json_raw,'\$.jsonPayload.error') jp_error,
  SUBSTR(JSON_VALUE(json_raw,'\$.jsonPayload.exception'),1,3000) jp_exception,
  SUBSTR(JSON_VALUE(json_raw,'\$.jsonPayload.stdout_tail'),1,1500) jp_stdout_tail,
  SUBSTR(JSON_VALUE(json_raw,'\$.jsonPayload.stderr_tail'),1,1500) jp_stderr_tail,
  JSON_VALUE(json_raw,'\$.jsonPayload.logger') jp_logger,
  JSON_VALUE(json_raw,'\$.jsonPayload.function') jp_function,
  SUBSTR(TO_JSON_STRING(JSON_QUERY(json_raw,'\$.jsonPayload')),1,1500) json_payload,
  JSON_VALUE(json_raw,'\$.httpRequest.status') http_status,
  JSON_VALUE(json_raw,'\$.httpRequest.requestMethod') http_method,
  REGEXP_REPLACE(JSON_VALUE(json_raw,'\$.httpRequest.requestUrl'), r'\?.*\$','') http_url,
  JSON_VALUE(json_raw,'\$.httpRequest.latency') http_latency
FROM \`$BQP.logging_app.raw_logs\`
WHERE event_timestamp>='$START' AND event_timestamp<'$END'
  AND gcp_pj_id='$PROJECT' AND severity IN ('ERROR','CRITICAL','ALERT','EMERGENCY')
ORDER BY event_timestamp" > "$OUT/app.json"

# --- db: AlloyDB / Cloud SQL(gcp_pj_id 가 비어 있어 logName 으로 거른다)---
q "SELECT CAST(event_timestamp AS STRING) ts, severity, resource_type, service_name,
  JSON_VALUE(json_raw,'\$.resource.labels.instance_id') instance,
  JSON_VALUE(json_raw,'\$.resource.labels.database_id') database_id,
  SUBSTR(JSON_VALUE(json_raw,'\$.textPayload'),1,2000) text_payload,
  SUBSTR(TO_JSON_STRING(JSON_QUERY(json_raw,'\$.jsonPayload')),1,2000) json_payload
FROM \`$BQP.logging_db.raw_logs\`
WHERE event_timestamp>='$START' AND event_timestamp<'$END'
  AND (gcp_pj_id='$PROJECT' OR JSON_VALUE(json_raw,'\$.logName') LIKE 'projects/$PROJECT/logs/%')
  AND severity IN ('ERROR','CRITICAL','ALERT','EMERGENCY')
ORDER BY event_timestamp" > "$OUT/db.json"

# --- audit: Cloud Audit Logs（severity ERROR）---
q "SELECT CAST(event_timestamp AS STRING) ts, severity, resource_type, service_name,
  JSON_VALUE(json_raw,'\$.protopayload_auditlog.methodName') method,
  JSON_VALUE(json_raw,'\$.protopayload_auditlog.authenticationInfo.principalEmail') principal,
  JSON_VALUE(json_raw,'\$.protopayload_auditlog.status.code') status_code,
  SUBSTR(JSON_VALUE(json_raw,'\$.protopayload_auditlog.status.message'),1,600) status_message,
  SUBSTR(JSON_VALUE(json_raw,'\$.protopayload_auditlog.resourceName'),1,300) resource_name,
  SUBSTR(JSON_VALUE(json_raw,'\$.protopayload_auditlog.requestMetadata.callerSuppliedUserAgent'),1,120) user_agent
FROM \`$BQP.logging_audit.raw_logs\`
WHERE event_timestamp>='$START' AND event_timestamp<'$END'
  AND gcp_pj_id='$PROJECT' AND severity IN ('ERROR','CRITICAL','ALERT','EMERGENCY')
ORDER BY event_timestamp" > "$OUT/audit.json"

python3 - "$OUT" <<'PY' | tee -a "$OUT/counts.txt"
import json,sys,collections,os
out=sys.argv[1]
for name in ('app','db','audit'):
    p=os.path.join(out,name+'.json')
    try: d=json.load(open(p))
    except Exception as e: print(f"{name}: 읽기 실패 {e}"); continue
    key='service_name' if name!='db' else 'instance'
    c=collections.Counter((r.get(key) or r.get('job') or '-', r.get('severity')) for r in d)
    print(f"{name}: {len(d)} rows")
    for (k,s),n in c.most_common(15): print(f"   {n:6d}  {k}  {s}")
PY
echo "done -> $OUT"
