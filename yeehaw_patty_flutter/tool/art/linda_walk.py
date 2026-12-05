#!/usr/bin/env python3
"""Linda's four walk frames, cut from her own sprite.

  python3 tool/art/linda_walk.py

Writes assets/images/encounter_linda_walk_1..4.webp and
encounter_linda_sunglasses_walk_1..4.png (each the size of its pose, so the game draws them in the same box). The game
switches to them automatically once all four exist, and picks the frame
from the distance she has walked (CowGait), so her hooves never skate.

How: the legs and tail are cut out as separate layers, each with some
extra hidden above the cut, and drawn *behind* the body. A leg then swings
from the hip and its hoof lifts on the step; the body covers the seam.
The game adds the body bob, roll and head nod on top.

Cycle (Linda faces left in the art, so "forward" is left):
  1  left hoof up, swinging forward; right leg pushing back
  2  both hooves down, passing
  3  right hoof up, swinging forward; left leg pushing back
  4  both hooves down, passing
"""

from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'assets/images'
# Each pose and the prefix of its walk frames (same pose, same cuts).
VARIANTS = [
    ('encounter_linda', 'encounter_linda_walk'),
    ('encounter_linda_sunglasses', 'encounter_linda_sunglasses_walk'),
]

# Leg boxes (x0, x1, cut y) and the hip pivot for each, in sprite pixels.
LEGS = {
    'left': dict(x0=44, x1=126, cut=446, pivot=(84, 446)),
    'right': dict(x0=204, x1=294, cut=440, pivot=(236, 440)),
}
HIDDEN = 22  # px of each leg kept above the cut, hidden under the body
TAIL = dict(x1=50, top=372, pivot=(40, 380))

# (left angle, left length, right angle, right length, tail angle) per
# frame. Angles in degrees, counter-clockwise (foot moves left = forward).
# A length under 1 bends the leg from the top, lifting the hoof without
# opening a seam at the hip. The tail only swings inward (a clockwise
# swing would push its tip off the edge of the sprite).
FRAMES = [
    (7.0, 0.86, -4.0, 1.0, 7.0),
    (2.5, 1.0, -0.5, 1.0, 4.0),
    (-4.0, 1.0, 7.0, 0.86, 0.0),
    (-0.5, 1.0, 2.5, 1.0, 2.0),
]


def layer_from(src, mask):
    out = np.zeros_like(src)
    out[mask] = src[mask]
    return Image.fromarray(out, 'RGBA')


def swing(img, angle, pivot, length):
    """Shorten the leg toward its hip (hoof up), then swing it from there."""
    w, h = img.size
    big = img.resize((w * 2, h * 2), Image.LANCZOS)
    px, py = pivot[0] * 2, pivot[1] * 2
    if length != 1:
        # Output y maps back to input py + (y - py) / length.
        k = 1 / length
        big = big.transform(
            big.size,
            Image.AFFINE,
            (1, 0, 0, 0, k, py - py * k),
            resample=Image.BICUBIC,
        )
    if angle:
        big = big.rotate(angle, resample=Image.BICUBIC, center=(px, py))
    return big.resize((w, h), Image.LANCZOS)


def main():
    for name, prefix in VARIANTS:
        make(name, prefix)


def make(name, prefix):
    src = np.array(Image.open(OUT / f'{name}.webp').convert('RGBA'))
    h, w = src.shape[:2]
    ys, xs = np.mgrid[0:h, 0:w]
    opaque = src[:, :, 3] > 0

    leg_masks, body_cut = {}, np.zeros((h, w), bool)
    for name, g in LEGS.items():
        cols = (xs >= g['x0']) & (xs <= g['x1'])
        leg_masks[name] = cols & (ys >= g['cut'] - HIDDEN) & opaque
        body_cut |= cols & (ys >= g['cut'])
    tail_mask = (xs <= TAIL['x1']) & (ys >= TAIL['top']) & opaque
    body_cut |= tail_mask

    body = src.copy()
    body[body_cut] = 0
    body = Image.fromarray(body, 'RGBA')
    legs = {n: layer_from(src, m) for n, m in leg_masks.items()}
    tail = layer_from(src, tail_mask)

    for i, (la, ll, ra, rl, ta) in enumerate(FRAMES, start=1):
        frame = Image.new('RGBA', (w, h))
        frame.alpha_composite(swing(tail, ta, TAIL['pivot'], 1.0))
        frame.alpha_composite(swing(legs['left'], la, LEGS['left']['pivot'], ll))
        frame.alpha_composite(
            swing(legs['right'], ra, LEGS['right']['pivot'], rl)
        )
        frame.alpha_composite(body)
        px = np.array(frame)
        px[px[..., 3] == 0] = 0  # keeps the PNG small
        frame = Image.fromarray(px, 'RGBA')
        path = OUT / f'{prefix}_{i}.png'
        frame.save(path, optimize=True)
        print('wrote', path.relative_to(ROOT))


if __name__ == '__main__':
    main()
