#!/usr/bin/env python3
"""fetch_bq_errors.sh 의 출력(app.json / db.json / audit.json)을 정규화해 그룹화하고
groups.md(Claude 가 읽는 요약)와 groups.json 을 써낸다.
usage: group_errors.py <WORK_DIR> [--top N]
"""
import json, re, sys, os, collections
from datetime import datetime, timezone, timedelta

JST = timezone(timedelta(hours=9))
work = sys.argv[1]
top = int(sys.argv[sys.argv.index('--top') + 1]) if '--top' in sys.argv else 40


def jst(ts):
    ts = ts.replace(' ', 'T').replace('Z', '+00:00')
    ts = re.sub(r'\+00$', '+00:00', ts)
    return datetime.fromisoformat(ts).astimezone(JST)


def norm(s):
    s = s or ''
    s = s.split('\n')[0]
    s = re.sub(r'[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}', '<UUID>', s)
    s = re.sub(r'\b[0-9A-HJKMNP-TV-Z]{26}\b', '<ULID>', s)
    s = re.sub(r'\d{4}-\d{2}-\d{2}[T ]\d{2}:\d{2}:\d{2}\S*', '<TS>', s)
    s = re.sub(r'\d+\.\d+s\b', '<T>s', s)
    s = re.sub(r'\d+', '<N>', s)
    return s[:200]


def load(name):
    p = os.path.join(work, name + '.json')
    if not os.path.exists(p):
        return []
    try:
        return json.load(open(p))
    except Exception as e:
        print(f'!! {name}.json 읽기 실패: {e}', file=sys.stderr)
        return []


def app_message(r):
    """Cloud Run 행 → (kind, message, detail)"""
    if r.get('http_status'):
        return 'requests', f"HTTP {r['http_status']} {r.get('http_method','')} {r.get('http_url','')}", f"latency={r.get('http_latency')}"
    tp = r.get('text_payload')
    if tp:
        return (r.get('log_id') or 'text'), tp, ''
    jp = r.get('json_payload')
    # fetch_bq_errors.sh 가 개별로 뽑아낸 jsonPayload 필드를 우선한다(json_payload 는 잘려 있어 JSON 으로서 깨져 있을 수 있다)
    msg = r.get('jp_message') or r.get('jp_msg') or r.get('jp_error') or ''
    exc = r.get('jp_exception') or ''
    tail = (r.get('jp_stdout_tail') or '') + '\n' + (r.get('jp_stderr_tail') or '')
    if not msg and jp and jp != 'null':
        try:
            j = json.loads(jp)
            msg = j.get('message') or j.get('msg') or j.get('error') or ''
            exc = exc or j.get('exception') or ''
            tail = tail or (j.get('stdout_tail') or '')
        except Exception:
            m = re.search(r'"(?:message|msg|error)":"((?:[^"\\]|\\.)*)"', jp)
            msg = m.group(1) if m else jp[:300]
    if not isinstance(msg, str):
        msg = json.dumps(msg, ensure_ascii=False)
    if not msg and (jp in (None, 'null')):
        return 'unknown', '', ''
    last = ''
    if isinstance(exc, str) and exc.strip():
        lines = [l for l in exc.split('\n') if l.strip()]
        last = lines[-1][:200] if lines else ''
    extra = ''
    m = re.findall(r'\[error\] ([^\n]*)', tail or '')
    if m: extra = m[0][:120]
    if r.get('jp_logger'): extra = (extra + ' | ' if extra else '') + f"logger={r['jp_logger']}"
    detail = ' | '.join(x for x in (last, extra) if x)
    return 'json', msg, detail


def db_message(r):
    tp = r.get('text_payload') or ''
    m = re.search(r'(ERROR|FATAL|PANIC|ALERT):\s+(.*)', tp)
    if m:
        body = m.group(2)
        body = re.sub(r'^\[[a-z_.]+:\d+\]\s+', '', body)  # [nbtinsert.c:123]
        db = re.search(r'db=([\w-]+)', tp); user = re.search(r'user=([\w-]+)', tp)
        return 'error', body, f"db={db.group(1) if db else '-'} user={user.group(1) if user else '-'}"
    if 'STATEMENT:' in tp or 'DETAIL:' in tp or 'HINT:' in tp:
        return 'aux', '(STATEMENT/DETAIL 부속 행)', ''
    return 'other', tp[:200], ''


def audit_message(r):
    return 'audit', f"{r.get('method')} | {r.get('principal') or '(no principal)'} | {r.get('status_message') or ''}", f"code={r.get('status_code')} ua={(r.get('user_agent') or '')[:40]}"


groups = collections.OrderedDict()


def add(src, target, kind, msg, detail, r, raw):
    key = (src, target or '-', kind, norm(msg))
    g = groups.setdefault(key, {'src': src, 'target': target or '-', 'kind': kind, 'pattern': norm(msg),
                               'count': 0, 'days': collections.Counter(), 'first': None, 'last': None,
                               'sample': None, 'sample_detail': None, 'sample_ts': None, 'details': collections.Counter()})
    t = jst(r['ts']); d = t.strftime('%m-%d')
    g['count'] += 1; g['days'][d] += 1
    g['first'] = min(g['first'] or t, t); g['last'] = max(g['last'] or t, t)
    if detail: g['details'][detail[:120]] += 1
    if g['sample'] is None:
        g['sample'] = (msg or '')[:700]; g['sample_detail'] = detail[:300]; g['sample_ts'] = t.strftime('%Y-%m-%d %H:%M JST')
        g['sample_raw'] = raw


for r in load('app'):
    kind, msg, detail = app_message(r)
    target = r.get('service_name') or r.get('job') or '-'
    add('app', target, kind, msg, detail, r, {k: (v[:400] if isinstance(v, str) else v) for k, v in r.items()})
for r in load('db'):
    kind, msg, detail = db_message(r)
    add('db', r.get('instance') or r.get('service_name'), kind, msg, detail, r, {'text_payload': (r.get('text_payload') or '')[:400]})
for r in load('audit'):
    kind, msg, detail = audit_message(r)
    add('audit', f"{r.get('resource_type')}/{r.get('service_name')}", kind, msg, detail, r, {k: r.get(k) for k in ('method', 'principal', 'status_code', 'status_message', 'resource_name', 'user_agent')})

# ---- 출력 ----
out_json = []
for key, g in groups.items():
    out_json.append({**{k: v for k, v in g.items() if k not in ('days', 'details', 'first', 'last', 'sample_raw')},
                     'days': dict(sorted(g['days'].items())), 'first': g['first'].strftime('%Y/%m/%d'), 'last': g['last'].strftime('%Y/%m/%d'),
                     'day_count': len(g['days']), 'top_details': g['details'].most_common(3), 'sample_raw': g.get('sample_raw')})
out_json.sort(key=lambda x: (x['src'], x['target'], -x['count']))
json.dump(out_json, open(os.path.join(work, 'groups.json'), 'w'), ensure_ascii=False, indent=1)

lines = [f"# 에러 그룹 목록({work})", '']
for src, title in (('app', 'A. Cloud Run(알림: ERROR logs count high / 5xx rate)'), ('db', 'B. AlloyDB / Cloud SQL(알림: ERROR logs count high >10/5min)'), ('audit', 'C. 감사 로그(알림 대상 외·참고)')):
    rows = [g for g in out_json if g['src'] == src]
    total = sum(g['count'] for g in rows)
    lines += [f"## {title}  합계 {total} 건 / {len(rows)} 그룹", '']
    by_target = collections.defaultdict(list)
    for g in rows: by_target[g['target']].append(g)
    for target, gs in sorted(by_target.items(), key=lambda kv: -sum(g['count'] for g in kv[1])):
        lines += [f"### {target}  ({sum(g['count'] for g in gs)} 건)", '']
        # 일별 합계
        dd = collections.Counter()
        for g in gs:
            for d, n in g['days'].items(): dd[d] += n
        lines += ['일별 합계: ' + ', '.join(f"{d}:{n}" for d, n in sorted(dd.items())), '']
        for g in gs[:top]:
            if g['kind'] == 'aux': 
                lines += [f"- ({g['count']} 건) {g['pattern']}", '']; continue
            lines += [f"- **{g['count']} 건 / {g['day_count']} 일**  [{g['kind']}]  최초 {g['first']} ~ 최종 {g['last']}",
                      f"  - 패턴: `{g['pattern']}`",
                      f"  - 일별: {g['days']}"]
            if g['top_details']: lines += ["  - 부속 정보: " + ' ; '.join(f"{d} ({n})" for d, n in g['top_details'])]
            lines += [f"  - 샘플({g['sample_ts']}): " + (g['sample'] or '').replace('\n', ' ⏎ ')[:500], '']
lines += ['', '---', '정규화 규칙: UUID→<UUID>, ULID→<ULID>, 타임스탬프→<TS>, 초→<T>s, 숫자→<N>. 동일 원인 판정은 여기서부터 시작한다.']
open(os.path.join(work, 'groups.md'), 'w').write('\n'.join(lines))
print(f"groups: {len(out_json)}  -> {os.path.join(work, 'groups.md')}")
for src in ('app', 'db', 'audit'):
    print(f"  {src}: {sum(g['count'] for g in out_json if g['src']==src)} rows / {sum(1 for g in out_json if g['src']==src)} groups")
