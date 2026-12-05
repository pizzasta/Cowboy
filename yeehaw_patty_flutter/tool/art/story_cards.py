"""Story postcards for the extended story (Chapters 6-9).

Each card is the place's own painting with the cast composited in from the
game's sprites, unchanged (Linda, Alvie and the tiny aliens keep their exact
designs), plus a few hand-drawn props in the game's outlined style. The Motel
card (Chapter 5) is the supplied illustration, resized to match.

    python3 tool/art/story_cards.py
Free tools only: Pillow.
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / 'tool' / 'art' / 'src' / 'backdrops'
IMG = ROOT / 'assets' / 'images'
FONTS = ROOT / 'assets' / 'fonts'
W, H = 640, 1147
INK = (74, 46, 32, 255)


def font(size, name='Rye-Regular.ttf'):
    return ImageFont.truetype(str(FONTS / name), size)


def base(name):
    return Image.open(SRC / f'{name}.jpg').convert('RGBA').resize((W, H), Image.LANCZOS)


def sprite(name, height, flip=False):
    im = Image.open(IMG / f'{name}.webp').convert('RGBA')
    im = im.resize((round(im.width * height / im.height), height), Image.LANCZOS)
    return im.transpose(Image.FLIP_LEFT_RIGHT) if flip else im


def place(card, im, cx, bottom, shadow=True):
    """Stands [im] with its feet at (cx, bottom), on a soft contact shadow."""
    x, y = round(cx - im.width / 2), round(bottom - im.height)
    if shadow:
        sh = Image.new('RGBA', card.size, (0, 0, 0, 0))
        ImageDraw.Draw(sh).ellipse(
            (cx - im.width * 0.38, bottom - 10, cx + im.width * 0.38, bottom + 10),
            fill=(30, 18, 10, 110),
        )
        card.alpha_composite(sh.filter(ImageFilter.GaussianBlur(6)))
    card.alpha_composite(im, (x, y))
    return x, y


def tag(card, box, text, fill=(250, 246, 236, 255), color=(176, 30, 24, 255), size=18,
        rotate=0):
    """A little outlined label (name tag, badge, sign)."""
    x0, y0, x1, y1 = box
    layer = Image.new('RGBA', (x1 - x0 + 8, y1 - y0 + 8), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.rounded_rectangle((4, 4, x1 - x0 + 4, y1 - y0 + 4), radius=5, fill=fill,
                        outline=INK, width=3)
    f = font(size, 'SpecialElite-Regular.ttf')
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


def grocery():
    c = base('bg_grocery')
    d = ImageDraw.Draw(c)
    # The claw machine (left): an alien inside, again.
    m = (36, 520, 236, 830)
    d.rounded_rectangle(m, radius=10, fill=(214, 64, 70, 255), outline=INK, width=5)
    glass = (56, 540, 216, 720)
    d.rectangle(glass, fill=(196, 232, 246, 255), outline=INK, width=4)
    d.line((136, 540, 136, 610), fill=INK, width=4)
    d.arc((112, 600, 160, 650), 200, 340, fill=INK, width=5)
    inside = sprite('alien_think', 92)
    c.alpha_composite(inside, (110, 624))
    d.rectangle((60, 740, 212, 806), fill=(244, 206, 80, 255), outline=INK, width=4)
    d.text((76, 752), 'CLAW', fill=INK, font=font(34))
    # Alvie, self-appointed manager, at the register.
    alvie = sprite('sidekick_alvie', 230)
    x, y = place(c, alvie, 470, 560)
    tag(c, (x + 70, y + 130, x + 190, y + 172), 'MANAGER', size=20)
    # An alien rides the checkout conveyor.
    place(c, sprite('alien_walk', 110), 250, 478, shadow=False)
    # Linda shops calmly.
    place(c, sprite('encounter_linda_sunglasses', 330, flip=True), 430, 1080)
    return c


def area57():
    c = base('bg_area57')
    # The smallest alien tries the scanner by the gate.
    place(c, sprite('alien_trip', 120), 470, 760)
    # The others take notes.
    place(c, sprite('alien_think', 120), 150, 840)
    place(c, sprite('alien_walk', 126, flip=True), 225, 860)
    # Linda, back from security with an employee badge. Nobody explains.
    linda = sprite('encounter_linda_sunglasses', 360)
    x, y = place(c, linda, 400, 1100)
    tag(c, (x + 150, y + 205, x + 262, y + 265), 'LINDA\nCLEARANCE: YES', size=13,
        color=(20, 60, 140, 255), rotate=-6)
    return c


def factory():
    c = base('bg_factory')
    d = ImageDraw.Draw(c)
    # Pickles. Everywhere. (They're linked to the outbreak.)
    pickle = sprite('flying_pickle', 46)
    for (px, py, r) in ((520, 560, 20), (560, 640, -30), (480, 700, 50), (590, 720, 0)):
        c.alpha_composite(pickle.rotate(r, expand=True), (px, py))
    # The aliens started the conveyor.
    place(c, sprite('alien_walk', 118, flip=True), 470, 860)
    place(c, sprite('alien_tumble', 104), 560, 900)
    # Linda examines the paperwork.
    linda = sprite('encounter_linda', 340)
    x, y = place(c, linda, 300, 1100)
    d = ImageDraw.Draw(c)
    board = (x + 30, y + 180, x + 120, y + 290)
    d.rectangle(board, fill=(186, 134, 80, 255), outline=INK, width=4)
    d.rectangle((board[0] + 10, board[1] + 14, board[2] - 10, board[3] - 10),
                fill=(250, 246, 236, 255), outline=INK, width=2)
    for i in range(4):
        yy = board[1] + 28 + i * 16
        d.line((board[0] + 18, yy, board[2] - 18, yy), fill=(120, 110, 100, 255), width=2)
    # Alvie found the workplace policies.
    alvie = sprite('sidekick_alvie', 200)
    x, y = place(c, alvie, 110, 1120)
    tag(c, (x + 120, y - 20, x + 250, y + 40), 'WORKPLACE\nPOLICIES', size=14,
        color=INK, rotate=8)
    return c


def corporate():
    c = base('bg_corporate')
    d = ImageDraw.Draw(c)
    # The board meeting: three aliens behind the long table.
    for i, cx in enumerate((210, 320, 430)):
        place(c, sprite('alien_think', 120, flip=i == 1), cx, 760, shadow=False)
    d = ImageDraw.Draw(c)
    d.rounded_rectangle((90, 720, 550, 800), radius=30, fill=(96, 48, 30, 255),
                        outline=INK, width=5)
    d.rectangle((120, 800, 150, 870), fill=(80, 40, 24, 255), outline=INK, width=4)
    d.rectangle((490, 800, 520, 870), fill=(80, 40, 24, 255), outline=INK, width=4)
    for cx in (210, 320, 430):
        tag(c, (cx - 38, 732, cx + 38, 760), 'BOARD', size=13, color=INK)
    # Linda arrives with the evidence.
    linda = sprite('encounter_linda_sunglasses', 330)
    x, y = place(c, linda, 470, 1110)
    tag(c, (x + 40, y + 200, x + 150, y + 262), 'EVIDENCE', size=16,
        fill=(236, 206, 140, 255), color=INK, rotate=-4)
    # Alvie demands back pay.
    alvie = sprite('sidekick_alvie', 210)
    x, y = place(c, alvie, 160, 1110)
    tag(c, (x + 40, y - 70, x + 190, y - 14), 'BACK PAY\nNOW', size=17, rotate=6)
    return c


def finish(card, name):
    card.convert('RGB').save(IMG / f'{name}.jpg', quality=85, optimize=True)
    print(name)


if __name__ == '__main__':
    motel = Image.open(IMG / 'story_motel_pool.webp').convert('RGB')
    if motel.size != (W, H):
        motel.resize((W, H), Image.LANCZOS).save(IMG / 'story_motel_pool.jpg', quality=85)
    finish(grocery(), 'story_grocery')
    finish(area57(), 'story_area57')
    finish(factory(), 'story_factory')
    finish(corporate(), 'story_corporate')
