#!/usr/bin/env python3
"""Makes the files Slovo reads Scripture from: the Russian Synodal Bible next to an English one, clause
by clause. Needs only Python, the internet the first time, and about ten minutes.

    python3 -I tools/make-bibles.py CACHE OUT [kjv] [web] [msb]

CACHE keeps what is downloaded. OUT gets kjv.txt, web.txt and msb.txt, always the same for the same
sources. bibles/kjv.txt in this repository is made like this, and so are the files of the release
`bibles-1`. Every line is a clause, in the order of the Synodal Bible:

    PSA 46:7<TAB>Psalm 47:6<TAB>Пойте Богу нашему,<TAB>Sing praises to God,

The place in the Synodal Bible, the place in the English one, the Russian, the English. The second and
the last are empty where the English Bible has no such words.

Which English words belong to which Russian ones is not known to anyone, so it is counted: words that
keep turning up in the same verses belong together (IBM model 1, in both directions). A verse is cut
only where both languages have a punctuation mark and no pair of words crosses the cut.
"""
import collections, hashlib, json, math, os, re, sys, urllib.request, zipfile

NUMBERS = ('https://raw.githubusercontent.com/Copenhagen-Alliance/versification-specification/'
           '519af776ab65d89a51e37f750779250f940459ef/versification-mappings/standard-mappings/')
SOURCES = {  # file: URL, SHA-256
    'russyn.zip': ('https://ebible.org/Scriptures/russyn_vpl.zip', '5c80a031e2b9e94366e2c4c2c7c16f8e15e50d9228618a81ae84d85241b4dd53'),
    'kjv.zip': ('https://ebible.org/Scriptures/eng-kjv2006_vpl.zip', '888b477b2945dacfd531d87a03bb32ece14b3992e133513e9033c47db904dcd3'),
    'web.zip': ('https://ebible.org/Scriptures/engwebp_vpl.zip', '5f81ef341eb4e8306a33b4a56a56b6439000d7174aceedac5729a9f433ebb868'),
    'msb.zip': ('https://ebible.org/Scriptures/engmsb_vpl.zip', '864821f902b78f555ea0c5058f73ba01df9f741dc083cd8d0f0c819e878c1021'),
    'rsc.json': (NUMBERS + 'rsc.json', 'c4a8ce2551d4f47bd56cafcf16c5b9169997937e2161e98d1af189a1b85a5d69'),
    'eng.json': (NUMBERS + 'eng.json', '5162023f8e0604fce96a49d7fb8cea73ef699928846d10d62210bd4882e81338'),
}
NAMES = {'kjv': 'King James Version', 'web': 'World English Bible', 'msb': 'Majority Standard Bible'}
VERSIONS = list(NAMES)

BOOKS = dict(zip(
    'GEN EXO LEV NUM DEU JOS JDG RUT 1SA 2SA 1KI 2KI 1CH 2CH EZR NEH EST JOB PSA PRO ECC SNG ISA JER LAM EZK DAN '
    'HOS JOL AMO OBA JON MIC NAM HAB ZEP HAG ZEC MAL MAT MRK LUK JHN ACT ROM 1CO 2CO GAL EPH PHP COL 1TH 2TH 1TI '
    '2TI TIT PHM HEB JAS 1PE 2PE 1JN 2JN 3JN JUD REV'.split(),
    'Genesis,Exodus,Leviticus,Numbers,Deuteronomy,Joshua,Judges,Ruth,1 Samuel,2 Samuel,1 Kings,2 Kings,'
    '1 Chronicles,2 Chronicles,Ezra,Nehemiah,Esther,Job,Psalm,Proverbs,Ecclesiastes,Song of Solomon,Isaiah,'
    'Jeremiah,Lamentations,Ezekiel,Daniel,Hosea,Joel,Amos,Obadiah,Jonah,Micah,Nahum,Habakkuk,Zephaniah,Haggai,'
    'Zechariah,Malachi,Matthew,Mark,Luke,John,Acts,Romans,1 Corinthians,2 Corinthians,Galatians,Ephesians,'
    'Philippians,Colossians,1 Thessalonians,2 Thessalonians,1 Timothy,2 Timothy,Titus,Philemon,Hebrews,James,'
    '1 Peter,2 Peter,1 John,2 John,3 John,Jude,Revelation'.split(',')))

# Where the published tables of verse numbers are wrong or silent, read from the texts themselves.
# Synodal verse: the English ones. "PSA 51:0" is the title of the psalm, "a" and "b" are the two parts
# of a verse in PARTS.
NUMBERING = {
    **{r: [] for r in ('JOS 24:34', 'JOS 24:35', 'JOS 24:36', 'PRO 4:28', 'PRO 4:29', 'PRO 13:14')},
    **{f'PRO 13:{v}': [f'PRO 13:{v - 1}'] for v in range(15, 27)},
    'LEV 14:55': ['LEV 14:55', 'LEV 14:56'], 'NEH 7:68': ['NEH 7:68'],
    '1SA 20:42': ['1SA 20:42a'], '1SA 20:43': ['1SA 20:42b'],
    'ISA 3:19': ['ISA 3:19', 'ISA 3:20'], 'ISA 64:1': ['ISA 64:1'],
    'ACT 19:40': ['ACT 19:40', 'ACT 19:41'], '2CO 11:32': ['2CO 11:32', '2CO 11:33'],
    '2CO 13:12': ['2CO 13:12', '2CO 13:13'], '2CO 13:13': ['2CO 13:14'],
    '3JN 1:14': ['3JN 1:14a'], '3JN 1:15': ['3JN 1:14b'],
    'REV 20:7': ['REV 20:7', 'REV 20:8'], 'REV 20:8': ['REV 20:9a'], 'REV 20:9': ['REV 20:9b'],
    'PSA 9:22': ['PSA 10:1'], 'PSA 12:6': ['PSA 13:5', 'PSA 13:6'], 'PSA 89:6': ['PSA 90:5', 'PSA 90:6'],
    'PSA 113:9': ['PSA 115:1'], 'PSA 86:1': ['PSA 87:0'], 'PSA 86:2': ['PSA 87:1', 'PSA 87:2'],
    'PSA 89:1': ['PSA 90:0'],
    'PSA 50:1': ['PSA 51:0a'], 'PSA 50:2': ['PSA 51:0b'], 'PSA 51:1': ['PSA 52:0a'], 'PSA 51:2': ['PSA 52:0b'],
    'PSA 53:1': ['PSA 54:0a'], 'PSA 53:2': ['PSA 54:0b'], 'PSA 59:1': ['PSA 60:0a'], 'PSA 59:2': ['PSA 60:0b'],
}
# The World English Bible keeps the last words of Romans where the Synodal Bible has them.
NUMBERING_WEB = {f'ROM 14:{v}': [f'ROM 14:{v}'] for v in (24, 25, 26)}
# How the second part of a verse begins, in the order of VERSIONS.
PARTS = {
    '1SA 20:42': ('And he arose and departed', 'He arose and departed', 'Then David got up'),
    '3JN 1:14': ('Peace be to thee', 'Peace be to you', 'Peace to you'),
    'REV 20:9': ('and fire came down', 'Fire came down', 'But fire came down'),
    'PSA 51:0': ('when Nathan', 'when Nathan', 'When Nathan'),
    'PSA 52:0': ('when Doeg', 'when Doeg', 'After Doeg'),
    'PSA 54:0': ('when the Ziph', 'when the Ziph', 'When the Ziph'),
    'PSA 60:0': ('when he strove', 'when he fought', 'When he fought'),
}
# A Russian psalm that begins like this has its title in the first verse.
TITLE = re.compile(r'(Начальнику хора|Псалом|Песнь|Молитва|Учение|Писание|Хвала|Хвалебная|Аллилуия\. Аггея|Давида|'
                   r'Соломонов|Сынов|О Соломоне)')
# Headings that the plain text of the World English Bible has between its words. They are not Scripture.
LETTERS = re.compile(r'\s*\b(ALEPH|BETH|GIMEL|DALETH|HE|VAV|ZAYIN|HETH|TETH|YODH|KAPH|LAMEDH|MEM|NUN|SAMEKH|AYIN|PE|'
                     r'TZADHE|QOPH|RESH|SIN AND SHIN|TAV)$')
SPEAKERS = re.compile(r'\b(Beloved|Lover|Friends|Brothers)(?= [A-Z“]|$)')


def download(cache):
    os.makedirs(cache, exist_ok=True)
    for name, (url, sha) in SOURCES.items():
        path = os.path.join(cache, name)
        if not os.path.exists(path):
            print(name, file=sys.stderr)
            asked = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
            with urllib.request.urlopen(asked) as answer, open(path + '.part', 'wb') as f:
                f.write(answer.read())
            os.replace(path + '.part', path)
        found = hashlib.sha256(open(path, 'rb').read()).hexdigest()
        if found != sha:
            sys.exit(f'{path} is not the file this script was written for: SHA-256 {found}')


def tidy(text):
    return re.sub(r'\s+', ' ', re.sub(r'[\[\]¶\ufeff]', '', text)).strip()


def verses(cache, name):
    """{'PSA 46:7': text}, in order."""
    with zipfile.ZipFile(os.path.join(cache, f'{name}.zip')) as z:
        inside = next(n for n in z.namelist() if n.endswith('_vpl.txt'))
        lines = z.read(inside).decode('utf-8-sig').splitlines()
    out, codes = {}, []
    for line in lines:
        book, place, text = line.split(' ', 2)
        if book not in codes:
            codes.append(book)
        out[book, place] = tidy(text)
    assert len(codes) == len(BOOKS)
    usual = dict(zip(codes, BOOKS))
    return {f'{usual[b]} {place}': text for (b, place), text in out.items()}


def prepare(name, english):
    """Takes the titles out of the first verses, headings out of the text, and cuts verses in two."""
    column = VERSIONS.index(name)
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'psalm-titles.txt'), encoding='utf-8') as f:
        rows = [line.rstrip('\n').split('\t') for line in f if not line.startswith('#')]
    for psalm, *begins in rows:
        verse = english[f'PSA {psalm}:1']
        at = verse.index(begins[column])
        assert at > 0, psalm
        english[f'PSA {psalm}:0'], english[f'PSA {psalm}:1'] = verse[:at].strip(), verse[at:]
    if name == 'web':
        letters = speakers = 0
        for place in english:
            if place.startswith('PSA 119:'):
                english[place], n = LETTERS.subn('', re.sub(r'^ALEPH ', '', english[place]))
                letters += n
            elif place.startswith('SNG '):
                english[place], n = SPEAKERS.subn('', english[place])
                english[place] = tidy(english[place])
                speakers += n
        assert (letters, speakers) == (21, 5), (letters, speakers)
    for place, begins in PARTS.items():
        at = english[place].index(begins[column])
        english[place + 'a'], english[place + 'b'] = english[place][:at].strip(), english[place][at:]


def published(cache, name):
    """A table of verse numbers: {here: in the Hebrew or Greek Bible}."""
    def every(place):
        book, rest = place.split(' ')
        chapter, verse = rest.split(':')
        first, *last = re.sub('[a-z]', '', verse).split('-')
        return [f'{book} {chapter}:{v}' for v in range(int(first), int(last[0] if last else first) + 1)]
    out = {}
    with open(os.path.join(cache, name), encoding='utf-8') as f:
        for here, there in json.load(f)['mappedVerses'].items():
            if here[:3] in BOOKS:
                for a, b in zip(every(here), every(there)):
                    out.setdefault(a, b)
    return out


def numbering(cache, name, russian, english):
    """{Synodal verse: [English verses]}"""
    first, second = published(cache, 'rsc.json'), {}
    for here, there in published(cache, 'eng.json').items():
        second.setdefault(there, here)
    out = {}
    for place in russian:
        there = first.get(place, place)
        out[place] = [second.get(there, there)]
    out.update(NUMBERING)
    if name == 'web':
        out.update(NUMBERING_WEB)
    firsts = {}   # the last Synodal verse that belongs to verse 1 of an English psalm
    for place, there in out.items():
        if there and there[0].startswith('PSA ') and there[0].endswith(':1'):
            firsts[there[0]] = place
    for there, place in firsts.items():
        title = there[:-1] + '0'
        if place not in NUMBERING and title in english and TITLE.match(russian[place]):
            out[place] = [title, there]
    for place, there in out.items():
        assert all(t in english for t in there), (place, there)
    return out


def words(text):
    return list(re.finditer(r"[^\W_]+(?:['’][a-z]+)?", text))


def stem(word):
    return word.lower().replace('ё', 'е')[:5]


def stems(text):
    return [stem(w.group()) for w in words(text)]


def train(pairs, rounds=4):
    """{e: {f: the chance that e is said as f}}, from pairs of a verse in f and in e."""
    chance = collections.defaultdict(dict)
    for f, e in pairs:
        for x in dict.fromkeys(e):
            for y in f:
                chance[x][y] = 1.0
    for x, row in chance.items():
        chance[x] = dict.fromkeys(row, 1 / len(row))
    for _ in range(rounds):
        count = collections.defaultdict(lambda: collections.defaultdict(float))
        for f, e in pairs:
            e = list(dict.fromkeys(e))
            for y in f:
                total = sum(chance[x].get(y, 0) for x in e)
                if total > 0:
                    for x in e:
                        p = chance[x].get(y, 0) / total
                        if p > 0.01:
                            count[x][y] += p
        for x, row in count.items():
            total = sum(row.values())
            chance[x] = {y: v / total for y, v in row.items() if v / total > 1e-4}
    return dict(chance)


class Cutter:
    """Cuts a verse and its translation into clauses that belong together."""

    def __init__(self, pairs):
        self.to_russian = train(pairs)
        self.to_english = train([(e, f) for f, e in pairs])
        self.russian = collections.Counter(w for f, _ in pairs for w in f)
        self.english = collections.Counter(w for _, e in pairs for w in e)
        self.russian_words, self.english_words = sum(self.russian.values()), sum(self.english.values())

    def links(self, f, e):
        """Pairs of words that both choose each other, preferring words at the same height of the verse."""
        n, m, there, back = len(f), len(e), {}, {}
        near = lambda i, j: math.exp(-4 * abs(i / n - j / m))
        for i, y in enumerate(f):
            best, j = max((self.to_russian.get(x, {}).get(y, 0) * near(i, j), j) for j, x in enumerate(e))
            if best > 1e-3:
                there[i] = j
        for j, x in enumerate(e):
            best, i = max((self.to_english.get(y, {}).get(x, 0) * near(i, j), i) for i, y in enumerate(f))
            if best > 1e-3:
                back[j] = i
        return [(i, j) for i, j in there.items() if back.get(j) == i]

    def score(self, f, e):
        """How much better these words explain each other than chance does."""
        if not f or not e:
            return -2.5 * (len(f) + len(e))
        total = 0
        for y in f:
            p = sum(self.to_russian.get(x, {}).get(y, 0) for x in e) / len(e)
            total += max(-2.5, math.log((p + 1e-5) / (max(1, self.russian[y]) / self.russian_words)))
        for x in e:
            p = sum(self.to_english.get(y, {}).get(x, 0) for y in f) / len(f)
            total += max(-2.5, math.log((p + 1e-5) / (max(1, self.english[x]) / self.english_words)))
        return total

    def cut(self, russian, english):
        """[(first Russian word, the word after the last, first English word)]"""
        r, e = words(russian), words(english)
        n, m = len(r), len(e)
        f, g = [stem(w.group()) for w in r], [stem(w.group()) for w in e]
        links = self.links(f, g)
        # A dash inside a name, as in Beth-el, ends nothing.
        ends = lambda w, text, i: bool(re.search(r'[,;:.?!—]|\s-|-\s', text[w[i - 1].end():w[i].start()]))
        cuts, last = [], 0
        for i in range(1, n):
            if not ends(r, russian, i):
                continue
            if not (any(i - 6 <= x < i for x, _ in links) and any(i <= x < i + 6 for x, _ in links)):
                continue
            fit = [(abs(i / n - j / m), j) for j in range(last + 1, m)
                   if ends(e, english, j) and not any((x < i) != (y < j) for x, y in links)]
            if fit:
                last = min(fit)[1]
                cuts.append((i, last))
        # The nearest English comma may be the wrong one. If words without a comma fit far better, the
        # verse stays whole there: English that comes late is better than English that is wrong.
        k = 0
        while k < len(cuts):
            i, j = cuts[k]
            a, b = cuts[k - 1] if k else (0, 0)
            c, d = cuts[k + 1] if k + 1 < len(cuts) else (n, m)
            fit = lambda q: self.score(f[a:i], g[b:q]) + self.score(f[i:c], g[q:d])
            if max(fit(q) for q in range(b + 1, d)) - fit(j) > 6:
                del cuts[k]
                k = max(k - 1, 0)
            else:
                k += 1
        begins = [(0, 0)] + cuts
        return [(i, begins[k + 1][0] if k + 1 < len(begins) else n, j) for k, (i, j) in enumerate(begins)]


def begin(text, w, i):
    """Where word `i` begins in `text`, with the bracket or quotation mark that opens before it."""
    if i == 0:
        return 0
    at = w[i].start()
    while text[at - 1] in '(“‘"„«':
        at -= 1
    return at


def shown(place):
    book, rest = place.split(' ')
    chapter, verse = re.sub('[ab]$', '', rest).split(':')
    return f'{BOOKS[book]} {chapter}' if verse == '0' else f'{BOOKS[book]} {chapter}:{verse}'


PRAISE = re.compile(r'(Praise (?:ye )?the LORD[.!]|Hallelujah!) (?=\S)')


def make(cache, name, out):
    russian, english = verses(cache, 'russyn'), verses(cache, name)
    prepare(name, english)
    places = numbering(cache, name, russian, english)
    joined = {p: ' '.join(english[t] for t in there if english[t]) for p, there in places.items()}
    pairs = [(stems(russian[p]), stems(text)) for p, text in joined.items()]
    cutter = Cutter([p for p in pairs if p[0] and p[1]])
    lines = [f'# {NAMES[name]} next to the Russian Synodal Bible. Made by tools/make-bibles.py, do not edit.']
    for place, r in russian.items():
        there, e = places[place], joined[place]
        rw, ew = words(r), words(e)
        if not ew:
            lines.append(f'{place}\t\t{r}\t')
            continue
        clauses = cutter.cut(r, e)
        # Preachers leave out the "Аллилуия" before a psalm, so it is a clause of its own.
        praise = PRAISE.match(e)
        if praise and rw[0].group() == 'Аллилуия' and clauses[0][1] > 1:
            j = len(words(praise.group()))
            if j < (clauses[1][2] if len(clauses) > 1 else len(ew)):
                clauses[0:1] = [(0, 1, 0), (1, clauses[0][1], j)]
        after, total = [], 0   # how many words of `e` there are up to the end of each English verse
        for t in there:
            total += len(words(english[t]))
            after.append(total)
        for k, (a, b, j) in enumerate(clauses):
            stop = clauses[k + 1][2] if k + 1 < len(clauses) else None
            verse = there[next(i for i, n in enumerate(after) if j < n)]
            lines.append('\t'.join((
                place, shown(verse),
                r[begin(r, rw, a):begin(r, rw, b) if b < len(rw) else None].strip(),
                e[begin(e, ew, j):begin(e, ew, stop) if stop is not None else None].strip())))
    path = os.path.join(out, f'{name}.txt')
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(lines) + '\n')
    data = open(path, 'rb').read()
    print(f'{path}: {len(lines) - 1} clauses, {len(data)} bytes, SHA-256 {hashlib.sha256(data).hexdigest()}')


if __name__ == '__main__':
    if len(sys.argv) < 3 or not set(sys.argv[3:]) <= set(VERSIONS):
        sys.exit(__doc__)
    download(sys.argv[1])
    os.makedirs(sys.argv[2], exist_ok=True)
    for version in sys.argv[3:] or VERSIONS:
        make(sys.argv[1], version, sys.argv[2])
