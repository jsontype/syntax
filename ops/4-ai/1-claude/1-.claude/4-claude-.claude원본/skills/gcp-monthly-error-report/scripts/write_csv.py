#!/usr/bin/env python3
"""rows.json を検証し、固定列順・固定並び順の CSV（UTF-8 BOM）を書き出す。
usage: write_csv.py <rows.json> <out.csv>
rows.json: templates/rows.example.json と同じキーを持つオブジェクトの配列（No は不要・採番し直す）。
"""
import json, sys, csv, re

COLS = ['No', '優先度', '顧客影響有無', '発生回数', 'エラータイトル', '要約', '顧客影響詳細', '対象リソース', '原因', '対策',
        '初回発生日（JST）', '区分', 'アラート名（Cloud Monitoring ポリシー）', '備考/根拠']
PRIO = {'高': 0, '中': 1, '低': 2}
KUBUN_PREFIX = ('A. ', 'B. ', 'C. ', 'S. ')  # S. = アラート未整備 PJ の単純 ERROR ログ集計

src, out = sys.argv[1], sys.argv[2]
rows = json.load(open(src, encoding='utf-8'))
errors = []
for i, r in enumerate(rows, 1):
    for k in COLS:
        if k == 'No': continue
        if k not in r: errors.append(f"row{i}: 列 '{k}' が無い")
    if r.get('優先度') not in PRIO: errors.append(f"row{i}: 優先度は 高/中/低 のみ: {r.get('優先度')!r}")
    if r.get('顧客影響有無') not in ('有', ''): errors.append(f"row{i}: 顧客影響有無は '有' か空文字: {r.get('顧客影響有無')!r}")
    v = r.get('発生回数')
    if not (isinstance(v, int) or (isinstance(v, str) and v.isdigit())): errors.append(f"row{i}: 発生回数は整数のみ: {v!r}")
    if not re.fullmatch(r'\d{4}/\d{2}/\d{2}', str(r.get('初回発生日（JST）', ''))): errors.append(f"row{i}: 初回発生日は YYYY/MM/DD: {r.get('初回発生日（JST）')!r}")
    if not str(r.get('区分', '')).startswith(KUBUN_PREFIX): errors.append(f"row{i}: 区分は 'A. ' / 'B. ' / 'C. ' / 'S. ' で始める: {r.get('区分')!r}")
    for k in ('エラータイトル', '要約', '原因', '対策', '対象リソース'):
        if not str(r.get(k, '')).strip(): errors.append(f"row{i}: '{k}' が空")
if errors:
    print('検証エラー:'); [print('  -', e) for e in errors]; sys.exit(1)

rows.sort(key=lambda r: (0 if r['顧客影響有無'] == '有' else 1, PRIO[r['優先度']], str(r['初回発生日（JST）'])))
with open(out, 'w', newline='', encoding='utf-8-sig') as f:
    w = csv.writer(f, quoting=csv.QUOTE_ALL); w.writerow(COLS)
    for i, r in enumerate(rows, 1):
        w.writerow([i] + [str(r[k]) if k != '発生回数' else str(int(r[k])) for k in COLS[1:]])
k = lambda p: sum(1 for r in rows if str(r['区分']).startswith(p))
print(f"wrote {out}: {len(rows)} rows (A:{k('A. ')} / B:{k('B. ')} / C:{k('C. ')} / S:{k('S. ')}, 顧客影響有: {sum(1 for r in rows if r['顧客影響有無']=='有')})")
