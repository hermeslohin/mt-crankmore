#!/usr/bin/env python3
"""Pedalling in-between views for the rider sheets, made with PixelLab.

For each riding sheet art/<sheet>.png (8 rows of views x 8 pedalling frames, 80 px frames) this writes
art/<sheet>_turnpedal.png: row k holds the in-betweens from view k to view k+1 (the stills in art/<sheet>_turn.png,
two per 45 degrees), each one animated into the same 8-frame pedalling loop by PixelLab's animate-with-text-v3, in
blocks of 8 frames side by side. scripts/sprites.gd then holds those in-between views as headings of their own, still
pedalling, so a rider on a road at any angle points along it and sweeps smoothly round corners.

A sheet with no _turn.png gets its in-betweens made first (PixelLab, from view k to view k+1), saved as its _turn.png.

  python3 tools/pixellab_turns.py [--jobs 4] [--dry-run] <sheet> [<sheet> ...]
  python3 tools/pixellab_turns.py --all            (every bike_* and winter_bike_* riding sheet)

Needs Pillow. The PixelLab token is read from ~/.config/pixellab/token (kept out of the repo). Generated clips are
cached under ~/.cache/mt-crankmore/pixellab/, so a run that stops part way picks up where it left off.
"""
import argparse, base64, glob, io, json, os, re, sys, threading, time, urllib.error, urllib.request
from concurrent.futures import ThreadPoolExecutor
from PIL import Image, ImageFilter

ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'art')
CACHE = os.path.expanduser('~/.cache/mt-crankmore/pixellab')
BASE = 'https://api.pixellab.ai/v2'
DIRS = 8
INB = 2          # in-betweens per 45 degrees
PEDAL_ACTION = ('riding a bicycle, pedaling in place, legs turning the pedals, '
                'bike keeps facing the same direction, no motion lines, no effects, nothing else in the picture')
TURN_ACTION = ('riding a bicycle and steering smoothly round to the next direction, turning in place, '
               'same rider and bike')

_lock = threading.Lock()


def token():
    return open(os.path.expanduser('~/.config/pixellab/token')).read().strip()


def api(method, path, body=None, tries=8):
    data = json.dumps(body).encode() if body is not None else None
    for k in range(tries):
        r = urllib.request.Request(BASE + path, data=data, method=method,
                                   headers={'Authorization': 'Bearer ' + token(), 'Content-Type': 'application/json'})
        try:
            with urllib.request.urlopen(r, timeout=180) as f:
                return json.load(f)
        except urllib.error.HTTPError as e:
            msg = e.read().decode()[:300]
            if e.code in (429, 500, 502, 503, 504) and k < tries - 1:
                time.sleep(10 + 10 * k)
                continue
            raise RuntimeError('%s %s: %s' % (e.code, path, msg))
        except (urllib.error.URLError, TimeoutError):
            if k < tries - 1:
                time.sleep(10)
                continue
            raise


def enc(im):
    b = io.BytesIO()
    im.save(b, 'PNG')
    return {'type': 'base64', 'base64': base64.b64encode(b.getvalue()).decode(), 'format': 'png'}


def dec(o):
    s = o['base64'] if isinstance(o, dict) else o
    if s.startswith('data:'):
        s = s.split(',', 1)[1]
    return Image.open(io.BytesIO(base64.b64decode(s))).convert('RGBA')


def run_job(body):
    r = api('POST', '/animate-with-text-v3', body)
    job = r['background_job_id']
    while True:
        time.sleep(6)
        j = api('GET', '/background-jobs/' + job)
        if j['status'] == 'completed':
            return [dec(o) for o in (j.get('last_response') or {}).get('images') or []]
        if j['status'] != 'processing':
            raise RuntimeError('job %s %s' % (job, j['status']))


def hard_alpha(im):
    """Pixel art: no half-transparent fringe."""
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, 255) if a >= 128 else (0, 0, 0, 0)
    return im


def despeckle(im, keep=15):
    """Drops specks PixelLab sometimes leaves floating round the rider: keeps the biggest blob of pixels and any other
    blob of at least `keep` pixels."""
    w, h = im.size
    px = im.load()
    seen = [[False] * w for _ in range(h)]
    blobs = []
    for y in range(h):
        for x in range(w):
            if seen[y][x] or px[x, y][3] == 0:
                continue
            stack, blob = [(x, y)], []
            seen[y][x] = True
            while stack:
                cx, cy = stack.pop()
                blob.append((cx, cy))
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        nx, ny = cx + dx, cy + dy
                        if 0 <= nx < w and 0 <= ny < h and not seen[ny][nx] and px[nx, ny][3] > 0:
                            seen[ny][nx] = True
                            stack.append((nx, ny))
            blobs.append(blob)
    if not blobs:
        return im
    big = max(len(b) for b in blobs)
    for b in blobs:
        if len(b) < big and len(b) < keep:
            for x, y in b:
                px[x, y] = (0, 0, 0, 0)
    return im


def palette(*ims):
    cols = set()
    for im in ims:
        for c in im.getdata():
            if c[3] >= 128:
                cols.add(c[:3])
    return list(cols)


def drop_foreign_light(im, pal, light=200, far=40):
    """Clears pale pixels in colours the rider's own art doesn't have: PixelLab's white swooshes and motion arcs."""
    px = im.load()
    near = {}
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a == 0 or (r + g + b) / 3 < light:
                continue
            k = (r, g, b)
            if k not in near:
                near[k] = min((r - q[0]) ** 2 + (g - q[1]) ** 2 + (b - q[2]) ** 2 for q in pal) if pal else 0
            if near[k] > far * far:
                px[x, y] = (0, 0, 0, 0)
    return im


def mask_clip(im, ref, grow=3):
    """Clears everything outside `ref`'s silhouette grown by `grow` px (but never above its top): a turn or a pedal
    stroke stays inside the shapes it's made from, and PixelLab's swooshes, arcs and flying bits fall outside."""
    m = ref.getchannel('A').point(lambda a: 255 if a >= 128 else 0).filter(ImageFilter.MaxFilter(2 * grow + 1))
    box = ref.getbbox()
    top = box[1] if box else 0
    mp = m.load()
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            if px[x, y][3] and (mp[x, y] == 0 or y < top):
                px[x, y] = (0, 0, 0, 0)
    return despeckle(im)


def mask_spill(im, ref, grow=2):
    """Pixels of `im` outside `ref`'s silhouette grown by `grow` px."""
    m = ref.getchannel('A').point(lambda a: 255 if a >= 128 else 0).filter(ImageFilter.MaxFilter(2 * grow + 1)).load()
    a = im.getchannel('A').load()
    return sum(1 for y in range(im.height) for x in range(im.width) if a[x, y] >= 128 and m[x, y] == 0)


def clip_to(im, still, margin=3):
    """Clears everything outside the still's outline (grown by `margin`): pedalling moves legs, not the whole rider,
    and PixelLab now and then adds motion lines or something flying off the bag."""
    box = still.getbbox()
    if box is None:
        return im
    l, t, r, b = box[0] - margin, box[1], box[2] + margin, box[3] + margin   # (pedalling never makes you taller)
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            if not (l <= x < r and t <= y < b):
                px[x, y] = (0, 0, 0, 0)
    return despeckle(im)


def cell(sheet, col, row, f):
    return sheet.crop((col * f, row * f, (col + 1) * f, (row + 1) * f))


def spill(strip, margin=1):
    """Pixels of the strip's frames outside the first frame's outline (grown by `margin`), at most in any one frame."""
    box = strip[0].getbbox()
    if box is None:
        return 0
    l, t, r, b = box[0] - margin, box[1] - margin, box[2] + margin, box[3] + margin
    worst = 0
    for im in strip[1:]:
        a = im.getchannel('A').load()
        n = sum(1 for y in range(im.height) for x in range(im.width) if a[x, y] >= 128 and not (l <= x < r and t <= y < b))
        worst = max(worst, n)
    return worst


def strip_cached(path, frames, f, make, dry=False, check=None):
    """A row of `frames` frames, from the cache or made (and cached). `check(strip)` true = made badly: made again
    (another seed), up to 3 more times, keeping the best."""
    if dry:
        return make(0)
    first = 0
    if os.path.exists(path):
        im = Image.open(path).convert('RGBA')
        if im.width == frames * f:
            out = [im.crop((i * f, 0, (i + 1) * f, f)) for i in range(frames)]
            if check is None or not check(out):
                return out
            first = 404   # (seed 0 made the one in the cache)
    out = make(first)
    if check is not None:
        tries = [out]
        for seed in (101, 202, 303):
            if not check(out):
                break
            out = make(seed)
            tries.append(out)
        out = min(tries, key=lambda st: (check(st), spill(st)))
    st = Image.new('RGBA', (frames * f, f))
    for i, im in enumerate(out):
        st.paste(im, (i * f, 0))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    st.save(path)
    return out


def fit(im, f):
    """A generated frame back onto the f x f canvas (PixelLab returns the size it was given; just in case)."""
    if im.size == (f, f):
        return im
    c = Image.new('RGBA', (f, f))
    c.paste(im.resize((f, f), Image.NEAREST) if max(im.size) > f else im, ((f - im.width) // 2, (f - im.height) // 2))
    return c


def make_turns(name, main, f, dry):
    """In-betweens for a sheet that has none: INB per row, view k -> k+1."""
    cache = os.path.join(CACHE, name)
    rows = []

    def one(k):
        def gen(seed):
            if dry:
                return [cell(main, 0, k, f)] * INB
            imgs = run_job({'seed': seed, 'first_frame': enc(cell(main, 0, k, f)), 'last_frame': enc(cell(main, 0, (k + 1) % DIRS, f)),
                            'action': TURN_ACTION, 'frame_count': 4, 'no_background': True})
            imgs = [hard_alpha(fit(i, f)) for i in imgs]
            # the frames strictly between the two views, INB of them evenly spaced
            mid = imgs[1:-1] if len(imgs) > 2 else imgs
            return [mid[min(len(mid) - 1, round((j + 1) * (len(mid) + 1) / (INB + 1)) - 1)] for j in range(INB)]
        both = Image.alpha_composite(cell(main, 0, k, f), cell(main, 0, (k + 1) % DIRS, f))
        return strip_cached(os.path.join(cache, 'turn_r%d.png' % k), INB, f, gen, dry,
                            lambda st: max(mask_spill(im, both) for im in st) > 25)

    with ThreadPoolExecutor(4) as ex:
        rows = list(ex.map(one, range(DIRS)))
    t = Image.new('RGBA', (INB * f, DIRS * f))
    for k, r in enumerate(rows):
        # an in-between fits inside the two views it's between (PixelLab likes to add swooshes round a turn)
        a, b = cell(main, 0, k, f), cell(main, 0, (k + 1) % DIRS, f)
        both = Image.alpha_composite(a, b)
        for j, im in enumerate(r):
            t.paste(mask_clip(im.copy(), both, 2), (j * f, k * f))
    return t


def turn_cols(n):
    """Which columns of an n-column turn sheet to use: INB of them, nearest to evenly spaced."""
    if n == INB:
        return list(range(n))
    return sorted({min(n - 1, max(0, round((j + 1) * (n + 1) / (INB + 1)) - 1)) for j in range(INB)})


def do_sheet(name, pool, dry):
    main = Image.open(os.path.join(ART, name + '.png')).convert('RGBA')
    f = main.height // DIRS
    frames = main.width // f
    tp = os.path.join(ART, name + '_turn.png')
    if os.path.exists(tp):
        turn = Image.open(tp).convert('RGBA')
        cols = turn_cols(turn.width // f)
    else:
        turn = make_turns(name, main, f, dry)
        if not dry:
            turn.save(tp)
        cols = list(range(INB))
    out = Image.new('RGBA', (INB * frames * f, DIRS * f))
    cache = os.path.join(CACHE, name)

    def one(kj):
        k, j = kj
        still = cell(turn, cols[j], k, f)

        def gen(seed):
            if dry:
                return [still] * frames
            imgs = run_job({'seed': seed, 'first_frame': enc(still), 'action': PEDAL_ACTION, 'frame_count': frames + frames % 2, 'no_background': True})
            imgs = [hard_alpha(fit(i, f)) for i in imgs[:frames]]
            imgs[0] = still   # frame 0 is the still itself
            return imgs
        strip = strip_cached(os.path.join(cache, 'pedal_r%d_%d.png' % (k, j)), frames, f, gen, dry,
                             lambda st: st[0].tobytes() != still.tobytes())   # made from another still: make again
        with _lock:
            for i, im in enumerate(strip):
                out.paste(im if i == 0 else mask_clip(im.copy(), strip[0], 3), ((j * frames + i) * f, k * f))

    list(pool.map(one, [(k, j) for k in range(DIRS) for j in range(INB)]))
    if not dry:
        out.save(os.path.join(ART, name + '_turnpedal.png'))
    print('%s: %d in-betweens x %d frames' % (name, DIRS * INB, frames), flush=True)


def riding_sheets():
    out = []
    for p in sorted(glob.glob(os.path.join(ART, '*.png'))):
        n = os.path.basename(p)[:-4]
        if re.match(r'^(winter_)?bike_', n) and not re.search(r'_(turn|turnpedal|fall|throw)', n):
            out.append(n)
    # the ones with turn stills already first (summer, then winter), then the ones that need theirs made
    return sorted(out, key=lambda n: (not os.path.exists(os.path.join(ART, n + '_turn.png')), n.startswith('winter_'), n))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('sheets', nargs='*')
    ap.add_argument('--all', action='store_true')
    ap.add_argument('--jobs', type=int, default=4)
    ap.add_argument('--dry-run', action='store_true')
    a = ap.parse_args()
    names = riding_sheets() if a.all else a.sheets
    with ThreadPoolExecutor(a.jobs) as pool:
        for n in names:
            try:
                do_sheet(n, pool, a.dry_run)
            except Exception as e:
                print('%s: FAILED %s' % (n, e), file=sys.stderr, flush=True)


if __name__ == '__main__':
    main()
