#!/usr/bin/env python3
"""Snowed-on winter versions of buildings and scenery, made with PixelLab.

For each picture art/<name>.png this writes art/winter_<name>.png: the same picture with snow on the roofs, ledges,
awnings and ground round it (PixelLab's edit-images-v2, about 10 generations each). Sprites.draw_image uses the
winter picture all winter when there is one.

  python3 tools/pixellab_winter.py [--jobs 4] [--force] <name> [<name> ...]
  python3 tools/pixellab_winter.py --buildings          (every art/building_*.png and the hospital)
  python3 tools/pixellab_winter.py --list               (what --buildings would do, and what's done)

Needs Pillow. The PixelLab token is read from ~/.config/pixellab/token (kept out of the repo). Results are cached
under ~/.cache/mt-crankmore/pixellab/winter/, so a run that stops part way picks up where it left off.
"""
import argparse, glob, os, sys
from concurrent.futures import ThreadPoolExecutor
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pixellab_turns import ART, api, enc, dec, hard_alpha   # noqa: E402

CACHE = os.path.expanduser('~/.cache/mt-crankmore/pixellab/winter')
BUILDING = ('the same building in winter: thick fresh snow piled on every roof and ledge, snow on the awnings and '
            'windowsills, a few icicles hanging from the eaves, a little snow drifted against the base of the walls. '
            'keep the building, its shape, colours, signs, windows and outline exactly the same, same pixel art style, '
            'transparent background')
THING = ('the same object in winter: a layer of fresh snow settled on its top surfaces, a little snow drifted round '
         'its base. keep the object, its shape, colours and outline exactly the same, same pixel art style, '
         'transparent background')


def snow(name, force=False):
    src = os.path.join(ART, name + '.png')
    out = os.path.join(ART, 'winter_' + name + '.png')
    cached = os.path.join(CACHE, name + '.png')
    if os.path.exists(out) and not force:
        return 'kept'
    im = Image.open(src).convert('RGBA')
    if not os.path.exists(cached) or force:
        if max(im.size) > 512 or im.height > 4 * im.width:   # too big, or a sheet of views
            return 'skipped (size %dx%d)' % im.size
        desc = BUILDING if name.startswith('building_') or name == 'hospital' else THING
        # small pictures go in the middle of a canvas of at least 48x48 (PixelLab wants 32 or more), cropped back after
        pw, ph = max(im.width, 48), max(im.height, 48)
        pad = Image.new('RGBA', (pw, ph), (0, 0, 0, 0))
        pad.alpha_composite(im, ((pw - im.width) // 2, (ph - im.height) // 2))
        r = api('POST', '/edit-images-v2', {'method': 'edit_with_text',
                                            'edit_images': [{'image': enc(pad), 'width': pw, 'height': ph}],
                                            'image_size': {'width': pw, 'height': ph},
                                            'description': desc, 'no_background': True})
        import time
        while True:
            time.sleep(6)
            j = api('GET', '/background-jobs/' + r['background_job_id'])
            if j['status'] == 'completed':
                break
            if j['status'] != 'processing':
                raise RuntimeError('job ' + j['status'])
        res = dec((j.get('last_response') or {})['images'][0])
        os.makedirs(CACHE, exist_ok=True)
        res.save(cached)
    res = hard_alpha(Image.open(cached).convert('RGBA'))
    pw, ph = max(im.width, 48), max(im.height, 48)
    if (pw, ph) != im.size:
        res = res.resize((pw, ph), Image.NEAREST).crop(((pw - im.width) // 2, (ph - im.height) // 2,
                                                         (pw - im.width) // 2 + im.width, (ph - im.height) // 2 + im.height))
    if res.size != im.size:
        res = res.resize(im.size, Image.NEAREST)
    res.save(out)
    return 'made'


def buildings():
    names = [os.path.basename(p)[:-4] for p in sorted(glob.glob(os.path.join(ART, 'building_*.png')))]
    return names + (['hospital'] if os.path.exists(os.path.join(ART, 'hospital.png')) else [])


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('names', nargs='*')
    ap.add_argument('--buildings', action='store_true')
    ap.add_argument('--list', action='store_true')
    ap.add_argument('--force', action='store_true')
    ap.add_argument('--jobs', type=int, default=4)
    a = ap.parse_args()
    names = (buildings() if a.buildings or a.list else []) + a.names
    if a.list:
        done = [n for n in names if os.path.exists(os.path.join(ART, 'winter_' + n + '.png'))]
        print('%d pictures, %d done, %d to make' % (len(names), len(done), len(names) - len(done)))
        return

    def one(n):
        try:
            print('%s: %s' % (n, snow(n, a.force)), flush=True)
        except Exception as e:
            print('%s: FAILED %s' % (n, e), file=sys.stderr, flush=True)
    with ThreadPoolExecutor(a.jobs) as ex:
        list(ex.map(one, names))


if __name__ == '__main__':
    main()
