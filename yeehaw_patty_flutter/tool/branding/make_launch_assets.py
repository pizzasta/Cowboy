#!/usr/bin/env python3
"""Generates the native launcher and launch-screen assets from the store icon.

    python3 tool/branding/make_launch_assets.py

Source: store/app_icon_1024.png (the final App Store / Play icon). Writes:
  * Android adaptive icon background layers (centered on Patty's face so
    round, squircle and teardrop masks never crop her),
  * the Android splash badge (Android 12+ and the pre-12 launch drawable),
  * the iOS launch screen badge (@1x/@2x/@3x).
Needs Pillow (pip install pillow). Re-run after changing the icon.
"""
import os
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, 'store', 'app_icon_1024.png')
RES = os.path.join(ROOT, 'android', 'app', 'src', 'main', 'res')
IOS = os.path.join(ROOT, 'ios', 'Runner', 'Assets.xcassets', 'LaunchImage.imageset')

# Patty's face sits low in the icon; adaptive masks show the middle ~61 %.
FACE_CENTER = (0.52, 0.56)
ADAPTIVE_CROP = 0.86  # share of the icon the 108 dp layer covers


def crop_around(img, center, share):
    w, h = img.size
    side = int(min(w, h) * share)
    cx, cy = int(center[0] * w), int(center[1] * h)
    left = max(0, min(w - side, cx - side // 2))
    top = max(0, min(h - side, cy - side // 2))
    return img.crop((left, top, left + side, top + side))


def badge(img, size, ring=0.035):
    """A round badge: the icon in a circle with a gold rim (transparent outside).

    Drawn at 4x and downsampled so the circle and rim edges are smooth."""
    final = size
    size *= 4
    face = crop_around(img, FACE_CENTER, 0.78).resize((size, size), Image.LANCZOS)
    out = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    mask = Image.new('L', (size, size), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, size - 1, size - 1), fill=255)
    out.paste(face, (0, 0), mask)
    d = ImageDraw.Draw(out)
    r = max(2, int(size * ring))
    d.ellipse((r // 2, r // 2, size - 1 - r // 2, size - 1 - r // 2),
              outline=(255, 204, 77, 255), width=r)
    return out.resize((final, final), Image.LANCZOS)


def main():
    icon = Image.open(SRC).convert('RGBA')
    # Adaptive icon background: 108 dp at each density.
    for folder, px in {'mdpi': 108, 'hdpi': 162, 'xhdpi': 216,
                       'xxhdpi': 324, 'xxxhdpi': 432}.items():
        d = os.path.join(RES, f'mipmap-{folder}')
        os.makedirs(d, exist_ok=True)
        crop_around(icon, FACE_CENTER, ADAPTIVE_CROP).resize(
            (px, px), Image.LANCZOS).convert('RGB').save(
            os.path.join(d, 'ic_launcher_background.png'), optimize=True)
    # Android 12+ splash icon: 288 dp canvas, content inside the 192 dp circle.
    for folder, px in {'mdpi': 288, 'hdpi': 432, 'xhdpi': 576,
                       'xxhdpi': 864, 'xxxhdpi': 1152}.items():
        d = os.path.join(RES, f'drawable-{folder}')
        os.makedirs(d, exist_ok=True)
        canvas = Image.new('RGBA', (px, px), (0, 0, 0, 0))
        inner = int(px * 192 / 288)
        canvas.paste(badge(icon, inner), ((px - inner) // 2, (px - inner) // 2))
        canvas.save(os.path.join(d, 'splash_icon.png'), optimize=True)
        # Pre-12 launch drawable: a 144 dp badge.
        b = int(px * 144 / 288)
        badge(icon, b).save(os.path.join(d, 'launch_badge.png'), optimize=True)
    # iOS launch screen badge: 180 pt.
    for scale in (1, 2, 3):
        name = 'LaunchImage' + ('' if scale == 1 else f'@{scale}x') + '.png'
        badge(icon, 180 * scale).save(os.path.join(IOS, name), optimize=True)
    print('launch assets written')


if __name__ == '__main__':
    main()
