#!/usr/bin/env python3
# BOESL "Job offer notice" Excel -> data/eps-issue.json
# BOESL ফাইল আপডেট করলেই (নতুন URL) পরের run-এ নতুন তথ্য আসবে।
#
# নিরাপত্তা নিয়ম (2026-12-31):
# - আগের eps-issue.json-এর সব সাজানো ঘর (flight_batches, people_fields,
#   flight_batches_note, summary_batches, next_issue, issue_round ইত্যাদি)
#   সংরক্ষণ করা হয়; Excel থেকে শুধু Job Offer অংশ হালনাগাদ হয়।
# - people সারিতে ৮টি ঘর থাকে, শেষটি ref_sn (Excel-এর ২য় কলাম)।
# - প্রশিক্ষণ অথবা ফ্লাইট তালিকায় থাকলেই ইস্যু নিশ্চিত — তবে পরিচয় মেলানো
#   হয় রেফারেন্স/সিরিয়াল দিয়ে, নাম-মাত্র নয়। জন্ম তারিখ না থাকলেই
#   কাউকে অপেক্ষমাণ রাখা হয় না, যদি রেফারেন্সের শৃঙ্খলে একক প্রার্থী মেলে।
import collections, hashlib, io, json, re, ssl, subprocess, sys, time
import urllib.error, urllib.request
from datetime import datetime, timezone

PAGE = 'https://boesl.gov.bd/pages/reports/69c65d08cfb39a5db518af82'
OUT = 'data/eps-issue.json'
ROSTER = 'data/eps-roster.json'
UA = {'User-Agent': 'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 Chrome/120 Mobile Safari/537.36',
      'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
      'Accept-Language': 'bn-BD,bn;q=0.9,en;q=0.8'}
PEOPLE_FIELDS = ['serial', 'name', 'job_offer_ref', 'dob_day_month',
                 'batch', 'entry', 'note', 'ref_sn', 'scbt']


def fetch(url, unverified=False, attempts=5, timeout=30):
    # BOESL সাইট GitHub সার্ভার থেকে মাঝে মাঝে timeout করে (run #9, #10, #12, #14
    # ফেলের কারণ) — একবার ফেল মানেই পুরো আপডেট ফেল নয়, বারবার চেষ্টা হয়।
    ctx = ssl._create_unverified_context() if unverified else None
    last = None
    for i in range(attempts):
        try:
            req = urllib.request.Request(url, headers=UA)
            with urllib.request.urlopen(req, timeout=timeout, context=ctx) as r:
                return r.read()
        except (urllib.error.URLError, TimeoutError, ConnectionError,
                ssl.SSLError, OSError) as e:
            last = e
            print(f'fetch attempt {i + 1}/{attempts} failed: {e}', flush=True)
            if i + 1 < attempts:
                time.sleep(min(5 * (2 ** i), 40))
    raise last


def main():
    # BOESL সাইটের certificate সমস্যার কারণে unverified (অ্যাপেও একই ব্যতিক্রম আছে)
    # BOESL-এ পৌঁছানো না গেলে পুরনো ডাটা অক্ষত থাকে, workflow লাল হয় না;
    # পরের scheduled run (৩০ মিনিট পর) আবার চেষ্টা করে। Excel-এর ফরম্যাট
    # বদলে গেলে (parse ফেল) তখনই শুধু workflow ফেল করে, যাতে চোখে পড়ে।
    html = m = None
    for attempt in range(3):
        try:
            html = fetch(PAGE, unverified=True, attempts=4).decode('utf-8', 'ignore')
        except Exception as e:
            print(f'::warning::BOESL page unreachable after retries ({e}); '
                  'keeping existing EPS data, next run will retry')
            return 0
        m = re.findall(r'https?://[^"\' ]+\.xlsx', html)
        if m:
            break
        print(f'xlsx link not found on BOESL page (try {attempt + 1}/3)', flush=True)
        if attempt < 2:
            time.sleep(15)
    if not m:
        print('::warning::xlsx link not found on BOESL page after retries; '
              'keeping existing EPS data, next run will retry')
        return 0
    file_url = m[0]
    title_m = re.search(r'(Job offer notice[^<]*)', html)
    upd_m = re.search(r'([০-৯]{1,2} [^<]{0,30}২০২[০-৯] এ [০-৯:]+ [AP]M)', html)
    try:
        data = fetch(file_url, attempts=5, timeout=60)
    except Exception as e:
        print(f'::warning::BOESL Excel download failed after retries ({e}); '
              'keeping existing EPS data, next run will retry')
        return 0
    if not data.startswith(b'PK'):
        print('::warning::BOESL Excel download is not an xlsx file '
              f'({len(data)} bytes); keeping existing EPS data, next run will retry')
        return 0
    digest = hashlib.sha256(data).hexdigest()

    try:
        old = json.load(open(OUT, encoding='utf-8'))
        if old.get('file_sha256') == digest:
            print('unchanged'); return 0
    except Exception:
        old = None

    try:
        import openpyxl
    except ImportError:
        # workflow-এ openpyxl না থাকলেও নিজে বসিয়ে নেয় (2026-12-31 ফেলের কারণ)
        subprocess.check_call([sys.executable, '-m', 'pip', 'install',
                               '--quiet', 'openpyxl'])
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
        # Excel কলাম: 0=serial, 1=ref_sn, 2=job_offer_ref, 3=name, 4=dob,
        # 6=training batch, 13=flight/entry
        ref_sn = int(r[1]) if isinstance(r[1], (int, float)) else 0
        # ৯ম ঘর scbt: Excel-এর 'Signature of Labour Contract' কলামে
        # SCBT লেখা থাকলে 1 — SCBT/Others আলাদা হিসাবের ভিত্তি।
        people.append([int(r[0]), re.sub(r'\s+', ' ', s(3)), s(2), s(4), batch, s(13), note, ref_sn,
                       1 if s(5) == 'SCBT' else 0])
    if len(people) < 100:
        print('suspiciously few rows:', len(people)); return 1
    # হাতে বসানো flight/entry তথ্য (Excel-এর কলামে নেই) পুরনো ফাইল থেকে
    # ref_sn মিলিয়ে সংরক্ষণ — নতুন Excel-এ entry ফাঁকা থাকলে মুছবে না।
    if isinstance(old, dict):
        old_entry = {p[7]: p[5] for p in old.get('people', [])
                     if len(p) > 7 and p[7] and len(p) > 5 and p[5]}
        for p in people:
            if not p[5] and p[7] in old_entry:
                p[5] = old_entry[p[7]]

    # আগের ফাইলের সব সাজানো ঘর রেখে শুধু Excel-অংশ বদলানো হয় —
    # flight_batches / summary_batches / next_issue / issue_round /
    # flight_batches_note কখনো মুছে যায় না।
    out = dict(old) if isinstance(old, dict) else {}
    out.update({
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
        'people_fields': PEOPLE_FIELDS,
    })
    out.setdefault('flight_batches', [])
    # রোস্টার + ফ্লাইট/প্রশিক্ষণ লিঙ্ক হালনাগাদ (flight_batches দুই ফাইলেই এক)
    update_roster(people, out['flight_batches'], out.get('source_updated', ''))
    try:
        _ros = json.load(open(ROSTER, encoding='utf-8'))
        if _ros.get('summary_batches'):
            out['summary_batches'] = _ros['summary_batches']
        if _ros.get('flight_batches'):
            out['flight_batches'] = _ros['flight_batches']
        if _ros.get('issue_round'):
            out['issue_round'] = _ros['issue_round']
    except Exception:
        pass
    with open(OUT, 'w', encoding='utf-8') as f:
        json.dump(out, f, ensure_ascii=False, separators=(',', ':'))
    print('updated:', len(people), 'ccvi_notes', ccvi_notes)
    return 0


# --- রোস্টার হালনাগাদ ---
# status: 0=অপেক্ষমাণ, 1=সম্ভাব্য, 2=নিশ্চিত, 3=১৩তম, 4=ইস্যু+কনফিউশন নোট (কখনো ছোঁয়া হয় না)
def _norm(name):
    return re.sub(r'\s+', ' ', str(name or '').strip().upper())


def _clean(name):
    return _norm(re.sub(r'\s*\([^)]*\)\s*', ' ', str(name or '')))


def update_roster(people_jo, flight_batches, source_updated=''):
    try:
        roster = json.load(open(ROSTER, encoding='utf-8'))
    except Exception:
        return 0
    people = roster['people']
    before_confirmed = sum(1 for p in people if p[4] == 2) + len({p[10] for p in people if p[4] == 4 and len(p) > 10})
    before_possible = sum(1 for p in people if p[4] == 1)

    by_sec_serial, by_roster_ref, by_job_ref, by_ref_sn = {}, {}, {}, {}
    by_name_dm = collections.defaultdict(list)
    for p in people:
        if p[0] == 'batch13':
            continue
        by_sec_serial[(p[0], p[1])] = p
        if p[6]:
            by_roster_ref[p[6]] = p
        if len(p) > 8 and p[8]:
            by_job_ref[p[8]] = p
        if len(p) > 10 and p[10]:
            by_ref_sn[p[10]] = p
        by_name_dm[(_norm(p[2]), p[3])].append(p)

    job_by_ref_sn = {p[7]: p for p in people_jo if len(p) > 7 and p[7]}
    changed = 0

    def confirm(p, job=None):
        nonlocal changed
        if p[0] == 'batch13' or p[4] in (2, 4):
            return False
        p[4] = 2
        changed += 1
        if job is not None:
            while len(p) < 11:
                p.append('' if len(p) == 8 else 0)
            if not p[8]:
                p[8] = job[2]
            if not p[9]:
                p[9] = job[0]
            if not p[10]:
                p[10] = job[7]
            if p[8]:
                by_job_ref[p[8]] = p
            if p[10]:
                by_ref_sn[p[10]] = p
        return True

    def mark_possible(p):
        nonlocal changed
        if p[0] != 'batch13' and p[4] == 0:
            p[4] = 1
            changed += 1

    def link_flight(fp, p):
        fp['roster_section'] = p[0]
        fp['roster_serial'] = p[1]
        fp['roster_ref'] = p[6]
        note = fp.get('note') or ''
        if 'মিল পাওয়া যায়নি' in note or 'একাধিক' in note:
            fp['note'] = 'রোস্টারে নিশ্চিত ইস্যু (ফ্লাইট/প্রশিক্ষণ তালিকা)'

    # ১) প্রশিক্ষণ/ফ্লাইট তালিকা: রেফারেন্স/সিরিয়াল মিললেই নিশ্চিত।
    for batch in flight_batches or []:
        # পুরনো ব্যাচের অস্পষ্ট মিল হাতে যাচাই হয়ে গেছে (সম্ভাব্য ০,
        # 2026-12-31) — অটো-রান সেটা আবার 'সম্ভাব্য' করবে না।
        _bdates = [str(batch.get(k) or '') for k in
                   ('training_start', 'flight', 'date')]
        _recent_batch = any(d >= '2026-12-01' for d in _bdates if len(d) >= 10)
        for fp in batch.get('people', []):
            p = None
            if fp.get('roster_ref'):
                p = by_roster_ref.get(fp['roster_ref'])
            if p is None and fp.get('roster_section') and fp.get('roster_serial'):
                p = by_sec_serial.get((fp['roster_section'], fp['roster_serial']))
            if p is None and fp.get('ref_sn'):
                p = by_ref_sn.get(fp['ref_sn'])
            if p is None and fp.get('job_offer_ref'):
                p = by_job_ref.get(fp['job_offer_ref'])
            job = job_by_ref_sn.get(fp.get('ref_sn'))
            # বাতিল/অসম্পূর্ণ প্রশিক্ষণ: তালিকায় নাম থাকলেও ইস্যু নিশ্চিত
            # নয় (যেমন CCVI Cancel / Not completed training নোট)।
            _job_text = ((job[4] + ' ' + job[6]).lower() if job else '')
            if ('cancel' in _job_text or 'not completed' in _job_text
                    or 'rejected' in _job_text):
                continue
            if p is not None:
                confirm(p, job)
                # রি-ইস্যুর পুরনো রেফারেন্সের এন্ট্রিকে কার্ডে লিংক করা
                # হয় না — নাহলে সর্বশেষ প্রশিক্ষণের বদলে পুরনোটা দেখাবে।
                if not p[10] or fp.get('ref_sn') == p[10]:
                    link_flight(fp, p)
                continue
            # রেফারেন্সের শৃঙ্খল: ফ্লাইট/প্রশিক্ষণ ref -> Job Offer সারি ->
            # নাম+জন্ম দিন-মাসে রোস্টারে একক প্রার্থী। জন্ম তারিখ ফ্লাইট
            # তালিকায় না থাকলেও (বা সাল ঢাকা থাকলেও) নিশ্চিত করা হয়;
            # পূর্ণ জন্ম তারিখ থাকলে সালের অমিল হলে করা হয় না।
            if job is None:
                continue
            dm = job[3][3:5] + '-' + job[3][:2] if len(job[3]) >= 5 else ''
            cand = by_name_dm.get((_clean(fp.get('name')), dm), [])
            if len(cand) == 1:
                dob = fp.get('dob') or ''
                if re.fullmatch(r'\d{4}-\d{2}-\d{2}', dob) and cand[0][7] != dob:
                    continue
                confirm(cand[0], job)
                link_flight(fp, cand[0])
            elif len(cand) > 1 and _recent_batch:
                for c in cand:
                    mark_possible(c)

    # ২) নতুন Job Offer ব্যাচ: নাম+জন্ম দিন-মাসে একক মিল হলে নিশ্চিত
    #    (০১-০১ জন্মদিন দুর্বল প্রমাণ — শুধু সম্ভাব্য; ফ্লাইট/প্রশিক্ষণ
    #    তালিকায় এলে উপরের নিয়মে নিশ্চিত হবে)।
    months = {m: i + 1 for i, m in enumerate(
        ['January', 'February', 'March', 'April', 'May', 'June', 'July',
         'August', 'September', 'October', 'November', 'December'])}
    for job in people_jo:
        batch = job[4]
        m = re.search(r'(January|February|March|April|May|June|July|August|'
                      r'September|October|November|December),?\s*(20\d\d)', batch)
        recent = ('পরবর্তীতে' in batch) or (
            m and (int(m.group(2)), months[m.group(1)]) >= (2026, 12))
        if not recent:
            continue
        # রেফারেন্সে আগেই চেনা থাকলে নিশ্চিত (নাম-মাত্র নয়)
        p = by_ref_sn.get(job[7]) or by_job_ref.get(job[2])
        if p is not None:
            confirm(p, job)
            continue
        dm = job[3][3:5] + '-' + job[3][:2] if len(job[3]) >= 5 else ''
        cand = by_name_dm.get((_norm(job[1]), dm), [])
        if len(cand) == 1 and dm != '01-01':
            confirm(cand[0], job)
        elif cand:
            for c in cand:
                mark_possible(c)

    # SCBT / Others / রি-এন্ট্রি — আলাদা হিসাব (মালিকের নির্দেশ
    # 2027-01-01): মূল রোস্টারে নাম নেই, কিন্তু BOESL Job Offer
    # Excel-এর প্রশিক্ষণ ব্যাচে আছেন। মূল রোস্টারের মোট/ইস্যু/বাকি
    # হিসাবে যোগ হয় না; রাউন্ড তালিকায় আলাদা ক্যাটাগরি হিসেবে
    # যোগ হয়ে রাউন্ডের মোট অফিসিয়াল সংখ্যার সঙ্গে মেলে
    # (২০২৬ ৫ম রাউন্ড: রোস্টার ২৪৩ + SCBT ৪ + Others ৩ = ২৫০)।
    # Excel-এ SCBT চিহ্ন থাকলে SCBT, না থাকলে Others/রি-এন্ট্রি।
    # নাম+জন্ম দিন-মাসে রোস্টারে মিল থাকলে আলাদা ধরা হয় না —
    # তিনি রোস্টারেরই প্রার্থী, নাম-মাত্র মিলে সিদ্ধান্ত নয়।
    if any(len(j) > 8 for j in people_jo):
        _issued_refs = {p[10] for p in people if p[4] in (2, 4)
                        and len(p) > 10 and p[10]}
        _issued_jobrefs = {p[8] for p in people if p[4] in (2, 4)
                           and len(p) > 8 and p[8]}
        _roster_name_dm = {(_norm(p[2]), p[3]) for p in people
                           if p[0] != 'batch13'}
        _months = {m: i + 1 for i, m in enumerate(
            ['January', 'February', 'March', 'April', 'May', 'June',
             'July', 'August', 'September', 'October', 'November',
             'December'])}
        _extra = []
        for job in people_jo:
            m = re.search(r'(\d+)(?:st|nd|rd|th)?\s+'
                          r'(January|February|March|April|May|June|July|'
                          r'August|September|October|November|December),?\s*(20\d\d)',
                          job[4])
            if not m:
                continue
            bdate = (int(m.group(3)), _months[m.group(2)], int(m.group(1)))
            if bdate < (2026, 12, 14):
                continue
            if job[7] in _issued_refs or (job[2] and job[2] in _issued_jobrefs):
                continue
            dm = job[3][3:5] + '-' + job[3][:2] if len(job[3]) >= 5 else ''
            if (_norm(job[1]), dm) in _roster_name_dm:
                continue
            is_scbt = len(job) > 8 and job[8] == 1
            sec = 'scbt' if is_scbt else 'others'
            label = 'SCBT' if is_scbt else 'Others / রি-এন্ট্রি'
            _extra.append((bdate, job[7], [
                sec, 0, job[1], dm, 2, '', '', job[3], job[2], job[0],
                job[7],
                f'{label} — মূল রোস্টারের বাইরে আলাদা হিসাব; '
                f'প্রশিক্ষণ ব্যাচ: {job[4]}; ইস্যু হয়েছে।']))
        _extra.sort(key=lambda x: (x[0], x[1]))
        _sc = sum(1 for _, _, r in _extra if r[0] == 'scbt')
        _ot = len(_extra) - _sc
        roster['scbt_others'] = {
            'note': ('মূল রোস্টারের বাইরে আলাদা হিসাব — মোট রোস্টার/'
                     'ইস্যু/বাকি হিসাবে যোগ হয় না। BOESL Job Offer '
                     f'Excel অনুযায়ী SCBT {_sc} জন ও Others/রি-এন্ট্রি '
                     f'{_ot} জন (১৪ ডিসেম্বর ২০২৬ থেকে প্রশিক্ষণ ব্যাচ); '
                     'রাউন্ড তালিকায় আলাদা ক্যাটাগরি হিসেবে যোগ হয়।'),
            'source': ('BOESL ওয়েবসাইট Job Offer Excel'
                       + (f' ({source_updated})' if source_updated else '')
                       + ' + BOESL Facebook প্রশিক্ষণ বিজ্ঞপ্তি'),
            'people_fields': roster.get('people_fields', []),
            'people': [r for _, _, r in _extra],
        }

    # status 4: একই রেফারেন্সের একাধিক প্রার্থী কার্ড, ব্যক্তি একজন।
    # সব প্রার্থী একই সেক্টরে হলেই সেই সেক্টরে +১; মিশ্র সেক্টরে কোনোটিতেই নয়।
    _groups = {}
    for p in people:
        if p[4] == 4 and len(p) > 10:
            _groups.setdefault(p[10], []).append(p)
    for s in roster['sections']:
        ps = [p for p in people if p[0] == s['id']]
        s['total'] = len(ps)
        s['issued'] = sum(1 for p in ps if p[4] == 2) + sum(
            1 for g in _groups.values() if all(x[0] == s['id'] for x in g))
        s['possible'] = sum(1 for p in ps if p[4] == 1)
        s['remaining'] = s['total'] - s['issued']
    # summary_batches-এর আমাদের হিসাব তাজা রাখা (Yusuf-এর সংখ্যা অপরিবর্তিত)
    sec = {s['id']: s for s in roster['sections']}
    for b in (roster.get('summary_batches') or {}).get('batches', []):
        s = sec.get(b.get('section'))
        if s:
            b['our_issued'] = s['issued']
            b['our_possible'] = s['possible']
            if isinstance(b.get('issued'), (int, float)):
                b['issued_difference_ours_minus_yusuf'] = s['issued'] - b['issued']
    roster['updated'] = datetime.now(timezone.utc).date().isoformat()
    if source_updated:
        roster['job_offer_updated'] = source_updated
        roster['issue_round'] = ('Job Offer ফাইল '
                                 + source_updated.split(' এ ')[0]
                                 + ' পর্যন্ত আপডেট')
    if flight_batches:
        roster['flight_batches'] = flight_batches
    after_confirmed = sum(1 for p in people if p[4] == 2) + len(_groups)
    after_possible = sum(1 for p in people if p[4] == 1)
    if changed:
        roster['possible_verification'] = {
            'date': roster['updated'],
            'note': ('অটো-আপডেট: প্রশিক্ষণ/ফ্লাইট তালিকা অথবা Job Offer '
                     'রেফারেন্স/সিরিয়াল মিলিয়ে নিশ্চিত করা হয়েছে; '
                     'নাম-মাত্র মিলে নিশ্চিত করা হয়নি।'),
            'possible_before': before_possible,
            'possible_after': after_possible,
            'confirmed': after_confirmed,
            'new_confirmed': after_confirmed - before_confirmed,
        }
    with open(ROSTER, 'w', encoding='utf-8') as f:
        json.dump(roster, f, ensure_ascii=False, separators=(',', ':'))
    print('roster updated, changed', changed,
          'confirmed', before_confirmed, '->', after_confirmed,
          'possible', before_possible, '->', after_possible)
    return changed


if __name__ == '__main__':
    sys.exit(main())
