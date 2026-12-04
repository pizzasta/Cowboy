"""Stand-in painting for the Burger Factory (Chapter 8).

No illustrated factory was supplied with the expansion art, so this draws one
in the same warm, outlined storybook look as the other backdrops: condiment
tanks, pipes and gauges on the back wall, a conveyor and pickle barrels at
the edges, and a calm concrete floor down the middle for the burgers.

Drop an illustrated `bg_factory.jpg` into tool/art/src/backdrops/ to replace
it; declutter_backdrops.py then makes the in-game version.

    python3 tool/art/factory_backdrop.py
Free tools only: Pillow + numpy.
"""
import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'tool' / 'art' / 'src' / 'backdrops' / 'bg_factory.jpg'
SIZE = (828, 1484)  # same as the other expansion backdrops
FONT = ROOT / 'assets' / 'fonts'

W, H = 1200, 2150
HORIZON = 0.47  # back wall meets the floor
VX = 0.5  # where the floor lines meet
INK = (74, 46, 32)
LINE = 5

rng = random.Random(57)


def font(size):
    for name in ('Rye-Regular.ttf', 'SpecialElite-Regular.ttf'):
        p = FONT / name
        if p.exists():
            return ImageFont.truetype(str(p), size)
    return ImageFont.load_default()


def vgrad(d, box, top, bottom):
    x0, y0, x1, y1 = box
    for y in range(int(y0), int(y1)):
        t = (y - y0) / max(1, y1 - y0)
        c = tuple(int(a + (b - a) * t) for a, b in zip(top, bottom))
        d.line([(x0, y), (x1, y)], fill=c)


def outlined(d, shape, box, fill, width=LINE, **kw):
    getattr(d, shape)(box, fill=fill, outline=INK, width=width, **kw)


def draw():
    img = Image.new('RGB', (W, H), (240, 220, 190))
    d = ImageDraw.Draw(img)
    hy = int(H * HORIZON)
    # --- ceiling and back wall ------------------------------------------
    vgrad(d, (0, 0, W, int(H * .12)), (120, 92, 74), (150, 118, 92))
    vgrad(d, (0, int(H * .12), W, hy), (224, 196, 160), (206, 172, 136))
    # Brick courses, faint.
    for row, y in enumerate(range(int(H * .12), hy, 34)):
        d.line([(0, y), (W, y)], fill=(196, 160, 126), width=2)
        off = 0 if row % 2 else 40
        for x in range(off, W, 80):
            d.line([(x, y), (x, y + 34)], fill=(198, 163, 130), width=2)
    # Roof trusses.
    for x in range(-100, W + 200, 300):
        d.line([(x, 0), (x + 150, int(H * .12))], fill=INK, width=8)
        d.line([(x + 300, 0), (x + 150, int(H * .12))], fill=INK, width=8)
    d.line([(0, int(H * .12)), (W, int(H * .12))], fill=INK, width=10)
    # High windows: evening light.
    for i, x in enumerate(range(90, W - 100, 260)):
        box = (x, int(H * .15), x + 170, int(H * .23))
        outlined(d, 'rectangle', box, (255, 214, 150))
        d.line([(x + 85, box[1]), (x + 85, box[3])], fill=INK, width=4)
        d.line([(x, (box[1] + box[3]) // 2), (x + 170, (box[1] + box[3]) // 2)],
               fill=INK, width=4)
    # Hanging lamps.
    for x in (W * .22, W * .5, W * .78):
        d.line([(x, 0), (x, H * .1)], fill=INK, width=4)
        outlined(d, 'pieslice', (x - 60, H * .085, x + 60, H * .135), (92, 120, 110),
                 start=180, end=360)
        d.ellipse((x - 18, H * .105, x + 18, H * .13), fill=(255, 236, 170))
    # --- the tanks ------------------------------------------------------------
    tanks = [
        (W * .03, 'KETCHUP', (205, 64, 46)),
        (W * .27, 'MUSTARD', (232, 182, 48)),
        (W * .51, 'MAYO', (240, 230, 200)),
        (W * .75, 'SECRET SAUCE', (232, 132, 70)),
    ]
    for x, label, col in tanks:
        tw, top, bottom = W * .22, H * .245, hy - 30
        outlined(d, 'rounded_rectangle', (x, top, x + tw, bottom), col, radius=40)
        hi = tuple(min(255, c + 40) for c in col)
        d.rounded_rectangle((x + 18, top + 30, x + 44, bottom - 40), radius=12, fill=hi)
        for yy in (top + 70, bottom - 70):
            d.line([(x, yy), (x + tw, yy)], fill=INK, width=4)
        f = font(30 if len(label) > 8 else 40)
        tb = d.textbbox((0, 0), label, font=f)
        lw, lh = tb[2] - tb[0], tb[3] - tb[1]
        plate = (x + tw / 2 - lw / 2 - 14, top + 110, x + tw / 2 + lw / 2 + 14,
                 top + 126 + lh)
        outlined(d, 'rectangle', plate, (250, 238, 210), width=4)
        d.text((plate[0] + 14, plate[1] + 6), label, fill=INK, font=f)
        # Pressure gauge: every needle somewhere it shouldn't be.
        gx, gy, r = x + tw * .7, bottom - 130, 34
        outlined(d, 'ellipse', (gx - r, gy - r, gx + r, gy + r), (250, 246, 232), width=4)
        d.arc((gx - r + 8, gy - r + 8, gx + r - 8, gy + r - 8), 300, 30,
              fill=(200, 50, 40), width=6)
        a = math.radians(rng.choice((-20, 10, 35)))
        d.line([(gx, gy), (gx + math.cos(a) * r * .8, gy + math.sin(a) * r * .8)],
               fill=INK, width=4)
    # Pipes across the wall.
    for y, c in ((H * .235, (150, 150, 140)), (H * .43, (176, 120, 80))):
        outlined(d, 'rectangle', (0, y, W, y + 22), c, width=4)
        for x in range(60, W, 210):
            outlined(d, 'rectangle', (x, y - 6, x + 18, y + 28), c, width=3)
    # Signs.
    f = font(28)
    sign = (W * .36, H * .36, W * .64, H * .405)
    outlined(d, 'rectangle', sign, (250, 240, 214), width=4)
    d.text((sign[0] + 16, sign[1] + 10), 'DAYS WITHOUT', fill=INK, font=f)
    d.text((sign[0] + 16, sign[1] + 44), 'AN INCIDENT:', fill=INK, font=f)
    d.text((sign[2] - 66, sign[1] + 18), '0', fill=(200, 50, 40), font=font(58))
    # --- floor --------------------------------------------------------------
    vgrad(d, (0, hy, W, H), (196, 182, 160), (170, 152, 128))
    d.line([(0, hy), (W, hy)], fill=INK, width=8)
    vx = W * VX
    # Seams converging on the vanishing point.
    for k in range(-14, 15):
        xb = vx + k * 190
        d.line([(vx + k * 18, hy), (xb, H)], fill=(150, 134, 110), width=3)
    y = hy
    step = 16
    while y < H:
        d.line([(0, y), (W, y)], fill=(156, 140, 116), width=2)
        step *= 1.22
        y += step
    # Yellow safety lane down the middle (the burgers' road).
    for side in (-1, 1):
        pts = [(vx + side * 26, hy), (vx + side * 420, H)]
        d.line(pts, fill=(232, 190, 60), width=14)
        d.line(pts, fill=INK, width=2)
    # --- edges: conveyor (right), pickle barrels and crates (left) -----------
    # Conveyor belt receding along the right wall.
    belt = [(W * .74, hy + 40), (W * .86, hy + 40), (W * 1.05, H * .78), (W * .80, H * .78)]
    outlined(d, 'polygon', belt, (90, 92, 98), width=6)
    for t in np.linspace(0, 1, 14):
        xa = W * .74 + (W * .80 - W * .74) * t
        xb = W * .86 + (W * 1.05 - W * .86) * t
        yy = hy + 40 + (H * .78 - hy - 40) * t
        d.line([(xa, yy), (xb, yy)], fill=(60, 62, 66), width=3)
    outlined(d, 'polygon', [(W * .80, H * .78), (W * 1.05, H * .78), (W * 1.05, H * .81),
                            (W * .80, H * .81)], (200, 160, 60), width=5)
    # Burger buns riding the belt (props, not targets).
    for t in (0.2, 0.45, 0.72):
        cx = W * .80 + (W * .955 - W * .80) * t
        cy = hy + 40 + (H * .78 - hy - 40) * t - 18 - 26 * t
        r = 20 + 30 * t
        outlined(d, 'pieslice', (cx - r, cy - r * .8, cx + r, cy + r * .8),
                 (222, 152, 76), start=180, end=360, width=4)
        outlined(d, 'rectangle', (cx - r, cy, cx + r, cy + r * .22), (120, 70, 40), width=3)
    # Pickle barrels.
    for (bx, by, s) in ((W * .02, H * .58, 1.0), (W * .14, H * .63, 1.15),
                        (-W * .02, H * .7, 1.35)):
        bw, bh = 150 * s, 190 * s
        outlined(d, 'rounded_rectangle', (bx, by, bx + bw, by + bh), (138, 96, 58),
                 radius=int(30 * s), width=6)
        for yy in (by + bh * .2, by + bh * .8):
            d.line([(bx, yy), (bx + bw, yy)], fill=(70, 70, 70), width=int(9 * s))
        f = font(int(26 * s))
        d.text((bx + bw * .14, by + bh * .4), 'PICKLES', fill=(92, 150, 60), font=f)
    # Crates bottom corners.
    for (cx, cy, s) in ((W * .74, H * .86, 1.3), (W * .88, H * .9, 1.6), (-W * .03, H * .88, 1.5)):
        cw = 170 * s
        outlined(d, 'rectangle', (cx, cy, cx + cw, cy + cw * .75), (186, 134, 80), width=6)
        d.line([(cx, cy), (cx + cw, cy + cw * .75)], fill=INK, width=5)
        d.line([(cx + cw, cy), (cx, cy + cw * .75)], fill=INK, width=5)
    return img


def finish(img):
    a = np.asarray(img, np.float32) / 255
    # Paper grain and a warm evening grade, like the painted backdrops.
    noise = np.random.default_rng(7).normal(0, .018, a.shape[:2])[..., None]
    a = a + noise
    a = a * np.array([1.03, 0.99, 0.93], np.float32)
    v = ((np.arange(H) + .5) / H)[:, None, None]
    u = ((np.arange(W) + .5) / W)[None, :, None]
    vignette = 1 - .16 * (((u - .5) * 1.6) ** 2 + ((v - .55) * 1.1) ** 2)
    a = a * vignette
    out = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))
    return out.filter(ImageFilter.GaussianBlur(0.6))


if __name__ == '__main__':
    OUT.parent.mkdir(parents=True, exist_ok=True)
    finish(draw()).resize(SIZE, Image.LANCZOS).save(OUT, quality=90)
    print(OUT)
