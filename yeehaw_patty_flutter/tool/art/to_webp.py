"""Convert the game's art in assets/images to WebP.

WebP keeps the same look at about a third of the size (alpha is kept
lossless), which shortens the web playtest's first load and shrinks the
app. Flutter decodes WebP on iOS, Android and the web with its own codec.

  python3 tool/art/to_webp.py            # convert every .png/.jpg
  python3 tool/art/to_webp.py name.png   # convert one file

The other art scripts here still write PNG/JPEG; run this after them
(test/asset_format_test.dart fails until you do).

Each file is checked after conversion: if it differs visibly from the
original (PSNR under 33 dB over a grey background) it is redone at a
higher quality. The original is removed once the WebP is written.
"""
import math
import os
import sys

from PIL import Image, ImageChops, ImageStat

ROOT = os.path.join(os.path.dirname(__file__), '..', '..')
IMAGES = os.path.join(ROOT, 'assets', 'images')


def psnr(a, b):
    bg = Image.new('RGBA', a.size, (128, 128, 128, 255))
    x = Image.alpha_composite(bg, a.convert('RGBA')).convert('RGB')
    y = Image.alpha_composite(bg, b.convert('RGBA')).convert('RGB')
    st = ImageStat.Stat(ImageChops.difference(x, y))
    mse = sum(v * v for v in st.rms) / 3
    return 10 * math.log10(255 * 255 / max(mse, 1e-9))


# Sprites whose frames swap or stack (Linda's walk, Patty's blink and
# shot, Alvie's layers) must match pixel for pixel where they overlap, or
# the unchanged parts shimmer as the frames change: these stay lossless.
LOSSLESS = ('encounter_linda', 'sidekick_alvie', 'patty_idle', 'patty_shoot')


def convert(path):
    src = Image.open(path)
    src.load()
    out = os.path.splitext(path)[0] + '.webp'
    photo = path.lower().endswith(('.jpg', '.jpeg'))
    img = src.convert('RGB') if photo else src.convert('RGBA')
    if os.path.basename(path).startswith(LOSSLESS):
        img.save(out, 'WEBP', lossless=True, quality=100, method=6)
        before, after = os.path.getsize(path), os.path.getsize(out)
        os.remove(path)
        return before, after
    for q in ((88, 94, 98) if photo else (92, 97, 100)):
        img.save(out, 'WEBP', quality=q, method=6)
        if psnr(img, Image.open(out)) >= 33:
            break
    before, after = os.path.getsize(path), os.path.getsize(out)
    os.remove(path)
    return before, after


def main(names):
    files = [os.path.join(IMAGES, n) for n in names] or [
        os.path.join(IMAGES, f)
        for f in sorted(os.listdir(IMAGES))
        if f.lower().endswith(('.png', '.jpg', '.jpeg'))
    ]
    total0 = total1 = 0
    for f in files:
        a, b = convert(f)
        total0 += a
        total1 += b
    print(f'{len(files)} files: {total0 / 1e6:.1f} MB -> {total1 / 1e6:.1f} MB')


if __name__ == '__main__':
    main(sys.argv[1:])
