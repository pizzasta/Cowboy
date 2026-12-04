"""Backdrop readability pass: quieter play area, same painting.

Reads the original paintings from tool/art/src/backdrops/ and writes the
in-game versions to assets/images/. Inside the band where burgers and salads
travel it softens fine detail (crowds, booth clutter), lowers saturation and
contrast, and adds a little atmospheric haze toward the horizon. The edges,
the sky and landmarks (the Ferris wheel) stay crisp, so each place keeps its
personality while the targets stand out.

    python3 tool/art/declutter_backdrops.py
Free tools only: Pillow + numpy.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / 'tool' / 'art' / 'src' / 'backdrops'
OUT = ROOT / 'assets' / 'images'

# name: settings. band: (left/right half-width full, fade-out), (top, bottom)
# of the play area in painting fractions; horizon: where the haze is densest;
# keep: ellipses (x, y, rx, ry) that stay untouched.
LOOKS = {
    'bg_desert_sunset': dict(sigma=1.2, soften=.45, desat=.12, flatten=.10,
                             haze=.05, horizon=.70, band=(.30, .47, .30, .90)),
    'bg_gas_station': dict(sigma=2.0, soften=.70, desat=.26, flatten=.18,
                           haze=.10, horizon=.47, band=(.30, .48, .32, .90)),
    # The fair, the After-Hours Special and the Fever Dream are already
    # open and simple (the standard for every level): only a light touch.
    'bg_county_fair': dict(sigma=1.0, soften=.35, desat=.08, flatten=.06,
                           haze=.0, horizon=.41, band=(.32, .49, .40, .95),
                           keep=[(.817, .212, .26, .16)]),  # the Ferris wheel
    'bg_fair_night': dict(sigma=1.0, soften=.35, desat=.08, flatten=.06,
                          haze=.0, horizon=.41, band=(.32, .49, .40, .95),
                          keep=[(.919, .317, .10, .07)]),  # the Ferris wheel
    'bg_fever': dict(sigma=1.0, soften=.35, desat=.10, flatten=.06,
                     haze=.0, horizon=.41, band=(.32, .49, .40, .95)),
    # Story expansion (chapters 5-9).
    'bg_motel': dict(sigma=2.2, soften=.70, desat=.22, flatten=.18,
                     haze=.06, horizon=.43, band=(.30, .48, .30, .92),
                     keep=[(.12, .17, .14, .09)]),  # the MOTEL sign
    'bg_grocery': dict(sigma=2.4, soften=.75, desat=.24, flatten=.20,
                       haze=.0, horizon=.45, band=(.30, .48, .30, .92),
                       keep=[(.5, .27, .14, .06)]),  # today's special
    'bg_area57': dict(sigma=2.2, soften=.70, desat=.22, flatten=.18,
                      haze=.06, horizon=.42, band=(.30, .48, .30, .92),
                      keep=[(.62, .30, .12, .06)]),  # the AREA 57 door
    'bg_factory': dict(sigma=1.4, soften=.45, desat=.12, flatten=.10,
                       haze=.0, horizon=.47, band=(.30, .48, .30, .92)),
    'bg_corporate': dict(sigma=2.4, soften=.75, desat=.24, flatten=.20,
                         haze=.0, horizon=.50, band=(.30, .48, .30, .92),
                         keep=[(.5, .26, .12, .06)]),  # the golden burger crest
    # The secret final chapter (Chapter 10). The pickle tank breaks open
    # when the Final Pickle gets out (Wave 30), so there are two paintings.
    'bg_mothership': dict(sigma=1.8, soften=.55, desat=.14, flatten=.12,
                          haze=.0, horizon=.46, band=(.30, .48, .34, .92),
                          keep=[(.42, .28, .30, .14),     # Earth, out the window
                                (.82, .43, .09, .14)]),  # the pickle tank
    'bg_mothership_breach': dict(sigma=1.8, soften=.55, desat=.14, flatten=.12,
                                 haze=.0, horizon=.46, band=(.30, .48, .34, .92),
                                 keep=[(.42, .28, .30, .14),
                                       (.62, .40, .12, .15),   # the broken tank
                                       (.82, .43, .09, .14)]),
}


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def mask(w, h, look):
    full, fade, top, bottom = look['band']
    u = (np.arange(w) + .5) / w
    v = (np.arange(h) + .5) / h
    U, V = np.meshgrid(u, v)
    across = 1 - smooth(full, fade, np.abs(U - .5))
    down = smooth(top - .08, top + .04, V) * (1 - smooth(bottom - .06, bottom + .04, V))
    m = across * down
    for (x, y, rx, ry) in look.get('keep', []):
        d = np.sqrt(((U - x) / rx) ** 2 + ((V - y) / ry) ** 2)
        m *= smooth(.8, 1.25, d)
    return m[..., None]


def process(name, look):
    src = Image.open(SRC / f'{name}.jpg').convert('RGB')
    w, h = src.size
    a = np.asarray(src, np.float32) / 255
    soft = np.asarray(src.filter(ImageFilter.GaussianBlur(look['sigma'] * w / 1039)),
                      np.float32) / 255
    m = mask(w, h, look)
    out = a * (1 - m * look['soften']) + soft * (m * look['soften'])
    gray = (out @ np.array([.299, .587, .114], np.float32))[..., None]
    out = out * (1 - m * look['desat']) + gray * (m * look['desat'])
    mean = (out * m).sum((0, 1)) / max(m.sum(), 1)
    out = mean + (out - mean) * (1 - m * look['flatten'])
    if look['haze']:
        hy = int(look['horizon'] * h)
        sky = a[max(0, hy - h // 20):hy, w // 4:3 * w // 4].reshape(-1, 3).mean(0)
        v = ((np.arange(h) + .5) / h)[:, None, None]
        # On the ground only: densest at the horizon, gone by the foreground.
        near = (smooth(look['horizon'] - .03, look['horizon'] + .02, v)
                * (1 - smooth(look['horizon'], .95, v)))
        hz = m * look['haze'] * near
        out = out * (1 - hz) + sky * hz
    img = Image.fromarray((np.clip(out, 0, 1) * 255 + .5).astype(np.uint8))
    img.save(OUT / f'{name}.jpg', quality=88, optimize=True, progressive=True)
    print(name, f'{(OUT / f"{name}.jpg").stat().st_size // 1024} KB')


if __name__ == '__main__':
    import sys
    only = set(sys.argv[1:])  # optional: just these backdrops
    for n, l in LOOKS.items():
        if not only or n in only:
            process(n, l)
