#!/usr/bin/env python3
"""rows.json 을 검증하고 고정 열 순서·고정 정렬 순서의 CSV(UTF-8 BOM)를 써낸다.
usage: write_csv.py <rows.json> <out.csv>
rows.json: templates/rows.example.json 과 같은 키를 가진 객체 배열(No 는 불필요·번호를 다시 매긴다).
"""
import json, sys, csv, re

COLS = ['No', '우선도', '고객 영향 유무', '발생 횟수', '에러 제목', '요약', '고객 영향 상세', '대상 리소스', '원인', '대책',
        '최초 발생일(JST)', '구분', '알림명(Cloud Monitoring 정책)', '비고/근거']
PRIO = {'상': 0, '중': 1, '하': 2}
KUBUN_PREFIX = ('A. ', 'B. ', 'C. ', 'S. ')  # S. = 알림 미정비 PJ 의 단순 ERROR 로그 집계

src, out = sys.argv[1], sys.argv[2]
rows = json.load(open(src, encoding='utf-8'))
errors = []
for i, r in enumerate(rows, 1):
    for k in COLS:
        if k == 'No': continue
        if k not in r: errors.append(f"row{i}: 열 '{k}' 이 없음")
    if r.get('우선도') not in PRIO: errors.append(f"row{i}: 우선도는 상/중/하 만 가능: {r.get('우선도')!r}")
    if r.get('고객 영향 유무') not in ('유', ''): errors.append(f"row{i}: 고객 영향 유무는 '유' 또는 빈 문자열: {r.get('고객 영향 유무')!r}")
    v = r.get('발생 횟수')
    if not (isinstance(v, int) or (isinstance(v, str) and v.isdigit())): errors.append(f"row{i}: 발생 횟수는 정수만 가능: {v!r}")
    if not re.fullmatch(r'\d{4}/\d{2}/\d{2}', str(r.get('최초 발생일(JST)', ''))): errors.append(f"row{i}: 최초 발생일은 YYYY/MM/DD: {r.get('최초 발생일(JST)')!r}")
    if not str(r.get('구분', '')).startswith(KUBUN_PREFIX): errors.append(f"row{i}: 구분은 'A. ' / 'B. ' / 'C. ' / 'S. ' 로 시작: {r.get('구분')!r}")
    for k in ('에러 제목', '요약', '원인', '대책', '대상 리소스'):
        if not str(r.get(k, '')).strip(): errors.append(f"row{i}: '{k}' 이 비어 있음")
if errors:
    print('검증 에러:'); [print('  -', e) for e in errors]; sys.exit(1)

rows.sort(key=lambda r: (0 if r['고객 영향 유무'] == '유' else 1, PRIO[r['우선도']], str(r['최초 발생일(JST)'])))
with open(out, 'w', newline='', encoding='utf-8-sig') as f:
    w = csv.writer(f, quoting=csv.QUOTE_ALL); w.writerow(COLS)
    for i, r in enumerate(rows, 1):
        w.writerow([i] + [str(r[k]) if k != '발생 횟수' else str(int(r[k])) for k in COLS[1:]])
k = lambda p: sum(1 for r in rows if str(r['구분']).startswith(p))
print(f"wrote {out}: {len(rows)} rows (A:{k('A. ')} / B:{k('B. ')} / C:{k('C. ')} / S:{k('S. ')}, 고객 영향 유: {sum(1 for r in rows if r['고객 영향 유무']=='유')})")
