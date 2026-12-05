"""Puts the in-game Patty on the title painting.

The key art was painted with its own Patty, who doesn't look like the one
you play. This pastes the game's sprite (assets/images/patty_idle.webp)
over her, cut off behind the fair's sign, and puts the sign back on top.

  python3 tool/art/key_art_patty.py

Source: tool/art/src/key_art_painted.jpg. Writes assets/images/key_art.webp.
Positions are in the painting's pixels (see lib/game/key_art_layout.dart).
"""
from PIL import Image

SRC = 'tool/art/src/key_art_painted.jpg'
OUT = 'assets/images/key_art.webp'
SPRITE = 'assets/images/patty_idle.webp'
SCALE = 0.6  # sprite pixels to painting pixels
CENTER_X, TOP = 1372, 1170  # where her sprite goes
SIGN = (1200, 1449, 1548, 1516)  # YEEHAW VALLEY FAIR - EST. 1899


def main():
    art = Image.open(SRC).convert('RGBA')
    sign = art.crop(SIGN)
    p = Image.open(SPRITE).convert('RGBA')
    p = p.resize((round(p.width * SCALE), round(p.height * SCALE)),
                 Image.LANCZOS)
    # Nothing of her below the sign (the painting's ground stays).
    p = p.crop((0, 0, p.width, SIGN[3] - 8 - TOP))
    art.alpha_composite(p, (round(CENTER_X - p.width / 2), TOP))
    art.alpha_composite(sign, SIGN[:2])
    art.convert('RGB').save(OUT, quality=90, progressive=True, optimize=True)


if __name__ == '__main__':
    main()
