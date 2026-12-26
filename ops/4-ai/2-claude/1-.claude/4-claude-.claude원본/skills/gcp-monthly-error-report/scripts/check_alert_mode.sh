#!/usr/bin/env bash
# 対象 GCP がアラート単位で集計できるか判定し、policies.json / log_metrics.txt を保存する。
#   usage: check_alert_mode.sh <PROJECT_ID> <WORK_DIR>
#   出力: 最終行に MODE=alert または MODE=simple
#     alert  : ERROR ログ件数のアラートポリシー（ログベース指標 *_error_count か log_entry_count）が 1 つ以上ある
#     simple : 上記が無い → 単純な ERROR ログ集計（サービス × 正規化メッセージ）で CSV を作る
set -uo pipefail
PROJECT=${1:?PROJECT_ID}; WORK=${2:?WORK_DIR}
mkdir -p "$WORK"
gcloud alpha monitoring policies list --project="$PROJECT" --format=json > "$WORK/policies.json" 2>"$WORK/policies.err" || { echo "policies list 失敗: $(tail -1 "$WORK/policies.err")"; echo "MODE=simple"; exit 0; }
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
print(f"アラートポリシー総数: {len(pols)} / ERROR ログ件数系ポリシー: {len(log_pols)} / ログベース指標(*error_count): {len(err_metrics)}")
for n in log_pols[:20]: print("  -",n)
print("MODE=alert" if log_pols else "MODE=simple")
PY
