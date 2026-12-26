"""يجهّز أحاديث HadeethEnc.com، والتفسير الميسر وترجمة المعاني من QuranEnc.com لملفات التطبيق، بلا أي تعديل على النص.

التشغيل من جذر المشروع (يحتاج إنترنت):  python3 tools/build_content.py
الشروط: لا تعديل ولا حذف في النص، ذكر الناشر والمصدر ورقم الإصدار، والتحديث لآخر إصدار.
"""
import csv, glob, io, json, os, re, sqlite3, tempfile, urllib.request, zipfile
from concurrent.futures import ThreadPoolExecutor

HADITH = 'https://hadeethenc.com/en/browse/download/%s/sqlite'
HADITH_CSV = 'https://hadeethenc.com/en/browse/download/%s/csv'  # فيه رقم الإصدار
QURAN = 'https://quranenc.com/en/home/d/csv/english_saheeh'
TAFSIR = 'https://quranenc.com/api/v1/translation/sura/arabic_moyassar/%d'  # ملف CSV غير متاح للعربية
TAFSIR_PAGE = 'https://quranenc.com/ar/browse/arabic_moyassar'
# الفضائل والآداب وفضائل القرآن والسيرة. أقسام الفقه والعقيدة غير مضافة (قرار: لا مسائل خلافية).
TOPICS = [12, 265, 266, 267, 268, 269, 367]
CHUNK = 30


def get(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'}), timeout=120) as r:
        return r.read()


def version(text):
    return re.search(r'\((v[\d.]+)', text).group(1).rstrip('.')


def db(lang, tmp):
    zipfile.ZipFile(io.BytesIO(get(HADITH % lang))).extract(lang + '.sqlite', tmp)
    c = sqlite3.connect(os.path.join(tmp, lang + '.sqlite'))
    c.row_factory = sqlite3.Row
    return c


def write(path, obj):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf8') as f:
        json.dump(obj, f, ensure_ascii=False, separators=(',', ':'))


def items_of(s, word=False):
    v = json.loads(s) if s else []
    return [[clean(x['word']), clean(x['meaning'])] for x in v] if word else [clean(x) for x in v if clean(x)]


def clean(s):
    return (s or '').replace('\r', '').strip()


def hadith(tmp):
    ar, en = db('ar', tmp), db('en', tmp)
    A = {r['id']: r for r in ar.execute('select * from hadeeths')}
    E = {r['id']: r for r in en.execute('select * from hadeeths')}
    name = {l: {r['id']: r['title'] for r in c.execute('select * from categories')} for l, c in (('ar', ar), ('en', en))}
    items, topics, chunk_of = [], [], {}
    for t in TOPICS:
        # الحديث مربوط بالقسم الفرعي، فنجمع كل الفروع تحت القسم.
        ids = [r[0] for r in ar.execute('''with recursive c(id) as (select ? union select k.id from categories k join c on k.parent_id = c.id)
            select hadeeth_id from category_hadeeth where category_id in c group by hadeeth_id order by min(id)''', (t,))]
        ids = [i for i in ids if i in A and i in E and 'ضعيف' not in A[i]['grade']]
        for i in ids:
            if i not in chunk_of:
                chunk_of[i] = len(items) // CHUNK
                a, e = A[i], E[i]
                items.append({
                    'id': i,
                    'ar': [clean(a[k]) for k in ('hadeeth', 'explanation', 'attribution', 'grade', 'reference')],
                    'en': [clean(e[k]) for k in ('hadeeth', 'explanation', 'attribution', 'grade')],
                    'fa': items_of(a['hints']), 'fe': items_of(e['hints']), 'w': items_of(a['words_meanings'], True),
                })
        topics.append({'id': t, 'ar': name['ar'][t], 'en': name['en'].get(t, name['ar'][t]), 'h': ids})
    for n in range(0, len(items), CHUNK):
        write(f'assets/hadith/c{n // CHUNK}.json', items[n:n + CHUNK])
    # «حديث اليوم»: قصير، في الصحيحين أو أحدهما، وفيه قول للنبي ﷺ، وشرحه قصير.
    daily = [x['id'] for x in items
             if x['ar'][2] in ('متفق عليه', 'رواه البخاري', 'رواه مسلم') and x['ar'][3] == 'صحيح'
             and len(x['ar'][0]) <= 260 and len(x['ar'][1]) <= 420 and '«' in x['ar'][0]
             and any(x['id'] in t['h'] for t in topics if t['id'] != 367)
             and x['id'] not in SKIP_DAILY]
    head = {l: get(HADITH_CSV % l)[:600].decode('utf8', 'ignore') for l in ('ar', 'en')}
    write('assets/hadith/index.json', {
        'v': {l: version(h) for l, h in head.items()},
        'topics': topics,
        'items': {str(i): [c, clean(A[i]['title']), clean(E[i]['title'])] for i, c in chunk_of.items()},
    })
    write('assets/hadith/daily.json', [[i, chunk_of[i]] for i in daily])
    search_text()
    print('hadith', len(items), 'daily', len(daily), {t['ar']: len(t['h']) for t in topics})


def search_text():
    """نص كامل بلا تشكيل للبحث فقط (lib/hadith_search.dart). لا يُعرض أبداً: المعروض هو نص المصدر كما هو."""
    out = {}
    for f in glob.glob('assets/hadith/c*.json'):
        for h in json.load(open(f, encoding='utf8')):
            t = re.sub('[\u0610-\u061A\u064B-\u065F\u0670\u0640]', '', h['ar'][0])
            out[str(h['id'])] = ' '.join(re.sub('[^\u0621-\u064A\u0671]+', ' ', t).split())
    write('assets/hadith/search.json', out)


# أحاديث صحيحة لا تناسب بطاقة الرئيسية (مكررة أو حكم فقهي أو تحتاج سياقاً)، وتبقى في صفحة الأحاديث.
SKIP_DAILY = {
    10850, 3558, 5020, 3775, 4925, 6390, 6218, 11168, 11190, 8895, 2935, 2952,
    2986, 2989, 3014, 3079, 4521, 5347, 5349, 5370, 5442, 5734, 5736, 5910,
    8886, 8946, 10971, 58245, 58257, 66271, 3445, 3624, 3773, 5331, 5445, 5463,
    5830, 8268, 65022, 66520, 66523, 58114, 3305, 2936, 3633, 8945, 8873, 8875,
}


def quran():
    raw = get(QURAN).decode('utf8')
    rows = list(csv.reader(io.StringIO(raw)))
    start = next(n for n, r in enumerate(rows) if r and r[0] == 'id') + 1
    suras = {}
    for _, s, a, t, f in rows[start:]:
        suras.setdefault(int(s), []).append([t, f.replace('\r', '')])
    assert len(suras) == 114 and sum(map(len, suras.values())) == 6236
    for s, v in suras.items():
        write(f'assets/quran_en/{s}.json', {'v': version(raw), 'a': v})
    print('quran_en', version(raw))


def tafsir():
    v = 'v' + re.search(r'"version":"([\d.]+)"', get(TAFSIR_PAGE).decode('utf8')).group(1)
    with ThreadPoolExecutor(6) as ex:
        suras = list(ex.map(lambda s: json.loads(get(TAFSIR % s))['result'], range(1, 115)))
    assert sum(map(len, suras)) == 6236 and all(a['translation'].strip() for s in suras for a in s)
    for n, s in enumerate(suras, 1):
        write(f'assets/quran_ar/{n}.json', {'v': v, 'a': [[clean(a['translation']), clean(a['footnotes'])] for a in s]})
    print('quran_ar', v)


if __name__ == '__main__':
    csv.field_size_limit(10 ** 9)
    with tempfile.TemporaryDirectory() as tmp:
        hadith(tmp)
    quran()
    tafsir()
