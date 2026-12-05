"""Icons for the two earned condiment weapons (extended story).

Recolours the painted Mustard Repeater and Ketchup Cannon icons so the new
weapons match the originals' style: the mustard bottle becomes relish
green, the ketchup bottle becomes secret-sauce orange. Only strongly
saturated bottle colours move; wood, metal and tape are untouched.

    python3 tool/art/condiment_icons.py
Free tools only: Pillow + numpy.
"""
from pathlib import Path

import numpy as np
from PIL import Image

IMG = Path(__file__).resolve().parents[2] / 'assets' / 'images'


def recolor(src, dst, hue_lo, hue_hi, new_hue, sat_min=0.45):
    im = Image.open(IMG / f'{src}.webp').convert('RGBA')
    alpha = np.asarray(im)[..., 3]
    hsv = np.asarray(im.convert('RGB').convert('HSV')).astype(np.float32)
    h, s = hsv[..., 0] * 360 / 255, hsv[..., 1] / 255
    if hue_lo > hue_hi:  # wraps around red
        band = (h >= hue_lo) | (h <= hue_hi)
    else:
        band = (h >= hue_lo) & (h <= hue_hi)
    m = band & (s >= sat_min)
    hsv[..., 0] = np.where(m, new_hue * 255 / 360, hsv[..., 0])
    out = Image.fromarray(hsv.astype(np.uint8), 'HSV').convert('RGBA')
    out.putalpha(Image.fromarray(alpha))
    out.save(IMG / f'{dst}.png', optimize=True)
    print(dst, int(m.sum()), 'pixels recoloured')


if __name__ == '__main__':
    recolor('weapon_mustard_repeater', 'weapon_relish_scattergun', 38, 64, 92)
    recolor('weapon_ketchup_cannon', 'weapon_secret_sauce_sprayer', 340, 14, 24)
