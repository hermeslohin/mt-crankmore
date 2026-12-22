#!/usr/bin/env python3
"""Builds the town's road art from the PixelLab pieces in sprites/roads/:

  art/road_paint_<k>.png  worn road paint strips (k 0-5 worn, 6-8 almost worn away), from paint_src_*.png
  art/ground_sidewalk.png  a 256 px pavement of slabs laid at random from slab_*.png (plain ones most often)
  art/road_decal_<k>.png  cracks, manholes, stains, patches, potholes, drains and skid marks lifted off tar_*.png,
                          squashed to the 2:1 isometric angle

The pieces were made with PixelLab (generate-image-v2 for the paint, create-tiles-pro for the slabs and the tar).
Needs Pillow and numpy.
"""
import os, random
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'sprites', 'roads')
ART = os.path.join(ROOT, 'art')


def paint():
    W, H = 8, 48
    k = 0
    for s, thr in [('paint_src_0.png', 0.3), ('paint_src_2.png', 0.3), ('paint_src_3.png', 0.1)]:
        a = np.array(Image.open(os.path.join(SRC, s)).convert('RGB')).astype(float)[6:-6, 6:-6]
        lum = a.mean(axis=2)
        cols = np.where((lum > 120).mean(axis=0) > thr)[0]
        x0, x1 = cols.min(), cols.max() + 1
        n = a.shape[0]
        for y0 in (0, n // 3, 2 * n // 3 - 10):
            seg = lum[y0:y0 + n // 3 + 10, x0:x1]
            al = np.array(Image.fromarray(((seg > 120) * 255).astype(np.uint8)).resize((W, H), Image.BOX)) > 110
            sh = np.array(Image.fromarray(seg.clip(0, 255).astype(np.uint8)).resize((W, H), Image.BOX)).astype(float)
            v = np.clip(232 + (sh - (sh[al].mean() if al.any() else 200)) * 0.5, 190, 255)
            rgba = np.zeros((H, W, 4), np.uint8)
            rgba[..., :3] = v[..., None]
            rgba[..., 3] = np.where(al, 255, 0)
            Image.fromarray(rgba, 'RGBA').save(os.path.join(ART, 'road_paint_%d.png' % k))
            k += 1


def solid(im):
    """Fills transparent pixels with the tile's median colour."""
    a = np.array(im.convert('RGBA'))
    op = a[..., 3] > 128
    med = np.median(a[op][:, :3], axis=0)
    a[~op, :3] = med
    a[..., 3] = 255
    return Image.fromarray(a, 'RGBA')


def sidewalk():
    rnd = random.Random(11)
    tiles = [solid(Image.open(os.path.join(SRC, 'slab_%d.png' % i))) for i in range(16)]
    # slab kinds: 0 plain, 1 crack, 2 stain, 3 weeds, 4 patch, 5 gum, 6 weathered, 7 hairline (two of each)
    weight = {0: 12, 1: 2.5, 2: 0.5, 3: 0.8, 4: 0.6, 5: 0.4, 6: 2, 7: 1.2}
    pool = [(i, weight[i % 8]) for i in range(16)]
    n = 8
    out = Image.new('RGB', (32 * n, 32 * n))
    for y in range(n):
        for x in range(n):
            i = rnd.choices([p[0] for p in pool], [p[1] for p in pool])[0]
            t = tiles[i]
            if rnd.random() < 0.5:
                t = t.transpose(Image.FLIP_LEFT_RIGHT)
            if rnd.random() < 0.5:
                t = t.transpose(Image.FLIP_TOP_BOTTOM)
            out.paste(t.convert('RGB'), (x * 32, y * 32))
    out.save(os.path.join(ART, 'ground_sidewalk.png'))


def decals():
    # 0-1 crack, 2-3 manhole, 4-5 oil stain, 6-7 patch, 8-9 pothole, 10-11 branching cracks, 12-13 drain, 14-15 skid marks
    for i in range(16):
        a = np.array(Image.open(os.path.join(SRC, 'tar_%d.png' % i)).convert('RGBA')).astype(float)
        rgb = a[..., :3]
        base = np.median(rgb.reshape(-1, 3), axis=0)
        diff = np.abs(rgb - base).sum(axis=2)
        al = (diff > 34) & (a[..., 3] > 128)
        # drop lone specks (the asphalt grit)
        nb = sum(np.roll(np.roll(al, dy, 0), dx, 1) for dy in (-1, 0, 1) for dx in (-1, 0, 1)) - al
        al &= nb >= 2
        out = np.zeros_like(a)
        out[..., :3] = rgb
        out[..., 3] = np.where(al, 235 if i in (4, 5, 14, 15) else 255, 0)
        if i in (4, 5, 14, 15):   # stains and skid marks: translucent
            out[..., 3] = np.where(al, 150, 0)
        im = Image.fromarray(out.astype(np.uint8), 'RGBA')
        bb = im.getbbox()
        if bb:
            im = im.crop(bb)
        im = im.resize((im.width, max(1, im.height // 2)), Image.NEAREST)   # onto the isometric ground
        im.save(os.path.join(ART, 'road_decal_%d.png' % i))


if __name__ == '__main__':
    paint()
    sidewalk()
    decals()
    print('road art built')
