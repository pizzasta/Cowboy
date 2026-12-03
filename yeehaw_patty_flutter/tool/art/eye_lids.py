"""Paints closed (blink) and half-lidded eyes onto a character sprite.

Free tools only (Pillow). The lid is the character's own skin or fur, slid
down from just above each eye and evened out, with a lash line on top.

  python3 tool/art/eye_lids.py SRC BLINK_OUT [HALF_OUT] \
      --eyes "x,y,rx,ry;x,y,rx,ry" [--even 0.55] [--from below]
"""
import argparse
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance, ImageChops
ap = argparse.ArgumentParser()
ap.add_argument('src')
ap.add_argument('blink')
ap.add_argument('half', nargs='?')
ap.add_argument('--eyes', required=True)
ap.add_argument('--even', type=float, default=0.55)
ap.add_argument('--from', dest='src_side', choices=['above', 'below'],
                default='above', help='where the lid skin comes from')
args = ap.parse_args()
im = Image.open(args.src).convert('RGBA')
W, H = im.size
EYES = []
for e in args.eyes.split(';'):
    x, y, rx, ry = map(float, e.split(','))
    EYES.append(((x, y), rx, ry))

def lids(level):
    out = im.copy()
    for (cx, cy), rx, ry in EYES:
        top = cy - ry - 1.5
        line_y = top + (2 * ry + 3) * (1.0 if level >= 1 else 0.52)
        # Fur from just above the eye, slid down over it, a touch darker.
        lift = int(2 * ry + 5) * (1 if args.src_side == 'above' else -1)
        patch = im.crop((0, 0, W, H)).transform(
            (W, H), Image.AFFINE, (1, 0, 0, 0, 1, -lift))
        patch = ImageEnhance.Brightness(patch).enhance(0.9)
        sy = cy - ry - 3 if args.src_side == 'above' else cy + ry + 5
        ring = [im.getpixel((int(cx + dx), int(sy - dy))) for dx in range(-8, 9) for dy in range(0, 5)]
        avg = tuple(sorted(c[i] for c in ring)[len(ring) * 3 // 5] for i in range(3))
        patch = Image.blend(patch, Image.new('RGBA', (W, H), avg + (255,)), args.even)
        # Lid shape: the eye's ellipse (a bit larger), cut at line_y.
        S = 4
        m = Image.new('L', (W * S, H * S), 0)
        md = ImageDraw.Draw(m)
        md.ellipse([(cx - rx - 1.6) * S, (top - 0.5) * S,
                    (cx + rx + 1.6) * S, (cy + ry + 1.8) * S], fill=255)
        if level < 1:
            # Droopy, slightly sloping upper lid (unimpressed).
            md.rectangle([0, line_y * S, W * S, H * S], fill=0)
        m = m.resize((W, H), Image.LANCZOS).filter(ImageFilter.GaussianBlur(0.6))
        out.paste(patch, (0, 0), m)
        ink = Image.new('RGBA', (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(ink)
        if level >= 1:
            # Closed: a soft lash curve in the lower half, and a shadow crease.
            box = [cx - rx * 0.95, cy - ry * 0.55, cx + rx * 0.95, cy + ry * 0.5]
            d.arc(box, 15, 165, fill=(45, 30, 22, 235), width=2)
            d.arc([box[0] + 1, box[1] - 4, box[2] - 1, box[3] - 4], 25, 155,
                  fill=(60, 40, 30, 70), width=2)
            out = Image.alpha_composite(out, ink.filter(ImageFilter.GaussianBlur(0.3)))
        else:
            # The lid's edge: a dark lash line with a soft shadow below it.
            d.line([(cx - rx - 0.6, line_y), (cx + rx + 0.6, line_y - 0.6)],
                   fill=(40, 26, 20, 240), width=2)
            d.line([(cx - rx + 1, line_y + 1.6), (cx + rx - 1, line_y + 1.2)],
                   fill=(20, 12, 8, 80), width=2)
        out = Image.alpha_composite(out, ink.filter(ImageFilter.GaussianBlur(0.3)))
    return out

lids(1).save(args.blink, optimize=True)
if args.half:
    lids(0.5).save(args.half, optimize=True)
