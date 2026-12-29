#!/usr/bin/env python3
# BOESL "Job offer notice" Excel -> data/eps-issue.json
# BOESL ফাইল আপডেট করলেই (নতুন URL) পরের run-এ নতুন তথ্য আসবে।
import collections, hashlib, io, json, re, ssl, sys, urllib.request
from datetime import datetime, timezone

PAGE = 'https://boesl.gov.bd/pages/reports/69c65d08cfb39a5db518af82'
OUT = 'data/eps-issue.json'
UA = {'User-Agent': 'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 Chrome/120 Mobile Safari/537.36'}

def fetch(url, unverified=False):
    ctx = ssl._create_unverified_context() if unverified else None
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=60, context=ctx) as r:
        return r.read()

def main():
    # BOESL সাইটের certificate সমস্যার কারণে unverified (অ্যাপেও একই ব্যতিক্রম আছে)
    html = fetch(PAGE, unverified=True).decode('utf-8', 'ignore')
    m = re.findall(r'https?://[^"\' ]+\.xlsx', html)
    if not m:
        print('xlsx link not found on BOESL page'); return 1
    file_url = m[0]
    title_m = re.search(r'(Job offer notice[^<]*)', html)
    upd_m = re.search(r'([০-৯]{1,2} [^<]{0,30}২০২[০-৯] এ [০-৯:]+ [AP]M)', html)
    data = fetch(file_url)
    digest = hashlib.sha256(data).hexdigest()

    try:
        old = json.load(open(OUT, encoding='utf-8'))
        if old.get('file_sha256') == digest:
            print('unchanged'); return 0
    except Exception:
        old = None

    import openpyxl
    wb = openpyxl.load_workbook(io.BytesIO(data), read_only=True, data_only=True)
    ws = wb[wb.sheetnames[0]]
    rows = list(ws.iter_rows(values_only=True))
    hi = next(i for i, r in enumerate(rows)
              if r and 'Name of the Candidates' in [str(c) for c in r if c])
    people, batches = [], collections.OrderedDict()
    ccvi_notes = flight = scbt = 0
    for r in rows[hi + 1:]:
        if not isinstance(r[0], (int, float)) or not r[3]:
            continue
        def s(i):
            v = r[i] if i < len(r) else None
            return str(v).strip() if v not in (None, '') else ''
        note = ' · '.join(x for x in [s(7), s(8), s(15)] if x)
        if 'CCVI' in note.upper():
            ccvi_notes += 1
        if s(13):
            flight += 1
        if s(5) == 'SCBT':
            scbt += 1
        batch = s(6) or 'জানা নেই'
        batches[batch] = batches.get(batch, 0) + 1
        people.append([int(r[0]), s(3), s(2), s(4), batch, s(13), note])
    if len(people) < 100:
        print('suspiciously few rows:', len(people)); return 1

    out = {
        'title': (title_m.group(1).strip() if title_m else 'Job offer notice'),
        'source_page': PAGE,
        'source_updated': upd_m.group(1).strip() if upd_m else '',
        'fetched_at': datetime.now(timezone.utc).isoformat(),
        'file_sha256': digest,
        'total': len(people),
        'ccvi_notes': ccvi_notes,
        'flight_entry': flight,
        'scbt': scbt,
        'batches': [{'name': k, 'count': v} for k, v in batches.items()],
        'people': people,
    }
    with open(OUT, 'w', encoding='utf-8') as f:
        json.dump(out, f, ensure_ascii=False, separators=(',', ':'))
    print('updated:', len(people), 'ccvi_notes', ccvi_notes)
    return 0

if __name__ == '__main__':
    sys.exit(main())
