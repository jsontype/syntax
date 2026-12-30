#!/usr/bin/env bash
# 대상 GCP 를 알림 단위로 집계할 수 있는지 판정하고 policies.json / log_metrics.txt 를 저장한다.
#   usage: check_alert_mode.sh <PROJECT_ID> <WORK_DIR>
#   출력: 마지막 줄에 MODE=alert 또는 MODE=simple
#     alert  : ERROR 로그 건수의 알림 정책(로그 기반 지표 *_error_count 나 log_entry_count)이 1개 이상 있음
#     simple : 위 항목이 없음 → 단순한 ERROR 로그 집계(서비스 × 정규화 메시지)로 CSV 를 만든다
set -uo pipefail
PROJECT=${1:?PROJECT_ID}; WORK=${2:?WORK_DIR}
mkdir -p "$WORK"
gcloud alpha monitoring policies list --project="$PROJECT" --format=json > "$WORK/policies.json" 2>"$WORK/policies.err" || { echo "policies list 실패: $(tail -1 "$WORK/policies.err")"; echo "MODE=simple"; exit 0; }
gcloud logging metrics list --project="$PROJECT" --format="table(name,filter)" > "$WORK/log_metrics.txt" 2>/dev/null || true
python3 - "$WORK/policies.json" "$WORK/log_metrics.txt" <<'PY'
import json,sys,re
pols=json.load(open(sys.argv[1]))
metrics=open(sys.argv[2]).read() if len(sys.argv)>2 else ''
log_pols=[]
for p in pols:
    for c in p.get('conditions',[]):
        f=(c.get('conditionThreshold') or {}).get('filter','') + json.dumps(c.get('conditionMatchedLog') or {})
        if 'logging.googleapis.com/user/' in f or 'logging.googleapis.com/log_entry_count' in f or c.get('conditionMatchedLog'):
            log_pols.append(p.get('displayName'))
err_metrics=re.findall(r'^(\S*error_count\S*)',metrics,re.M)
print(f"알림 정책 총수: {len(pols)} / ERROR 로그 건수 계열 정책: {len(log_pols)} / 로그 기반 지표(*error_count): {len(err_metrics)}")
for n in log_pols[:20]: print("  -",n)
print("MODE=alert" if log_pols else "MODE=simple")
PY
