#!/usr/bin/env python3
"""Photosensitivity check for recorded frames (a WCAG 2.x style test).

  python3 tool/qa/flash_check.py <frames_dir> [--area 0.06]

<frames_dir> holds PNG/JPEG frames named <milliseconds>.<ext> (as written
by tool/qa/record_scene.js). For every spot on screen this counts flashes:
a pair of opposing changes in relative luminance of at least 0.1 where
the darker state is below 0.8 (general flash), and, for saturated red, a
pair of opposing changes of at least 20 in red quantity (red flash).

A spot fails when it flashes more than 3 times within any one second.
The scene fails when the spots failing in the same second cover more than
--area of the screen. The default, 6%, is about a quarter of a 10 degree
field of view on a phone held at 30 cm (WCAG's "small area" allowance,
scaled to a phone), so it is stricter than the desktop figure.

Prints the worst second and exits 1 on a failure.
"""

import argparse
import sys
from pathlib import Path

import numpy as np
from PIL import Image

# Brightness is averaged over blocks of about 20 x 20 px (on a 360 x 640
# screen): a flash is a change in an *area's* brightness, so this ignores
# detailed art sliding a few pixels (screen shake, which is motion, not
# flashing, and is handled by Reduced Motion).
GRID = (18, 32)  # w, h blocks


def linear(c):
    c = c / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def load(path):
    # Average in linear light (what the eye integrates), not in sRGB.
    big = linear(np.asarray(Image.open(path).convert('RGB'), np.float64))
    h, w = big.shape[:2]
    bw, bh = w // GRID[0], h // GRID[1]
    big = big[: bh * GRID[1], : bw * GRID[0]]
    rgb = big.reshape(GRID[1], bh, GRID[0], bw, 3).mean((1, 3))
    lum = rgb @ np.array([0.2126, 0.7152, 0.0722])
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    total = r + g + b
    sat_red = (total > 0) & (r / np.maximum(total, 1e-9) >= 0.8)
    red = np.where(sat_red, np.maximum(0, r - g - b) * 320, 0.0)
    return lum, red


class Transitions:
    """Per-pixel opposing-change detector."""

    def __init__(self, first, step, dark_cap=None):
        self.ext = first.copy()  # running extreme since last transition
        self.dir = np.zeros(first.shape, np.int8)  # +1 rising, -1 falling
        self.step = step
        self.dark_cap = dark_cap
        self.times = []  # (t, mask) per frame with any transition
        self.map = np.zeros(first.shape, bool)

    def feed(self, t, v):
        up = (v - self.ext >= self.step) & (self.dir != 1)
        down = (self.ext - v >= self.step) & (self.dir != -1)
        if self.dark_cap is not None:
            dark = np.minimum(v, self.ext) < self.dark_cap
            up &= dark
            down &= dark
        hit = up | down
        self.dir[up] = 1
        self.dir[down] = -1
        self.ext[hit] = v[hit]
        # Track the extreme in the current direction.
        rising = (self.dir == 1) & (v > self.ext)
        falling = (self.dir == -1) & (v < self.ext)
        idle = self.dir == 0
        self.ext[rising | falling] = v[rising | falling]
        # Before the first transition, keep the furthest value either way.
        if idle.any():
            pass
        if hit.any():
            self.times.append((t, hit))

    def worst(self):
        """(fraction of screen, start ms) of the worst one-second window."""
        if not self.times:
            return 0.0, None
        ts = np.array([t for t, _ in self.times])
        masks = np.stack([m for _, m in self.times]).astype(np.int16)
        best, at = 0.0, None
        self.map = np.zeros(masks.shape[1:], bool)
        for i, t0 in enumerate(ts):
            j = np.searchsorted(ts, t0 + 1000, side='left')
            count = masks[i:j].sum(0)
            # more than 3 flashes = more than 6 opposing transitions
            fail = count > 6
            frac = float(fail.mean())
            if frac > best:
                best, at = frac, t0
                self.map = fail
        return best, at


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('frames')
    ap.add_argument('--area', type=float, default=0.06)
    ap.add_argument('--map', help='save the worst second\'s failing spots')
    a = ap.parse_args()
    files = sorted(
        (p for p in Path(a.frames).iterdir()
         if p.suffix.lower() in ('.png', '.jpg', '.jpeg')),
        key=lambda p: float(p.stem),
    )
    if len(files) < 10:
        sys.exit(f'{a.frames}: too few frames ({len(files)})')
    times = [float(p.stem) for p in files]
    fps = (len(times) - 1) / ((times[-1] - times[0]) / 1000)
    lum0, red0 = load(files[0])
    gen = Transitions(lum0, 0.1, dark_cap=0.8)
    red = Transitions(red0, 20)
    for p, t in zip(files[1:], times[1:]):
        lum, rq = load(p)
        gen.feed(t, lum)
        red.feed(t, rq)
    g_frac, g_at = gen.worst()
    r_frac, r_at = red.worst()
    ok = g_frac <= a.area and r_frac <= a.area
    if a.map:
        frame = Image.open(files[len(files) // 2]).convert('RGB')
        over = np.zeros((GRID[1], GRID[0], 3), np.uint8)
        over[gen.map] = (255, 255, 0)
        over[red.map] = (255, 0, 255)
        mask = Image.fromarray(((gen.map | red.map) * 160).astype(np.uint8))
        frame.paste(
            Image.fromarray(over).resize(frame.size, Image.NEAREST),
            (0, 0),
            mask.resize(frame.size, Image.NEAREST),
        )
        frame.save(a.map)
    print(
        f'{Path(a.frames).name}: {len(files)} frames at {fps:.0f} fps; '
        f'general flash area {g_frac:.1%}'
        + (f' (at {g_at / 1000:.1f}s)' if g_at is not None else '')
        + f'; red flash area {r_frac:.1%}'
        + (f' (at {r_at / 1000:.1f}s)' if r_at is not None else '')
        + f' -> {"PASS" if ok else "FAIL"} (limit {a.area:.0%})'
    )
    sys.exit(0 if ok else 1)


if __name__ == '__main__':
    main()
