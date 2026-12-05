"""Art for the story's twist and its secret final chapter (Chapter 10).

Everything here is built from the supplied paintings and the game's own
sprites, used unchanged (Patty, Alvie, Linda and the tiny aliens keep their
exact designs), plus props drawn in the game's outlined storybook style:

  boss_final_pickle.png        the Final Pickle (Wave 30), shaded to sit
                               with the painted burgers
  ending_linda_desk.jpg        the slow pan across Linda's desk (2064x1152)
  liftoff_sky.jpg              the desert at dusk, for the liftoff shot
  liftoff_tower.png            Corporate Headquarters, with thrusters
  liftoff_flame.png            its exhaust (animated by the game)
  story_mothership.jpg         Chapter 10's opening postcard
  story_containment.jpg        the final reveal
  postcredits_0/1/2.jpg        the drive-thru, a cheeseburger, a blink

    python3 tool/art/twist_art.py
Free tools only: Pillow + numpy.
"""
import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / 'tool' / 'art' / 'src' / 'backdrops'
IMG = ROOT / 'assets' / 'images'
FONTS = ROOT / 'assets' / 'fonts'
INK = (74, 46, 32, 255)
CARD = (640, 1147)


def font(size, name='Rye-Regular.ttf'):
    return ImageFont.truetype(str(FONTS / name), size)


def sprite(name, height, flip=False):
    im = Image.open(IMG / f'{name}.webp').convert('RGBA')
    im = im.resize((max(1, round(im.width * height / im.height)), height), Image.LANCZOS)
    return im.transpose(Image.FLIP_LEFT_RIGHT) if flip else im


def shadow(card, cx, bottom, w, alpha=110):
    sh = Image.new('RGBA', card.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh).ellipse((cx - w / 2, bottom - 10, cx + w / 2, bottom + 10),
                               fill=(30, 18, 10, alpha))
    card.alpha_composite(sh.filter(ImageFilter.GaussianBlur(6)))


def place(card, im, cx, bottom, shade=True):
    x, y = round(cx - im.width / 2), round(bottom - im.height)
    if shade:
        shadow(card, cx, bottom, im.width * 0.76)
    card.alpha_composite(im, (x, y))
    return x, y


def tag(card, box, text, fill=(250, 246, 236, 255), color=(176, 30, 24, 255), size=18,
        rotate=0, face='SpecialElite-Regular.ttf'):
    x0, y0, x1, y1 = box
    layer = Image.new('RGBA', (x1 - x0 + 8, y1 - y0 + 8), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.rounded_rectangle((4, 4, x1 - x0 + 4, y1 - y0 + 4), radius=5, fill=fill,
                        outline=INK, width=3)
    f = font(size, face)
    lines = text.split('\n')
    total = sum(d.textbbox((0, 0), ln, font=f)[3] for ln in lines) + 2 * (len(lines) - 1)
    y = (y1 - y0 + 8 - total) / 2
    for ln in lines:
        b = d.textbbox((0, 0), ln, font=f)
        d.text(((x1 - x0 + 8 - (b[2] - b[0])) / 2, y - b[1]), ln, fill=color, font=f)
        y += b[3] + 2
    if rotate:
        layer = layer.rotate(rotate, resample=Image.BICUBIC, expand=True)
    card.alpha_composite(layer, (x0 - 4, y0 - 4))


def cover(name, size, centering=(0.5, 0.5), folder=SRC):
    im = Image.open(folder / f'{name}.jpg').convert('RGBA')
    return ImageOps.fit(im, size, Image.LANCZOS, centering=centering)


def grade(im, mul=(1, 1, 1), lift=0.0):
    a = np.asarray(im.convert('RGBA'), np.float32)
    a[..., :3] = np.clip(a[..., :3] * np.array(mul, np.float32) + lift * 255, 0, 255)
    return Image.fromarray(a.astype(np.uint8), 'RGBA')


# --------------------------------------------------------------------------
# The Final Pickle
# --------------------------------------------------------------------------

def final_pickle():
    """A giant mutant gherkin with a temper, lit like the painted burgers."""
    S = 2  # supersample
    W, H = 520 * S, 680 * S
    rng = np.random.default_rng(30)
    ys, xs = np.mgrid[0:H, 0:W].astype(np.float32)
    top, bot = 40 * S, 650 * S
    t = np.clip((ys - top) / (bot - top), 0, 1)
    cx = W / 2 + 34 * S * np.sin(np.pi * t) - 17 * S  # a gentle curve
    R = 150 * S
    prof = np.clip(1 - (2 * t - 1) ** 2, 0, 1) ** 0.42
    r = R * prof
    inside = (ys >= top) & (ys <= bot) & (np.abs(xs - cx) < r)
    u = np.where(r > 1, (xs - cx) / np.maximum(r, 1), 0)
    h = np.sqrt(np.clip(1 - u ** 2, 0, 1)) * prof
    # Warts: soft bumps all over, bigger toward the middle.
    for _ in range(95):
        by = rng.uniform(top + 40 * S, bot - 40 * S)
        tt = (by - top) / (bot - top)
        rr = R * max(0.2, (1 - (2 * tt - 1) ** 2)) ** 0.42
        bx = W / 2 + 34 * S * math.sin(math.pi * tt) - 17 * S + rng.uniform(-0.85, 0.85) * rr
        s = rng.uniform(7, 15) * S
        h = h + 0.07 * np.exp(-((xs - bx) ** 2 + (ys - by) ** 2) / (2 * s * s))
    gy, gx = np.gradient(h * 220 * S)
    n = np.stack([-gx, -gy, np.ones_like(h) * 1.0], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    light = np.array([-0.55, -0.65, 0.52], np.float32)
    light /= np.linalg.norm(light)
    lam = np.clip((n * light).sum(-1), 0, 1)
    spec = np.clip((n * np.array([-0.3, -0.5, 0.81], np.float32)).sum(-1), 0, 1) ** 28
    dark = np.array([34, 74, 26], np.float32)
    mid = np.array([92, 146, 52], np.float32)
    lite = np.array([186, 214, 96], np.float32)
    k = lam[..., None]
    col = np.where(k < 0.5, dark + (mid - dark) * (k / 0.5), mid + (lite - mid) * ((k - 0.5) / 0.5))
    # Speckles and a mutant glow along the seams.
    speck = rng.random(h.shape) < 0.004
    col[speck] *= 0.55
    col += spec[..., None] * 140
    rim = np.clip(1 - np.abs(u), 0, 1)
    col *= (0.55 + 0.45 * np.clip(rim * 3, 0, 1))[..., None]
    rgba = np.zeros((H, W, 4), np.float32)
    rgba[..., :3] = np.clip(col, 0, 255)
    rgba[..., 3] = inside * 255
    body = Image.fromarray(rgba.astype(np.uint8), 'RGBA')
    # A soft radioactive halo behind it (no flashing in game: it's static).
    halo = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    a = body.split()[3].filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(26 * S))
    halo.paste((150, 255, 90, 255), (0, 0), a.point(lambda v: int(v * 0.42)))
    out = Image.alpha_composite(halo, body)
    d = ImageDraw.Draw(out)
    # Outline, like everything else that's drawn.
    edge = body.split()[3].filter(ImageFilter.FIND_EDGES).point(lambda v: 255 if v > 40 else 0)
    edge = edge.filter(ImageFilter.MaxFilter(7))
    out.paste((24, 44, 18, 255), (0, 0), edge)
    # The face: two furious eyes and a brow that means business.
    ey = top + 0.26 * (bot - top)
    ecx = W / 2 + 34 * S * math.sin(math.pi * 0.26) - 17 * S
    for side in (-1, 1):
        ex = ecx + side * 70 * S
        er = 50 * S
        d.ellipse((ex - er, ey - er * 1.1, ex + er, ey + er * 1.1), fill=(250, 248, 230, 255),
                  outline=(24, 44, 18, 255), width=6 * S)
        ir = 25 * S
        px = ex - side * 8 * S
        d.ellipse((px - ir, ey - ir + 8 * S, px + ir, ey + ir + 8 * S), fill=(196, 255, 72, 255))
        pr = 12 * S
        d.ellipse((px - pr, ey - pr + 8 * S, px + pr, ey + pr + 8 * S), fill=(12, 14, 10, 255))
        d.ellipse((px - pr - 6 * S, ey - 12 * S, px - pr + 4 * S, ey - 2 * S), fill=(255, 255, 255, 255))
        # Brow: a thick warty slab angled down toward the middle.
        bx0, bx1 = ex - side * 62 * S, ex + side * 50 * S
        d.polygon([(bx0, ey - er * 1.05 - 26 * S), (bx1, ey - er * 1.3 - 40 * S),
                   (bx1, ey - er * 1.3 - 14 * S), (bx0, ey - er * 1.05 + 4 * S)],
                  fill=(40, 84, 30, 255), outline=(24, 44, 18, 255))
    # A grimace.
    my = ey + 115 * S
    d.arc((ecx - 70 * S, my - 30 * S, ecx + 70 * S, my + 40 * S), 200, 340,
          fill=(24, 44, 18, 255), width=9 * S)
    for i in range(5):
        tx = ecx - 52 * S + i * 26 * S
        d.polygon([(tx, my - 8 * S), (tx + 12 * S, my - 8 * S), (tx + 6 * S, my + 10 * S)],
                  fill=(250, 248, 230, 255))
    out = out.resize((W // S, H // S), Image.LANCZOS)
    out.save(IMG / 'boss_final_pickle.png', optimize=True)
    print('boss_final_pickle', out.size)


# --------------------------------------------------------------------------
# The desk (the twist's slow pan)
# --------------------------------------------------------------------------

def polaroid(w, h, inner):
    p = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(p)
    d.rectangle((0, 0, w - 1, h - 1), fill=(250, 248, 240, 255), outline=INK, width=4)
    iw, ih = w - 28, h - 62
    im = ImageOps.fit(inner, (iw, ih), Image.LANCZOS)
    p.alpha_composite(im, (14, 14))
    d.rectangle((14, 14, 14 + iw, 14 + ih), outline=INK, width=3)
    return p


def linda_desk():
    W, H = 2064, 1152
    room = cover('bg_corporate', (W, H), centering=(0.5, 0.28))
    room = grade(room, (0.82, 0.78, 0.74)).filter(ImageFilter.GaussianBlur(2.2))
    c = room.copy()
    d = ImageDraw.Draw(c)
    # Venetian-blind light across the back wall: a private office now.
    blinds = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    bd = ImageDraw.Draw(blinds)
    for y in range(40, 560, 34):
        bd.polygon([(1100, y), (2064, y - 160), (2064, y - 146), (1100, y + 14)],
                   fill=(255, 236, 190, 40))
    c.alpha_composite(blinds)
    # Linda, in the big chair, behind the desk.
    chair = (W / 2 - 230, 170, W / 2 + 230, 880)
    d.rounded_rectangle(chair, radius=90, fill=(96, 34, 30, 255), outline=INK, width=8)
    d.rounded_rectangle((chair[0] + 40, chair[1] + 40, chair[2] - 40, chair[3] - 160),
                        radius=60, fill=(122, 46, 40, 255), outline=INK, width=4)
    linda = sprite('encounter_linda', 760)
    place(c, linda, W / 2, 1030, shade=False)
    d = ImageDraw.Draw(c)
    # The desk: a slab of dark wood across the bottom.
    top_y = 690
    d.polygon([(40, top_y), (W - 40, top_y), (W, top_y + 70), (0, top_y + 70)],
              fill=(120, 66, 36, 255), outline=INK)
    d.line([(40, top_y), (W - 40, top_y)], fill=INK, width=8)
    d.rectangle((0, top_y + 70, W, H), fill=(92, 48, 26, 255), outline=INK, width=8)
    rnd = random.Random(25)
    for _ in range(38):
        y = rnd.uniform(top_y + 90, H - 10)
        x = rnd.uniform(0, W)
        d.arc((x - 220, y - 14, x + 220, y + 14), 190, 350, fill=(70, 36, 20, 255), width=3)
    for x in (300, W - 300):
        d.rectangle((x - 120, top_y + 140, x + 120, top_y + 330), outline=(62, 30, 16, 255), width=6)
        d.ellipse((x - 14, top_y + 226, x + 14, top_y + 254), fill=(214, 172, 70, 255),
                  outline=INK, width=3)
    # Brass nameplate.
    plate = (W / 2 - 230, top_y + 92, W / 2 + 230, top_y + 168)
    d.rounded_rectangle(plate, radius=8, fill=(214, 176, 82, 255), outline=INK, width=5)
    f = font(46)
    tb = d.textbbox((0, 0), 'LINDA, CEO', font=f)
    d.text((W / 2 - (tb[2] - tb[0]) / 2, plate[1] + 12), 'LINDA, CEO', fill=INK, font=f)
    surf = top_y + 30  # where things sit

    # 1. Blueprints: the mutant cheeseburger, rev. 7.
    bp = Image.new('RGBA', (430, 300), (0, 0, 0, 0))
    bd = ImageDraw.Draw(bp)
    bd.rectangle((0, 0, 429, 299), fill=(38, 92, 168, 255), outline=INK, width=5)
    for gx in range(0, 430, 26):
        bd.line([(gx, 0), (gx, 299)], fill=(70, 120, 190, 255), width=1)
    for gy in range(0, 300, 26):
        bd.line([(0, gy), (429, gy)], fill=(70, 120, 190, 255), width=1)
    wl = (236, 244, 255, 255)
    bd.arc((95, 40, 335, 190), 180, 360, fill=wl, width=5)
    bd.line([(95, 115), (335, 115)], fill=wl, width=5)
    bd.rounded_rectangle((90, 128, 340, 158), radius=12, outline=wl, width=4)
    bd.rounded_rectangle((100, 168, 330, 200), radius=14, outline=wl, width=4)
    for ex in (170, 260):  # it has eyes, on paper
        bd.ellipse((ex - 14, 70, ex + 14, 98), outline=wl, width=4)
        bd.ellipse((ex - 4, 80, ex + 6, 90), fill=wl)
    bd.line([(60, 230), (370, 230)], fill=wl, width=2)
    bd.text((60, 240), 'MUTANT CHEESEBURGER  REV.7', fill=wl, font=font(22, 'SpecialElite-Regular.ttf'))
    bd.text((60, 268), 'PROPERTY OF CORPORATE', fill=wl, font=font(18, 'SpecialElite-Regular.ttf'))
    c.alpha_composite(bp.rotate(4, expand=True, resample=Image.BICUBIC), (70, surf - 250))

    # 2. Photos of the original UFO.
    sky = Image.new('RGBA', (300, 260), (120, 150, 190, 255))
    ufo = sprite('encounter_ufo', 120)
    sky.alpha_composite(ufo, (150 - ufo.width // 2, 70))
    p1 = polaroid(250, 270, grade(sky, (1.05, 1.0, 0.85)))
    ImageDraw.Draw(p1).text((24, 222), 'PICKUP 1', fill=INK, font=font(24, 'SpecialElite-Regular.ttf'))
    c.alpha_composite(p1.rotate(-9, expand=True, resample=Image.BICUBIC), (520, surf - 280))
    p2 = polaroid(230, 250, grade(sky, (0.9, 0.95, 1.1)))
    ImageDraw.Draw(p2).text((22, 204), 'ON TIME', fill=INK, font=font(24, 'SpecialElite-Regular.ttf'))
    c.alpha_composite(p2.rotate(7, expand=True, resample=Image.BICUBIC), (700, surf - 230))

    # 3. Employee records: Patty and Alvie.
    for i, (who, spr, stampt) in enumerate((('PATTY', 'patty_idle', 'WRITE UP'),
                                            ('ALVIE', 'sidekick_alvie', 'RAISE: DENIED'))):
        fx = 1240 + i * 190
        fol = Image.new('RGBA', (250, 300), (0, 0, 0, 0))
        fd = ImageDraw.Draw(fol)
        fd.rounded_rectangle((0, 24, 249, 299), radius=6, fill=(226, 186, 110, 255), outline=INK, width=4)
        fd.rounded_rectangle((20, 0, 130, 40), radius=6, fill=(226, 186, 110, 255), outline=INK, width=4)
        fd.text((30, 6), who, fill=INK, font=font(22, 'SpecialElite-Regular.ttf'))
        fd.rectangle((18, 50, 231, 286), fill=(250, 248, 240, 255), outline=INK, width=3)
        face = sprite(spr, 150)
        fol.alpha_composite(face, (125 - face.width // 2, 60))
        for ly in range(222, 280, 14):
            fd.line([(34, ly), (214, ly)], fill=(150, 140, 130, 255), width=2)
        st = Image.new('RGBA', (220, 60), (0, 0, 0, 0))
        sd = ImageDraw.Draw(st)
        sd.rectangle((2, 2, 217, 57), outline=(200, 30, 24, 230), width=5)
        sf = font(26 if len(stampt) < 10 else 20)
        tb = sd.textbbox((0, 0), stampt, font=sf)
        sd.text(((220 - (tb[2] - tb[0])) / 2, 12), stampt, fill=(200, 30, 24, 230), font=sf)
        fol.alpha_composite(st.rotate(-14, expand=True, resample=Image.BICUBIC), (10, 150))
        c.alpha_composite(fol.rotate(-5 + i * 9, expand=True, resample=Image.BICUBIC),
                          (fx, surf - 285))

    # 5. A framed photo: Linda shaking hands with the alien commander.
    fr = Image.new('RGBA', (270, 330), (0, 0, 0, 0))
    frd = ImageDraw.Draw(fr)
    frd.rectangle((0, 0, 269, 329), fill=(206, 160, 60, 255), outline=INK, width=5)
    frd.rectangle((22, 22, 247, 262), fill=(220, 214, 200, 255), outline=INK, width=4)
    ph = Image.new('RGBA', (225, 240), (170, 200, 220, 255))
    ld = sprite('encounter_linda_sunglasses', 210)
    ph.alpha_composite(ld, (-10, 30))
    cmd = sprite('alien_think', 175, flip=True)
    ph.alpha_composite(cmd, (140, 65))
    pd = ImageDraw.Draw(ph)
    pd.ellipse((164, 160, 196, 176), fill=(214, 40, 40, 255), outline=INK)  # the commander's sash pin
    pd.ellipse((112, 140, 140, 162), fill=(170, 200, 120, 255), outline=INK, width=2)  # handshake
    fr.alpha_composite(ph, (22, 22))
    frd.text((48, 276), 'Q3 PARTNERSHIP', fill=INK, font=font(24, 'SpecialElite-Regular.ttf'))
    c.alpha_composite(fr.rotate(3, expand=True, resample=Image.BICUBIC), (1600, surf - 345))

    # 4. A jar. One pickle. Classified.
    jar = Image.new('RGBA', (220, 280), (0, 0, 0, 0))
    jd = ImageDraw.Draw(jar)
    jd.rounded_rectangle((10, 40, 210, 275), radius=36, fill=(210, 236, 240, 90), outline=INK, width=5)
    jd.rectangle((30, 14, 190, 48), fill=(196, 160, 70, 255), outline=INK, width=5)
    pk = Image.open(IMG / 'boss_final_pickle.webp').convert('RGBA')
    pk = pk.resize((int(pk.width * 150 / pk.height), 150), Image.LANCZOS)
    jar.alpha_composite(pk, (110 - pk.width // 2, 92))
    jd = ImageDraw.Draw(jar)
    jd.rectangle((26, 190, 194, 240), fill=(250, 246, 236, 255), outline=INK, width=3)
    jd.text((40, 200), 'CLASSIFIED', fill=(176, 30, 24, 255), font=font(26, 'SpecialElite-Regular.ttf'))
    jd.line([(40, 60), (40, 250)], fill=(255, 255, 255, 140), width=8)  # glass shine
    c.alpha_composite(jar, (1838, surf - 250))

    # The button under the desk (seen later, pressed).
    c.convert('RGB').save(IMG / 'ending_linda_desk.jpg', quality=84, optimize=True)
    print('ending_linda_desk', c.size)


# --------------------------------------------------------------------------
# Liftoff
# --------------------------------------------------------------------------

def liftoff():
    W, H = 828, 1484
    sky = Image.new('RGBA', (W, H))
    d = ImageDraw.Draw(sky)
    for y in range(H):
        t = y / H
        c0, c1 = (54, 62, 118), (246, 168, 102)
        c = tuple(int(a + (b - a) * min(1, t * 1.25)) for a, b in zip(c0, c1))
        d.line([(0, y), (W, y)], fill=c + (255,))
    rnd = random.Random(58)
    for _ in range(60):
        x, y = rnd.uniform(0, W), rnd.uniform(0, H * 0.4)
        r = rnd.uniform(1, 2.4)
        d.ellipse((x - r, y - r, x + r, y + r), fill=(255, 250, 230, 200))
    gy = int(H * 0.8)
    for (x0, w, hgt) in ((-40, 300, 120), (230, 260, 80), (520, 360, 150)):
        d.polygon([(x0, gy), (x0 + 40, gy - hgt), (x0 + w - 40, gy - hgt), (x0 + w, gy)],
                  fill=(170, 96, 70, 255), outline=INK)
    d.rectangle((0, gy, W, H), fill=(214, 160, 104, 255))
    d.line([(0, gy), (W, gy)], fill=INK, width=6)
    for k in range(-6, 7):
        d.line([(W / 2 + k * 30, gy), (W / 2 + k * 150, H)], fill=(196, 140, 90, 255), width=3)
    # The launch pad scorch and the empty parking lot.
    d.ellipse((W / 2 - 230, gy + 60, W / 2 + 230, gy + 150), fill=(150, 104, 70, 255))
    sky.convert('RGB').save(IMG / 'liftoff_sky.jpg', quality=85, optimize=True)

    tw, th = 460, 980
    tower = Image.new('RGBA', (tw, th), (0, 0, 0, 0))
    t = ImageDraw.Draw(tower)
    body = (40, 120, tw - 40, th - 120)
    t.rectangle(body, fill=(214, 206, 188, 255), outline=INK, width=8)
    for row in range(14):
        for col in range(5):
            x0 = body[0] + 28 + col * 72
            y0 = body[1] + 30 + row * 52
            lit = (row * 7 + col * 3) % 5 != 0
            t.rectangle((x0, y0, x0 + 48, y0 + 34),
                        fill=(255, 222, 140, 255) if lit else (90, 110, 140, 255),
                        outline=INK, width=3)
    # The crest on the roof.
    t.ellipse((tw / 2 - 110, 0, tw / 2 + 110, 150), fill=(232, 186, 66, 255), outline=INK, width=8)
    t.arc((tw / 2 - 70, 30, tw / 2 + 70, 120), 180, 360, fill=INK, width=8)
    t.line([(tw / 2 - 70, 78), (tw / 2 + 70, 78)], fill=INK, width=8)
    t.text((tw / 2 - 60, 88), 'CORP', fill=INK, font=font(34))
    # The front door (where a very small alien is headed).
    door = (tw / 2 - 50, th - 230, tw / 2 + 50, th - 120)
    t.rectangle(door, fill=(70, 50, 40, 255), outline=INK, width=6)
    t.polygon([(door[0], th - 120), (door[2], th - 120), (door[2] + 60, th - 86), (door[0] - 60, th - 86)],
              fill=(150, 150, 156, 255), outline=INK)
    # Thrusters.
    for x in (90, tw / 2, tw - 90):
        t.polygon([(x - 46, th - 120), (x + 46, th - 120), (x + 66, th - 40), (x - 66, th - 40)],
                  fill=(110, 112, 120, 255), outline=INK)
        t.line([(x - 56, th - 80), (x + 56, th - 80)], fill=INK, width=4)
    tower.save(IMG / 'liftoff_tower.png', optimize=True)

    fw, fh = 460, 360
    flame = Image.new('RGBA', (fw, fh), (0, 0, 0, 0))
    f = ImageDraw.Draw(flame)
    for x in (90, fw / 2, fw - 90):
        f.polygon([(x - 60, 0), (x + 60, 0), (x, fh)], fill=(255, 150, 60, 230))
        f.polygon([(x - 36, 0), (x + 36, 0), (x, fh * 0.7)], fill=(255, 224, 120, 240))
        f.polygon([(x - 16, 0), (x + 16, 0), (x, fh * 0.4)], fill=(255, 255, 230, 255))
    flame = flame.filter(ImageFilter.GaussianBlur(3))
    flame.save(IMG / 'liftoff_flame.png', optimize=True)
    print('liftoff layers')


# --------------------------------------------------------------------------
# Story cards
# --------------------------------------------------------------------------

def story_mothership():
    c = cover('bg_mothership', CARD, folder=SRC)
    # The aliens, at work: one at the radar, one at the switches.
    place(c, sprite('alien_think', 118), 470, 610)
    place(c, sprite('alien_walk', 112, flip=True), 330, 640)
    # The smallest one, floating. Zero gravity was his idea.
    tumble = sprite('alien_tumble', 104).rotate(28, expand=True, resample=Image.BICUBIC)
    c.alpha_composite(tumble, (360, 300))
    # Patty's hat drifts by too.
    hat = sprite('ui_cowboy_hat_life', 70).rotate(-18, expand=True, resample=Image.BICUBIC)
    c.alpha_composite(hat, (190, 420))
    # Patty and Alvie: this is a lot.
    place(c, sprite('patty_idle', 330), 200, 1100)
    place(c, sprite('sidekick_alvie', 200, flip=True), 470, 1110)
    tag(c, (40, 60, 220, 120), 'AREA 58', size=30, color=(20, 60, 140, 255), rotate=-4)
    return c


def story_containment():
    c = cover('bg_mothership_breach', CARD, folder=SRC)
    # Pickle chunks from the Final Pickle.
    rnd = random.Random(3)
    chip = sprite('flying_pickle', 40)
    for _ in range(9):
        c.alpha_composite(chip.rotate(rnd.uniform(0, 360), expand=True),
                          (int(rnd.uniform(60, 560)), int(rnd.uniform(760, 1000))))
    # Linda, by the broken tank, holding the clipboard she always had.
    linda = sprite('encounter_linda', 380)
    x, y = place(c, linda, 400, 1000)
    tag(c, (x + 150, y + 190, x + 300, y + 250), 'CONTAINMENT\nLEAD', size=15,
        color=(20, 90, 40, 255), rotate=-5)
    place(c, sprite('patty_idle', 300), 150, 1120)
    place(c, sprite('sidekick_alvie', 170, flip=True), 560, 1130)
    for i, cx in enumerate((260, 300, 330)):
        place(c, sprite(['alien_think', 'alien_walk', 'alien_getup'][i], 86), cx, 980)
    return c


# --------------------------------------------------------------------------
# Post-credits: the drive-thru, one cheeseburger, a blink
# --------------------------------------------------------------------------

def postcredits():
    base = cover('bg_desert_sunset', CARD, centering=(0.5, 0.5), folder=SRC)
    base = grade(base, (0.78, 0.72, 0.8)).filter(ImageFilter.GaussianBlur(1.5))
    place(base, sprite('patty_idle', 660), 190, 1150, shade=False)
    d = ImageDraw.Draw(base)
    # A picnic table across the front, planks toward the camera.
    top = 880
    d.polygon([(0, top + 30), (640, top), (640, 1147), (0, 1147)], fill=(170, 110, 64, 255))
    for y in range(top + 40, 1147, 58):
        d.line([(0, y + 30), (640, y)], fill=(122, 74, 40, 255), width=4)
    d.line([(0, top + 30), (640, top)], fill=INK, width=6)
    # The wrapper and the burger.
    d.polygon([(220, top + 40), (600, top + 10), (630, top + 90), (250, top + 120)],
              fill=(244, 236, 216, 255), outline=INK)
    burger = sprite('burger_classic', 300)
    bx, by = 430 - burger.width // 2, top + 80 - burger.height
    shadow(base, 430, top + 70, burger.width * 0.8, alpha=140)
    base.alpha_composite(burger, (bx, by))
    frames = []
    for k in range(3):
        f = base.copy()
        fd = ImageDraw.Draw(f)
        eyes = [(bx + burger.width * 0.38, by + burger.height * 0.2),
                (bx + burger.width * 0.6, by + burger.height * 0.18)]
        for (ex, ey) in eyes:
            if k == 1:  # mid-blink: lids shut
                fd.arc((ex - 28, ey - 14, ex + 28, ey + 18), 20, 160, fill=(40, 20, 10, 255), width=6)
            elif k == 2:  # wide awake
                fd.ellipse((ex - 27, ey - 30, ex + 27, ey + 30), fill=(252, 250, 240, 255),
                           outline=(40, 20, 10, 255), width=4)
                fd.ellipse((ex - 11, ey - 8, ex + 11, ey + 14), fill=(20, 14, 10, 255))
                fd.ellipse((ex - 8, ey - 6, ex - 2, ey), fill=(255, 255, 255, 255))
        frames.append(f)
    for k, f in enumerate(frames):
        f.convert('RGB').save(IMG / f'postcredits_{k}.jpg', quality=84, optimize=True)
    print('postcredits x3')


def finish(card, name):
    card.convert('RGB').save(IMG / f'{name}.jpg', quality=85, optimize=True)
    print(name)


if __name__ == '__main__':
    final_pickle()
    linda_desk()
    liftoff()
    finish(story_mothership(), 'story_mothership')
    finish(story_containment(), 'story_containment')
    postcredits()
