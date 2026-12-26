#!/usr/bin/env python3
"""Cloud Monitoring の各アラートポリシー条件を対象月の時系列に当て直し、発報区間（推定）を数える。
Cloud Monitoring には発報履歴を返す API が無いための代替。結果は「推定」として扱う。
usage: eval_alert_policies.py <PROJECT_ID> <YYYYMM> <policies.json> <out.json>
  policies.json は `gcloud alpha monitoring policies list --project=<PJ> --format=json` の出力。
"""
import json, sys, subprocess, urllib.request, urllib.parse, collections
from datetime import datetime, timezone, timedelta

PROJECT, YM, POL, OUT = sys.argv[1:5]
JST = timezone(timedelta(hours=9))
y, m = int(YM[:4]), int(YM[4:6])
start = datetime(y, m, 1, tzinfo=JST); end = datetime(y + (m == 12), 1 if m == 12 else m + 1, 1, tzinfo=JST)
START = start.astimezone(timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ'); END = end.astimezone(timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ')
TOKEN = subprocess.check_output(['gcloud', 'auth', 'print-access-token'], text=True).strip()


def fetch(filt, agg):
    out, token = [], None
    while True:
        q = {'filter': filt, 'interval.startTime': START, 'interval.endTime': END, 'pageSize': '100000'}
        if agg:
            q['aggregation.alignmentPeriod'] = agg.get('alignmentPeriod', '300s')
            q['aggregation.perSeriesAligner'] = agg.get('perSeriesAligner', 'ALIGN_NONE')
            if agg.get('crossSeriesReducer'): q['aggregation.crossSeriesReducer'] = agg['crossSeriesReducer']
            if agg.get('groupByFields'): q['aggregation.groupByFields'] = agg['groupByFields']
        if token: q['pageToken'] = token
        url = f'https://monitoring.googleapis.com/v3/projects/{PROJECT}/timeSeries?' + urllib.parse.urlencode(q, doseq=True)
        req = urllib.request.Request(url, headers={'Authorization': 'Bearer ' + TOKEN})
        try:
            j = json.load(urllib.request.urlopen(req))
        except urllib.error.HTTPError as e:
            return None, e.read().decode()[:300]
        out += j.get('timeSeries', []); token = j.get('nextPageToken')
        if not token: break
    return out, None


def val(p):
    v = p['value']
    for k in ('int64Value', 'doubleValue'):
        if k in v: return float(v[k])
    if 'boolValue' in v: return 1.0 if v['boolValue'] else 0.0
    return None


def points(ts_list):
    pts = collections.defaultdict(list)
    for s in ts_list or []:
        for p in s['points']:
            v = val(p)
            if v is not None: pts[p['interval']['endTime']].append(v)
    return pts


results = []
for pol in json.load(open(POL)):
    for c in pol.get('conditions', []):
        ct = c.get('conditionThreshold')
        row = {'policy': pol.get('displayName'), 'condition': c.get('displayName'), 'enabled': pol.get('enabled')}
        if not ct:
            row.update(status='unsupported(' + ','.join(k for k in c if k.startswith('condition')) + ')', incidents=0, days={}); results.append(row); continue
        agg = (ct.get('aggregations') or [{}])[0]
        if agg.get('perSeriesAligner') == 'ALIGN_COUNT' and 'log_entry_count' in ct['filter']:
            row['warning'] = 'ALIGN_COUNT はデータ点数を数えるためログ件数を反映しない（reference.md §2 注意）。ALIGN_SUM 値も参考に出す'
            ts_sum, _ = fetch(ct['filter'], {**agg, 'perSeriesAligner': 'ALIGN_SUM'})
            row['align_sum_max'] = max([v for vs in points(ts_sum).values() for v in vs], default=0)
        ts, err = fetch(ct['filter'], agg)
        if err:
            row.update(status='ERR ' + err, incidents=0, days={}); results.append(row); continue
        pts = points(ts); den = None
        if ct.get('denominatorFilter'):
            dts, _ = fetch(ct['denominatorFilter'], (ct.get('denominatorAggregations') or [agg])[0]); den = points(dts)
        thr = float(ct.get('thresholdValue', 0)); cmp = ct.get('comparison', 'COMPARISON_GT')
        dur = int(ct.get('duration', '0s').rstrip('s')); align = int(agg.get('alignmentPeriod', '300s').rstrip('s'))
        need = max(1, dur // align) if dur else 1
        breach = []
        for t in sorted(pts):
            vs = pts[t]; v = max(vs) if cmp == 'COMPARISON_GT' else min(vs)
            if den is not None:
                dv = sum(den.get(t, [0])); v = (sum(vs) / dv) if dv else 0
            breach.append((t, (v > thr) if cmp == 'COMPARISON_GT' else (v < thr), v))
        incidents, run = [], []
        for t, ok, v in breach:
            if ok: run.append((t, v))
            else:
                if len(run) >= need: incidents.append(run)
                run = []
        if len(run) >= need: incidents.append(run)
        days = collections.Counter(datetime.fromisoformat(r[0][0].replace('Z', '+00:00')).astimezone(JST).strftime('%m-%d') for r in incidents)
        row.update(status='ok', incidents=len(incidents), days=dict(sorted(days.items())), points=len(breach),
                   max_value=max([b[2] for b in breach], default=0), threshold=thr, comparison=cmp,
                   incident_starts=[datetime.fromisoformat(r[0][0].replace('Z', '+00:00')).astimezone(JST).strftime('%m-%d %H:%M') for r in incidents][:30])
        results.append(row)

json.dump(results, open(OUT, 'w'), ensure_ascii=False, indent=1)
print(f"{'policy':90s} | incidents | days")
for r in sorted(results, key=lambda r: -r.get('incidents', 0)):
    if r.get('incidents') or r['status'] != 'ok' or r.get('warning'):
        print(f"{(r['policy'] or '')[:90]:90s} | {r.get('incidents',0):9d} | {r.get('days') or r['status']}")
        if r.get('warning'): print(f"    !! {r['warning']} / ALIGN_SUM 最大値={r.get('align_sum_max')}")
print(f"-> {OUT}  (条件 {len(results)} 件、発報推定あり {sum(1 for r in results if r.get('incidents'))} 件)")
