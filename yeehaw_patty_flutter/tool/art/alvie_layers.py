#!/usr/bin/env python3
"""Split Alvie's ears and tail into their own layers so they can move.

  pip install opencv-python-headless   # once (inpainting)
  python3 tool/art/alvie_layers.py

From sidekick_alvie.png (and its blink / unimpressed faces) this writes,
all at the same size as sidekick_alvie.png so the game draws every layer
in the same box:

  sidekick_alvie_body[_blink|_unimpressed].png  Alvie with his tail and
      ears painted out (the chair and fur behind them filled in).
  sidekick_alvie_tail.png        the tail, swung from where it leaves him
  sidekick_alvie_ear_left.png    each ear, twitched from its base
  sidekick_alvie_ear_right.png
  sidekick_alvie_brim.png        the hat brim over the ears, drawn last so
                                 a twitching ear stays tucked under it

The game uses the layers only when all of them load; otherwise it draws
the single sprite as before. Pivots (sprite pixels) are mirrored in
Tuning.alvieTailPivot / alvieEarLeftPivot / alvieEarRightPivot.
"""

from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
IMG = ROOT / 'assets/images'

# Outlines in sprite pixels (438 x 534), traced from the painting.
TAIL = [(240, 361), (262, 364), (280, 374), (288, 391), (291, 410),
        (288, 430), (283, 450), (276, 468), (258, 473), (245, 466),
        (238, 446), (234, 421), (230, 401), (229, 383)]
EAR_LEFT = [(97, 77), (101, 72), (109, 71), (120, 75), (130, 84),
            (134, 90), (125, 103), (113, 111), (104, 104), (98, 91)]
EAR_RIGHT = [(229, 45), (231, 52), (230, 62), (228, 72), (224, 78),
             (214, 76), (208, 68), (205, 58), (210, 52), (220, 48)]
# The brim just above each ear (hat pixels only, see brim_mask()).
BRIM_LEFT = (78, 40, 152, 74)
BRIM_RIGHT = (180, 15, 250, 52)


def poly_mask(size, pts, feather=1.0):
    """An anti-aliased polygon mask, 0..1."""
    w, h = size
    big = Image.new('L', (w * 4, h * 4))
    ImageDraw.Draw(big).polygon([(x * 4, y * 4) for x, y in pts], fill=255)
    m = big.resize((w, h), Image.LANCZOS)
    if feather:
        m = m.filter(ImageFilter.GaussianBlur(feather))
    return np.asarray(m, np.float32) / 255


def brim_mask(rgba, box):
    """Hat-coloured pixels (warm brown, not fur) inside [box]."""
    h, w = rgba.shape[:2]
    m = np.zeros((h, w), np.float32)
    x0, y0, x1, y1 = box
    region = rgba[y0:y1, x0:x1, :3].astype(np.float32) / 255
    r, g, b = region[..., 0], region[..., 1], region[..., 2]
    # Opaque pixels only: drawing a soft outline over itself would thicken it.
    warm = (r - b > 0.12) & (r > g) & (rgba[y0:y1, x0:x1, 3] >= 250)
    m[y0:y1, x0:x1] = warm
    return np.asarray(
        Image.fromarray((m * 255).astype(np.uint8)).filter(
            ImageFilter.GaussianBlur(0.6)
        ),
        np.float32,
    ) / 255 * (rgba[..., 3] >= 250)


def clean(rgba):
    """Zero the colour of fully transparent pixels (keeps the PNGs small)."""
    rgba = rgba.copy()
    rgba[rgba[..., 3] == 0] = 0
    return rgba


def cut(rgba, mask):
    out = rgba.astype(np.float32).copy()
    out[..., 3] *= mask
    return Image.fromarray(clean(out.clip(0, 255).astype(np.uint8)), 'RGBA')


def grow(mask, px):
    """[mask] grown by [px] pixels, with a soft outer edge."""
    hard = (mask > 0.02).astype(np.uint8) * 255
    k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * px + 1, 2 * px + 1))
    grown = cv2.dilate(hard, k).astype(np.float32) / 255
    soft = cv2.GaussianBlur(grown, (0, 0), 0.8)
    return np.maximum(mask, soft)


# The hole painted out of the body is a little bigger than the part, and
# the part's layer a little bigger again, so at rest the layer covers the
# whole filled-in area and Alvie looks exactly as painted.
HOLE_GROW = 1
# Kept small for the tail: its margin is chair, which moves with it.
LAYER_GROW = {'tail': 2, 'ear_left': 3, 'ear_right': 3}


def paint_out(rgba, mask):
    """Fill [mask] (grown by HOLE_GROW) from its surroundings."""
    hole = (grow(mask, HOLE_GROW) > 0.5).astype(np.uint8) * 255
    rgb = cv2.inpaint(rgba[..., :3].copy(), hole, 6, cv2.INPAINT_TELEA)
    alpha = cv2.inpaint(rgba[..., 3].copy(), hole, 6, cv2.INPAINT_TELEA)
    # Where the part had a soft outline against nothing (an ear at the edge
    # of the sprite), leave nothing behind: the part's layer brings the
    # outline with it.
    soft_edge = (hole > 0) & (rgba[..., 3] < 250)
    alpha[soft_edge] = 0
    return np.dstack([rgb, alpha])


def main():
    base = np.array(Image.open(IMG / 'sidekick_alvie.webp').convert('RGBA'))
    size = (base.shape[1], base.shape[0])
    tail = poly_mask(size, TAIL)
    ear_l = poly_mask(size, EAR_LEFT, 0.8)
    ear_r = poly_mask(size, EAR_RIGHT, 0.8)
    brim = np.maximum(brim_mask(base, BRIM_LEFT), brim_mask(base, BRIM_RIGHT))
    # The ears stop where the brim starts (what gets painted out).
    ear_l *= 1 - brim
    ear_r *= 1 - brim

    layers = [
        ('tail', grow(tail, LAYER_GROW['tail'])),
        # The ears keep the brim pixels next to them: at rest they are the
        # same pixels, and the brim layer goes on top anyway.
        ('ear_left', grow(ear_l, LAYER_GROW['ear_left'])),
        ('ear_right', grow(ear_r, LAYER_GROW['ear_right'])),
        ('brim', brim),
    ]
    for name, m in layers:
        cut(base, m).save(IMG / f'sidekick_alvie_{name}.png', optimize=True)
        print('wrote', f'sidekick_alvie_{name}.png')

    holes = np.maximum(tail, np.maximum(ear_l, ear_r))
    for face in ['', '_blink', '_unimpressed']:
        src = np.array(
            Image.open(IMG / f'sidekick_alvie{face}.webp').convert('RGBA')
        )
        body = Image.fromarray(clean(paint_out(src, holes)), 'RGBA')
        body.save(IMG / f'sidekick_alvie_body{face}.png', optimize=True)
        print('wrote', f'sidekick_alvie_body{face}.png')


if __name__ == '__main__':
    main()
