#!/usr/bin/env python3
"""Yeehaw Patty: original synthesized sound effects and music.

Everything here is generated from scratch (no samples, no third-party audio),
so it's 100% original and free to ship. Re-run to regenerate:

    python3 tool/audio/generate_audio.py            # writes assets/audio/
    python3 tool/audio/generate_audio.py --only sfx_coin bgm_boss

Needs numpy, scipy and ffmpeg (for the small .mp3 sound effects). Music loops
are written as .wav so they loop with no gap. Voice lines (vo_*) are NOT
generated: record real ones and drop them in assets/audio/.
"""

import argparse
import os
import subprocess
import sys
import tempfile

import numpy as np
from scipy import signal
from scipy.io import wavfile

SR = 32000
OUT = os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'audio')
rng = np.random.default_rng(1987)

# ----------------------------------------------------------------------------
# Building blocks
# ----------------------------------------------------------------------------

def t_(d):
    return np.arange(int(SR * d)) / SR


def silence(d):
    return np.zeros(int(SR * d))


def noise(d):
    return rng.uniform(-1, 1, int(SR * d))


def midi(n):
    return 440.0 * 2 ** ((n - 69) / 12)


def osc(freq, d, kind='sine', phase=0.0):
    """Oscillator; freq may be a number or an array (glides)."""
    if np.ndim(freq):
        f = np.asarray(freq, float)
    else:
        f = np.full(int(SR * d), float(freq))
    ph = phase + 2 * np.pi * np.cumsum(f) / SR
    if kind == 'sine':
        return np.sin(ph)
    if kind == 'saw':
        return 2 * ((ph / (2 * np.pi)) % 1) - 1
    if kind == 'square':
        return np.sign(np.sin(ph))
    if kind == 'tri':
        return 2 * np.abs(2 * ((ph / (2 * np.pi)) % 1) - 1) - 1
    raise ValueError(kind)


def glide(a, b, d, curve=1.0):
    x = np.linspace(0, 1, int(SR * d)) ** curve
    return a + (b - a) * x


def env(d, a=0.005, decay=None, sustain=1.0, release=0.02):
    """Attack / (exp decay | sustain) / release envelope."""
    n = int(SR * d)
    e = np.ones(n) * sustain
    na = max(1, int(SR * a))
    e[:na] = np.linspace(0, 1, na)
    if decay:
        tt = np.arange(n - na) / SR
        e[na:] = np.exp(-tt / decay)
    nr = min(n, max(1, int(SR * release)))
    e[-nr:] *= np.linspace(1, 0, nr)
    return e


def bp(x, lo, hi, order=2):
    sos = signal.butter(order, [lo, hi], 'bandpass', fs=SR, output='sos')
    return signal.sosfilt(sos, x)


def lp(x, f, order=2):
    sos = signal.butter(order, min(f, SR / 2 - 100), 'lowpass', fs=SR, output='sos')
    return signal.sosfilt(sos, x)


def hp(x, f, order=2):
    sos = signal.butter(order, f, 'highpass', fs=SR, output='sos')
    return signal.sosfilt(sos, x)


def sweep_filter(x, f0, f1, q=4.0, curve=1.0):
    """Resonant band-pass whose center sweeps f0 -> f1 (state-variable filter)."""
    n = len(x)
    fc = f0 + (f1 - f0) * np.linspace(0, 1, n) ** curve
    out = np.zeros(n)
    low = band = 0.0
    damp = 1.0 / q
    for i in range(n):
        f = 2 * np.sin(np.pi * min(fc[i], SR / 6) / SR)
        high = x[i] - low - damp * band
        band += f * high
        low += f * band
        out[i] = band
    return out


def pluck(freq, d, decay=0.996, bright=0.5, seed=None):
    """Karplus-Strong plucked string (guitar / banjo), vectorized per period."""
    r = np.random.default_rng(seed)
    n = int(SR * d)
    p = max(2, int(SR / freq))
    buf = r.uniform(-1, 1, p)
    buf = lp(buf, 800 + 7000 * bright) if p > 20 else buf
    out = np.zeros(n + p)
    out[:p] = buf
    i = p
    while i < n + p:
        prev = out[i - p:i]
        nxt = 0.5 * (prev + np.roll(prev, -1)) * decay
        k = min(p, n + p - i)
        out[i:i + k] = nxt[:k]
        i += k
    return out[p:p + n]


def reverb(x, wet=0.25, length=1.2, damp=3500):
    ir_t = t_(length)
    ir = rng.standard_normal(len(ir_t)) * np.exp(-ir_t * 6.0 / length)
    ir = lp(ir, damp)
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
    tail = signal.fftconvolve(np.concatenate([x, silence(length)]), ir)[: len(x) + len(ir_t)]
    dry = np.concatenate([x, silence(length)])
    return dry * (1 - wet) + tail * wet


def mix(*parts):
    """Mix (offset_seconds, signal) pairs."""
    end = max(int(o * SR) + len(s) for o, s in parts)
    out = np.zeros(end)
    for o, s in parts:
        i = int(o * SR)
        out[i:i + len(s)] += s
    return out


def pad(x, d):
    return np.concatenate([x, np.zeros(max(0, int(SR * d) - len(x)))])[: int(SR * d)] if d else x


def formant(src, formants, q=8):
    """Pass a buzzy source through vowel formants [(freq, gain), ...]."""
    out = np.zeros_like(src)
    for f, g in formants:
        out += g * bp(src, f * (1 - 1 / q), f * (1 + 1 / q))
    return out


def fades(x, fin=0.003, fout=0.01):
    x = x.copy()
    a, b = int(SR * fin), int(SR * fout)
    if a:
        x[:a] *= np.linspace(0, 1, a)
    if b:
        x[-b:] *= np.linspace(1, 0, b)
    return x


def norm(x, peak=0.89):
    m = np.max(np.abs(x)) + 1e-9
    return x / m * peak


# ----------------------------------------------------------------------------
# Sound effects
# ----------------------------------------------------------------------------

def sfx_revolver():
    crack = hp(noise(0.03), 2000) * env(0.03, 0.0005, 0.006)
    body = lp(noise(0.25), 1800) * env(0.25, 0.001, 0.045)
    thump = osc(glide(140, 45, 0.18), 0.18) * env(0.18, 0.001, 0.05)
    return reverb(mix((0, crack * 0.9), (0, body), (0, thump * 1.2)), 0.2, 0.7)


def sfx_burger_splat():
    wet = sweep_filter(noise(0.32), 1600, 180, q=3) * env(0.32, 0.002, 0.08) * 3
    plop = osc(glide(240, 70, 0.12), 0.12) * env(0.12, 0.001, 0.04)
    drops = mix(*[(0.05 + i * 0.045, osc(glide(900 + 300 * i, 500, 0.03), 0.03) * env(0.03, 0.001, 0.008) * 0.3) for i in range(4)])
    return mix((0, wet), (0, plop), (0, drops))


def sfx_ketchup_clog():
    parts = []
    for i, f in enumerate([320, 240, 170, 120]):
        b = osc(glide(f * 1.4, f, 0.11), 0.11) * env(0.11, 0.004, 0.05)
        parts.append((i * 0.09, b))
    gurgle = lp(noise(0.45), 400) * env(0.45, 0.02, 0.2) * 0.6
    return mix(*parts, (0, gurgle))


def sfx_bottle_shake():
    d = 0.42
    rate = (np.sin(2 * np.pi * 13 * t_(d)) > 0.3).astype(float)
    rattle = bp(noise(d), 1800, 6000) * rate * env(d, 0.01, None, 1, 0.08)
    slosh = sweep_filter(noise(d), 300, 900, q=2) * env(d, 0.02, 0.2) * 1.5
    return mix((0, rattle * 0.7), (0, slosh))


def sfx_splat_reload():
    cock = mix((0, hp(noise(0.02), 2500) * env(0.02, 0.0005, 0.004)),
               (0.08, hp(noise(0.03), 1800) * env(0.03, 0.0005, 0.006)))
    whoosh = sweep_filter(noise(0.25), 400, 3000, q=2) * env(0.25, 0.05, None, 1, 0.08)
    return mix((0, sfx_burger_splat() * 0.8), (0.18, whoosh * 1.2), (0.42, cock))


def sfx_wiper_scrub():
    d = 0.35
    f = 1700 + 400 * np.sin(2 * np.pi * 9 * t_(d)) + 80 * rng.standard_normal(int(SR * d))
    squeak = osc(lp(f, 60), d, 'tri') * env(d, 0.02, None, 1, 0.06) * 0.5
    rub = bp(noise(d), 800, 3000) * 0.25
    return mix((0, squeak), (0, rub))


def sfx_salad_fail():
    notes = [(midi(58), 0.28), (midi(57), 0.28), (midi(56), 0.28), (midi(55), 0.9)]
    out, o = [], 0
    for i, (f, d) in enumerate(notes):
        vib = 1 + (0.02 * np.sin(2 * np.pi * 6 * t_(d)) if i == 3 else 0)
        tone = osc(f * vib * glide(1.03, 1, d, 0.3), d, 'saw')
        wah = sweep_filter(tone, 500, 1400 if i < 3 else 600, q=2.5) * env(d, 0.03, None, 1, 0.08)
        out.append((o, wah * 1.6))
        o += d * 0.95
    return reverb(mix(*out), 0.2, 0.8)


def whistle(notes, vib=5.5, breath=0.06):
    """Notes [(midi, dur)] whistled with portamento and vibrato."""
    freqs, total = [], 0
    for n, d in notes:
        freqs.append(np.full(int(SR * d), midi(n)))
        total += d
    f = lp(np.concatenate(freqs), 18)  # portamento between notes
    tt = np.arange(len(f)) / SR
    f = f * (1 + 0.012 * np.sin(2 * np.pi * vib * tt) * np.clip(tt * 2, 0, 1))
    n = len(f)
    total = n / SR
    tone = osc(f, total) + 0.05 * osc(f * 2, total)
    air = pad(bp(noise(total + 0.01), 1500, 5000), total)[:n] * breath
    e = pad(env(total + 0.01, 0.04, None, 1, 0.15), total)[:n]
    return (tone + air[: len(tone)]) * e[: len(tone)]


def sfx_high_noon_whistle():
    return reverb(whistle([(76, 0.55), (71, 0.9)]) * 0.8, 0.35, 1.8)


def metal(partials, d, decay):
    return sum(a * osc(f, d) * env(d, 0.0005, decay * (1 - 0.15 * i)) for i, (f, a) in enumerate(partials))


def sfx_spatula_clang():
    ring = metal([(523, 1), (1312, 0.7), (2270, 0.5), (3410, 0.35), (4900, 0.2)], 1.2, 0.35)
    hit = hp(noise(0.02), 1500) * env(0.02, 0.0003, 0.004) * 1.5
    return reverb(mix((0, ring), (0, hit)), 0.2, 1.0)


def sfx_siren():
    d = 1.3
    f = 760 + 230 * np.sign(np.sin(2 * np.pi * 2.3 * t_(d)))
    f = lp(f, 30)
    s = osc(f, d, 'square') * 0.5 + osc(f, d) * 0.5
    return lp(s, 2500) * env(d, 0.03, None, 1, 0.1)


def sfx_receipt_print():
    d = 1.4
    clicks = (rng.uniform(0, 1, int(SR * d)) < 0.012).astype(float)
    clicks = signal.lfilter([1], [1, -0.6], clicks)
    buzz = bp(clicks + 0.25 * (np.sin(2 * np.pi * 55 * t_(d)) > 0.7), 900, 4500)
    buzz *= env(d, 0.02, None, 1, 0.05) * (0.7 + 0.3 * np.sin(2 * np.pi * 5 * t_(d)))
    tear = sweep_filter(noise(0.22), 3000, 1200, q=2) * env(0.22, 0.01, 0.08) * 2
    return mix((0, buzz * 2), (d - 0.05, tear))


def sfx_speaker_crackle():
    d = 0.6
    crackle = (rng.uniform(0, 1, int(SR * d)) < 0.02) * rng.uniform(-1, 1, int(SR * d))
    s = bp(noise(d) * 0.3 + crackle * 2, 600, 3200) * env(d, 0.005, None, 1, 0.1)
    hum = osc(1000, 0.05) * env(0.05, 0.001, 0.02) * 0.2
    return mix((0, s), (0, hum), (0.4, hum))


def sfx_speaker_sigh():
    d = 1.1
    src = osc(glide(180, 110, d), d, 'saw') * 0.3 + noise(d) * 0.7
    s = formant(src, [(700, 1), (1200, 0.6), (2500, 0.3)]) * env(d, 0.12, None, 1, 0.4)
    return bp(s, 400, 3000) * 2.5


def sfx_freeze():
    d = 0.9
    shimmer = sum(osc(glide(f, f * 0.6, d), d) * env(d, 0.002, 0.3) for f in [2400, 3100, 3700, 4600])
    sparkles = mix(*[(rng.uniform(0, 0.6), osc(rng.uniform(3000, 6000), 0.05) * env(0.05, 0.001, 0.01) * 0.6) for _ in range(14)])
    crack = hp(noise(0.08), 3000) * env(0.08, 0.001, 0.02)
    return reverb(mix((0, shimmer * 0.4), (0, sparkles), (0, crack)), 0.3, 1.2)


def sfx_unplug():
    d = 0.9
    hum = osc(glide(420, 35, d, 0.6), d, 'saw') * env(d, 0.002, None, 1, 0.15)
    click = hp(noise(0.015), 1500) * env(0.015, 0.0003, 0.003) * 2
    return mix((0, click), (0.02, lp(hum, 1600) * 0.8))


def sfx_alvie_meow():
    d = 0.55
    f = np.concatenate([glide(480, 640, 0.18), glide(640, 360, d - 0.18)])
    src = osc(f, d, 'saw')
    a = formant(src, [(900, 1), (1500, 0.7), (3000, 0.3)], q=5)
    return a * env(d, 0.03, None, 1, 0.15) * 2.2


def sfx_tip_jar():
    pings = [(i * 0.07, metal([(f, 1), (f * 2.76, 0.4)], 0.5, 0.12) * 0.6)
             for i, f in enumerate([2650, 3150, 2900, 3400])]
    return reverb(mix(*pings), 0.25, 0.8)


def sfx_casing_tink():
    return mix((0, metal([(3600, 1), (5150, 0.5)], 0.18, 0.04)),
               (0.09, metal([(3700, 0.5), (5300, 0.25)], 0.12, 0.03)))


def sfx_radio_click():
    click = hp(noise(0.012), 1000) * env(0.012, 0.0002, 0.003) * 2
    stat = bp(noise(0.18), 800, 3500) * env(0.18, 0.005, 0.06) * 0.6
    return mix((0, click), (0.01, stat))


def sfx_western_whistle():
    phrase = [(71, 0.3), (76, 0.3), (79, 0.45), (78, 0.25), (76, 0.25), (71, 1.2)]
    return reverb(whistle(phrase) * 0.8, 0.4, 2.0)


def sfx_record_scratch():
    d = 0.45
    f = 1 + 0.9 * np.sin(2 * np.pi * np.cumsum(glide(6, 2, d)) / SR)
    s = sweep_filter(noise(d) * 0.8, 600, 2400, q=3) * np.abs(f)
    zip_ = osc(300 * (1 + f), d, 'saw') * 0.15
    return (s * 2 + zip_) * env(d, 0.002, None, 1, 0.08)


def flute(n, d):
    f = midi(n)
    tt = t_(d)
    tone = osc(f * (1 + 0.006 * np.sin(2 * np.pi * 5 * tt)), d) + 0.15 * osc(f * 2, d)
    air = bp(noise(d), f * 0.9, f * 3) * 0.25
    return (tone + air) * env(d, 0.08, None, 1, 0.25)


def sfx_spa_flutes():
    seq = [72, 74, 76, 79, 81, 79, 76, 74, 72, 67]
    parts = [(i * 0.32, flute(n, 0.9) * 0.4) for i, n in enumerate(seq)]
    drone = (osc(midi(48), 4.2) * 0.15 + osc(midi(55), 4.2) * 0.1) * env(4.2, 0.6, None, 1, 1.0)
    return reverb(mix(*parts, (0, drone)), 0.45, 2.5)


def sfx_pickle_taunt():
    d = 0.42
    f = 260 + 220 * np.sin(np.pi * np.linspace(0, 1, int(SR * d))) ** 0.5
    twang = osc(f, d, 'saw')
    nyeh = formant(twang, [(700, 1), (1800, 0.6)], q=4) * env(d, 0.01, None, 1, 0.12)
    boing = osc(glide(180, 420, 0.25) * (1 + 0.1 * np.sin(2 * np.pi * 30 * t_(0.25))), 0.25) * env(0.25, 0.002, 0.08)
    return mix((0, nyeh * 2), (0, boing * 0.6))


def sfx_foil_rip():
    d = 0.38
    density = env(d, 0.01, 0.15)
    crinkle = (rng.uniform(0, 1, int(SR * d)) < 0.08 * density) * rng.uniform(-1, 1, int(SR * d))
    tear = hp(noise(d), 3500) * env(d, 0.005, 0.1) * 0.5
    return hp(crinkle * 3 + tear, 1500)


def sfx_box_pop():
    thump = osc(glide(160, 70, 0.12), 0.12) * env(0.12, 0.001, 0.035)
    pop = bp(noise(0.05), 600, 3000) * env(0.05, 0.001, 0.012) * 2
    rustle = bp(noise(0.3), 1500, 6000) * env(0.3, 0.02, 0.1) * 0.4
    return mix((0, thump * 1.2), (0, pop), (0.04, rustle))


def sfx_prop_hit():
    knock = (osc(185, 0.2) + 0.6 * osc(355, 0.2) + 0.3 * osc(720, 0.2)) * env(0.2, 0.0008, 0.04)
    click = hp(noise(0.01), 2000) * env(0.01, 0.0003, 0.002)
    return mix((0, knock), (0, click))


def sfx_glass_break():
    burst = hp(noise(0.3), 2500) * env(0.3, 0.001, 0.07) * 1.2
    shards = mix(*[(rng.uniform(0, 0.5), metal([(rng.uniform(2500, 7000), 1)], 0.2, 0.04) * rng.uniform(0.2, 0.6)) for _ in range(22)])
    return reverb(mix((0, burst), (0.01, shards)), 0.2, 0.8)


def sfx_car_horn():
    d1, d2 = 0.28, 0.5
    def honk(f0, f1, d):
        f = glide(f0, f1, d, 0.6)
        s = osc(f, d, 'saw') + osc(f * 1.26, d, 'saw')
        return lp(s, 1800) * env(d, 0.02, None, 1, 0.06)
    return mix((0, honk(260, 330, d1)), (d1, honk(330, 240, d2))) * 0.6


def sfx_coin():
    a = osc(midi(83), 0.08, 'square') * env(0.08, 0.001, None, 1, 0.005)
    b = osc(midi(88), 0.4, 'square') * env(0.4, 0.001, 0.12)
    return lp(mix((0, a), (0.07, b)), 6000) * 0.5


def moo(f0, f1, d, gruff=0.0):
    tt = t_(d)
    f = glide(f0, f1, d, 0.7) * (1 + 0.015 * np.sin(2 * np.pi * 5 * tt))
    src = osc(f, d, 'saw') + gruff * noise(d)
    # "mmm" -> "ooo" by opening the formants over time
    out = formant(src, [(350, 1), (700, 0.5), (2400, 0.12)], q=6)
    return out * env(d, 0.15, None, 1, 0.3) * 3


def sfx_moo():
    return reverb(moo(150, 118, 1.1), 0.15, 0.8)


def sfx_moo_annoyed():
    return reverb(moo(125, 92, 0.75, gruff=0.6), 0.1, 0.6)


def sfx_chew():
    return mix(*[(i * 0.16, bp(noise(0.07), 900, 4500) * env(0.07, 0.003, 0.02)) for i in range(3)]) * 0.7


def sfx_hoofstep():
    clop = (osc(620, 0.06) + osc(1100, 0.06) * 0.4) * env(0.06, 0.0005, 0.012)
    dust = bp(noise(0.08), 300, 1500) * env(0.08, 0.002, 0.03) * 0.4
    return mix((0, clop), (0, dust))


def chime(notes, step=0.09, d=0.9):
    return mix(*[(i * step, metal([(midi(n), 1), (midi(n) * 2.01, 0.3), (midi(n) * 3.98, 0.1)], d, 0.35)) for i, n in enumerate(notes)])


def sfx_document():
    rustle = bp(noise(0.3), 2000, 7000) * env(0.3, 0.02, 0.1) * 0.6
    return reverb(mix((0, rustle), (0.15, chime([79, 84], 0.1, 0.7) * 0.6)), 0.3, 1.2)


def sfx_achievement():
    return reverb(chime([72, 76, 79, 84], 0.085, 1.1) * 0.7, 0.3, 1.6)


# ---- New: moments that used to be silent ----

def sfx_miss():
    zing = osc(glide(2600, 800, 0.32, 0.6), 0.32) * env(0.32, 0.002, 0.12) * 0.5
    dust = bp(noise(0.15), 300, 2000) * env(0.15, 0.002, 0.05) * 0.6
    return mix((0, dust), (0.01, zing))


def sfx_hat_lost():
    bonk = (osc(glide(300, 160, 0.15), 0.15) + 0.4 * osc(glide(780, 400, 0.15), 0.15)) * env(0.15, 0.001, 0.05)
    slide = osc(glide(1400, 300, 0.55, 0.8), 0.55) * env(0.55, 0.02, None, 1, 0.1) * 0.35
    return mix((0, bonk), (0.1, slide))


def sfx_chomp():
    bite = mix((0, bp(noise(0.06), 700, 3500) * env(0.06, 0.001, 0.015) * 1.5),
               (0.09, bp(noise(0.08), 500, 2500) * env(0.08, 0.001, 0.02)))
    clack = metal([(1600, 0.5)], 0.06, 0.01)
    return mix((0, bite), (0, clack))


def sfx_game_over():
    seq = [(64, 0.0), (63, 0.35), (62, 0.7), (59, 1.05)]
    gtr = mix(*[(o, pluck(midi(n - 12), 1.6, 0.997, 0.4, seed=i) * 0.8) for i, (n, o) in enumerate(seq)])
    bell = metal([(midi(40), 1), (midi(40) * 2.4, 0.4), (midi(40) * 5.1, 0.2)], 2.4, 0.9) * 0.5
    return reverb(mix((0, gtr), (1.05, bell)), 0.35, 2.0)


def strum(notes, d, spread=0.018, decay=0.996, bright=0.55, seed=0, down=True):
    order = notes if down else notes[::-1]
    return mix(*[(i * spread, pluck(midi(n), d, decay, bright, seed=seed + i) * 0.5) for i, n in enumerate(order)])


def sfx_clock_in():
    """PULL UP TO THE WINDOW: a lazy E-minor strum, a twangy low run, and
    the open E ringing out. Another shift."""
    em = strum([40, 47, 52, 55, 59, 64], 1.4, spread=0.026, decay=0.997, bright=0.6, seed=7)
    run = mix(*[(i * 0.085, pluck(midi(n), 0.55, 0.993, 0.75, seed=30 + i) * 0.55)
                for i, n in enumerate([40, 43, 45, 46, 47])])
    e = strum([40, 47, 52, 56, 59, 64], 1.3, spread=0.012, decay=0.997, bright=0.5, seed=50, down=False)
    x = reverb(mix((0, em), (0.48, run), (0.95, e * 0.85)), 0.28, 1.4)[:int(SR * 2.6)]
    return fades(x, 0.002, 0.6)


def sfx_wave_clear():
    gtr = mix((0, strum([40, 47, 52, 56, 59, 64], 1.4, 0.015, seed=3)),
              (0.25, strum([45, 52, 57, 61, 64], 1.3, 0.012, seed=9)))
    w = whistle([(76, 0.18), (81, 0.6)]) * 0.5
    return reverb(mix((0, gtr), (0.2, w)), 0.3, 1.5)


def sfx_boss_down():
    boom = lp(noise(1.2), 400) * env(1.2, 0.002, 0.3) * 1.4
    sub = osc(glide(90, 32, 1.0), 1.0) * env(1.0, 0.002, 0.3)
    dings = mix((0.35, chime([84], 0, 1.0)), (0.55, chime([88], 0, 1.4)))
    return reverb(mix((0, boom), (0, sub), (0, dings * 0.7)), 0.25, 1.5)


def sfx_order_bell():
    return reverb(metal([(2093, 1), (5240, 0.5), (7900, 0.2)], 1.4, 0.5), 0.2, 1.2) * 0.8


def sfx_whoosh():
    d = 0.35
    return sweep_filter(noise(d), 400, 2200, q=1.5, curve=0.7) * env(d, 0.12, None, 1, 0.15) * 2.2


def sfx_thud():
    body = osc(glide(110, 55, 0.2), 0.2) * env(0.2, 0.001, 0.06)
    flop = lp(noise(0.15), 900) * env(0.15, 0.001, 0.04) * 0.8
    return mix((0, body * 1.3), (0, flop))


def sfx_crunch():
    return mix(*[(i * 0.035, bp(noise(0.05), 1200, 6000) * env(0.05, 0.001, 0.012) * (1 - 0.15 * i)) for i in range(5)])


def sfx_twig_snap():
    snaps = mix(*[(rng.uniform(0, 0.25), hp(noise(0.02), 1500) * env(0.02, 0.0003, 0.004) * rng.uniform(0.4, 1)) for _ in range(14)])
    rustle = bp(noise(0.35), 1200, 5000) * env(0.35, 0.01, 0.12) * 0.3
    return mix((0, snaps * 1.5), (0, rustle))


def sfx_sizzle():
    d = 0.8
    crack = (rng.uniform(0, 1, int(SR * d)) < 0.03) * rng.uniform(-1, 1, int(SR * d))
    return hp(noise(d) * 0.4 + crack, 3000) * env(d, 0.02, 0.35)


def sfx_fever_end():
    d = 1.0
    rate = glide(1, 0.25, d, 1.5)
    chord = sum(osc(midi(n) * rate, d, 'saw') for n in [64, 68, 71, 76])
    return lp(chord, 1800) * env(d, 0.002, None, 1, 0.25) * 0.25


def sfx_ranch_splat():
    slap = lp(noise(0.12), 2200) * env(0.12, 0.0008, 0.03) * 1.6
    squish = sweep_filter(noise(0.4), 900, 250, q=3) * env(0.4, 0.01, 0.12) * 2.5
    return mix((0, slap), (0.02, squish))


def sfx_ka_ching():
    drawer = mix((0, hp(noise(0.04), 1000) * env(0.04, 0.001, 0.01)),
                 (0.06, lp(noise(0.12), 1500) * env(0.12, 0.002, 0.04) * 0.6))
    bell = mix((0.12, metal([(2637, 1), (6640, 0.35)], 0.9, 0.3)), (0.2, metal([(3136, 1), (7900, 0.3)], 1.0, 0.35)))
    return reverb(mix((0, drawer), (0, bell * 0.7)), 0.2, 1.0)


def sfx_wind():
    d = 2.2
    return sweep_filter(noise(d), 250, 900, q=1.2, curve=0.5) * env(d, 0.6, None, 1, 0.9) * 1.6


def sfx_ui_tap():
    knock = (osc(420, 0.07) + osc(980, 0.07) * 0.3) * env(0.07, 0.0005, 0.014)
    return knock * 0.6


def sfx_vending():
    clunk = mix((0, osc(glide(120, 60, 0.15), 0.15) * env(0.15, 0.001, 0.04)),
                (0, lp(noise(0.12), 1200) * env(0.12, 0.001, 0.03)))
    jingle = sfx_coin() * 0.6
    return mix((0, clunk), (0.25, jingle))


def sfx_ufo():
    d = 1.6
    tt = t_(d)
    f = 600 + 300 * np.sin(2 * np.pi * 0.8 * tt) + 40 * np.sin(2 * np.pi * 7 * tt)
    return reverb(osc(f, d) * env(d, 0.15, None, 1, 0.4) * 0.6, 0.4, 1.5)


def sfx_metal_hit():
    clank = metal([(410, 1), (980, 0.7), (1730, 0.5), (2950, 0.3)], 0.6, 0.12)
    rattle = bp(noise(0.25), 1500, 6000) * env(0.25, 0.001, 0.05) * 0.5
    return mix((0, clank), (0, rattle))


def sfx_wood_break():
    crack = hp(noise(0.03), 1200) * env(0.03, 0.0005, 0.008) * 1.4
    splinter = mix(*[(rng.uniform(0.0, 0.18), bp(noise(0.04), 900, 4500) * env(0.04, 0.001, 0.01) * rng.uniform(0.3, 0.8)) for _ in range(9)])
    thunk = (osc(glide(160, 90, 0.18), 0.18) + 0.5 * osc(310, 0.18)) * env(0.18, 0.001, 0.05)
    return mix((0, crack), (0.005, thunk), (0.01, splinter))


def sfx_tractor_beam():
    d = 2.4
    tt = t_(d)
    f = 220 + 260 * (tt / d) + 25 * np.sin(2 * np.pi * 6 * tt)
    hum = osc(f, d, 'saw') * 0.3 + osc(f * 1.5, d) * 0.3
    wob = 0.6 + 0.4 * np.sin(2 * np.pi * 9 * tt)
    return reverb(lp(hum, 1800) * wob * env(d, 0.2, None, 1, 0.4), 0.35, 1.4)


def sfx_vend_rattle():
    d = 0.5
    shake = (np.sin(2 * np.pi * 18 * t_(d)) > 0.2).astype(float)
    rattle = bp(noise(d), 700, 4000) * shake * env(d, 0.005, 0.2)
    thunk = osc(glide(95, 60, 0.15), 0.15) * env(0.15, 0.001, 0.04)
    return mix((0, thunk), (0.02, rattle * 0.9))


def sfx_spark():
    zaps = mix(*[(rng.uniform(0, 0.2), hp(noise(0.02), 3000) * env(0.02, 0.0002, 0.004) * rng.uniform(0.4, 1)) for _ in range(8)])
    buzz = osc(120, 0.25, 'saw') * (rng.uniform(0, 1, int(SR * 0.25)) < 0.3) * env(0.25, 0.002, 0.08) * 0.3
    return mix((0, zaps), (0, buzz))


def sfx_ufo_suck():
    # The saucer inhales a cow: a rising vacuum roar, then a wet *thwoomp*.
    d = 1.5
    tt = t_(d)
    air = sweep_filter(noise(d), 300, 3200, q=3.0, curve=1.6) * (0.3 + 0.7 * tt / d)
    pitch = glide(90, 420, d, curve=1.8)
    hum = osc(pitch, d, 'saw') * 0.25 + osc(pitch * 2, d) * 0.15
    body = lp(mix((0, air), (0, hum)), 4000) * env(d, 0.25, None, 1, 0.05)
    gulp_d = 0.35
    gulp = osc(glide(240, 70, gulp_d, curve=0.6), gulp_d) * env(gulp_d, 0.004, 0.12)
    pop = bp(noise(0.06), 800, 3000) * env(0.06, 0.001, 0.02) * 0.6
    return reverb(mix((0, body), (d - 0.02, gulp * 0.9), (d - 0.02, pop)), 0.3, 1.0)


def sfx_ufo_sputter():
    # Something has gone wrong in there: the hum stalls, coughs and clanks.
    d = 1.1
    tt = t_(d)
    f = 520 + 160 * np.sin(2 * np.pi * 11 * tt) - 260 * (tt / d)
    stall = (np.sin(2 * np.pi * 7.5 * tt + 3 * tt * tt) > -0.3).astype(float)
    hum = osc(f, d, 'square') * 0.18 * lp(stall, 60, 1) * env(d, 0.01, None, 1, 0.2)
    clanks = mix(*[(at, metal([(f0, 1), (f0 * 2.4, 0.5), (f0 * 3.9, 0.3)], 0.3, 0.07) * 0.5)
                   for at, f0 in [(0.18, 520), (0.47, 380), (0.71, 610)]])
    bwoop = osc(glide(700, 140, 0.35, curve=0.7), 0.35) * env(0.35, 0.01, 0.15) * 0.4
    return mix((0, hum), (0, clanks), (0.75, bwoop))


def sfx_alien_pop():
    # A tiny somebody drops out of the hatch: *plip*.
    d = 0.16
    return osc(glide(1900, 700, d, curve=0.5), d) * env(d, 0.002, 0.05) * 0.8


def _chirp(f0, d):
    f = f0 * (1 + 0.25 * np.sin(2 * np.pi * rng.uniform(14, 22) * t_(d)))
    src = osc(f, d, 'saw')
    return formant(src, [(f0 * 2.1, 1), (f0 * 3.3, 0.5)], q=6) * env(d, 0.005, None, 1, 0.03)


def sfx_alien_chatter():
    # Three very small, very confused voices conferring. Not words; just
    # squeaky gibberish blips (no voice is imitated).
    parts = []
    at = 0.0
    for _ in range(9):
        d = rng.uniform(0.05, 0.11)
        parts.append((at, _chirp(rng.uniform(900, 1500), d) * rng.uniform(0.5, 0.9)))
        at += d + rng.uniform(0.01, 0.06)
    return mix(*parts) * 1.4


def sfx_alien_eep():
    # The last one trips: a startled little *eep!*
    d = 0.22
    f = np.concatenate([glide(1300, 2200, 0.06), glide(2200, 1700, d - 0.06)])
    return formant(osc(f, d, 'saw'), [(2600, 1), (4200, 0.5)], q=6) * env(d, 0.003, None, 1, 0.08) * 1.8


# ----------------------------------------------------------------------------
# Music (seamless loops)
# ----------------------------------------------------------------------------

def drum_kick(d=0.25):
    return osc(glide(110, 40, d, 0.4), d) * env(d, 0.001, 0.07)


def drum_snare(d=0.18):
    return mix((0, bp(noise(d), 1200, 7000) * env(d, 0.001, 0.05)),
               (0, osc(190, d) * env(d, 0.001, 0.03) * 0.5))


def woodblock(f=900):
    return (osc(f, 0.05) + osc(f * 1.6, 0.05) * 0.4) * env(0.05, 0.0005, 0.01)


def shaker():
    return hp(noise(0.06), 5000) * env(0.06, 0.01, 0.02) * 0.4


def loop_render(length, events, wet=0.22, rlen=1.6):
    """events: (time, signal). Wraps the tail so the loop is seamless."""
    n = int(SR * length)
    buf = np.zeros(n + SR * 4)
    for o, s in events:
        i = int(o * SR)
        buf[i:i + len(s)] += s
    buf = reverb(buf, wet, rlen)
    out = buf[:n].copy()
    tail = buf[n:]
    k = 0
    while k < len(tail):  # wrap the tail onto the beginning
        seg = tail[k:k + n]
        out[: len(seg)] += seg
        k += n
    return out


CHORDS = {  # guitar voicings (midi)
    'Am': [45, 52, 57, 60, 64], 'G': [43, 47, 50, 55, 59, 67], 'F': [41, 48, 53, 57, 60],
    'E': [40, 47, 52, 56, 59, 64], 'Dm': [50, 57, 62, 65], 'C': [48, 52, 55, 60, 64],
    'Em': [40, 47, 52, 55, 59, 64], 'B7': [47, 51, 57, 59, 63], 'D': [50, 57, 62, 66],
}


def bgm_western_loop():
    """The main theme: galloping guitar, bass, clip-clop and a whistled melody."""
    bpm = 116
    beat = 60 / bpm
    prog = ['Am', 'Am', 'G', 'G', 'F', 'F', 'E', 'E'] * 2
    length = len(prog) * 4 * beat
    ev = []
    for bar, ch in enumerate(prog):
        t0 = bar * 4 * beat
        for b in range(4):
            tb = t0 + b * beat
            # gallop: strum - stab - stab
            ev.append((tb, strum(CHORDS[ch], 0.9, 0.012, 0.993, 0.6, seed=bar * 7 + b) * 0.55))
            ev.append((tb + beat * 0.5, strum(CHORDS[ch][-3:], 0.3, 0.008, 0.98, 0.7, seed=bar * 9 + b, down=False) * 0.35))
            ev.append((tb + beat * 0.75, strum(CHORDS[ch][-3:], 0.3, 0.008, 0.98, 0.7, seed=bar * 11 + b) * 0.35))
            ev.append((tb, woodblock(900 if b % 2 else 700) * 0.25))
            ev.append((tb + beat * 0.5, shaker()))
        root = CHORDS[ch][0] - 12
        ev.append((t0, pluck(midi(root), beat * 1.9, 0.998, 0.25, seed=bar) * 0.9))
        ev.append((t0 + 2 * beat, pluck(midi(root + 7), beat * 1.9, 0.998, 0.25, seed=bar + 50) * 0.8))
    # Whistled melody on the second pass
    mel = [(69, 1), (72, 0.5), (76, 1.5), (74, 0.5), (72, 0.5), (71, 2),
           (67, 1), (71, 0.5), (74, 1.5), (72, 0.5), (71, 0.5), (69, 2),
           (65, 1), (69, 0.5), (72, 1.5), (71, 0.5), (69, 0.5), (68, 2),
           (64, 1), (68, 0.5), (71, 1.5), (74, 1), (76, 2.0)]
    t = 8 * 4 * beat
    phrase = whistle([(n, d * beat) for n, d in mel]) * 0.28
    ev.append((t, phrase))
    return loop_render(length, ev, 0.22, 1.6)


def banjo_roll(chord, t0, beat, seed):
    """Forward roll: 8 sixteenth notes per beat-pair."""
    pattern = [0, 2, 4, 1, 3, 4, 2, 4]
    notes = CHORDS[chord]
    return [(t0 + i * beat / 4, pluck(midi(notes[p % len(notes)] + 12), 0.45, 0.985, 0.85, seed=seed + i) * 0.4)
            for i, p in enumerate(pattern)]


def sfx_banjo_hallucination():
    """FEVER-DREAM: a frantic banjo breakdown with a woozy pitch wobble."""
    bpm = 170
    beat = 60 / bpm
    prog = ['G', 'G', 'C', 'C', 'G', 'D', 'G', 'G']
    length = len(prog) * 4 * beat
    ev = []
    for bar, ch in enumerate(prog):
        t0 = bar * 4 * beat
        ev += banjo_roll(ch, t0, beat, bar * 20)
        ev += banjo_roll(ch, t0 + 2 * beat, beat, bar * 20 + 10)
        root = CHORDS[ch][0] - 12
        for b in range(4):
            ev.append((t0 + b * beat, pluck(midi(root + (0 if b % 2 == 0 else 7)), beat, 0.995, 0.3, seed=bar * 4 + b) * 0.7))
            ev.append((t0 + b * beat + beat / 2, drum_snare(0.1) * 0.25))
            ev.append((t0 + b * beat, drum_kick(0.15) * 0.4))
    out = loop_render(length, ev, 0.18, 1.0)
    # psychedelic wobble: tiny vibrato via resampling + a slow phaser sweep
    tt = np.arange(len(out)) / SR
    warp = tt + 0.0025 * np.sin(2 * np.pi * (1 / (length / 4)) * tt)
    warped = np.interp(warp % length, tt, out)
    phase = 0.5 + 0.5 * np.sin(2 * np.pi * tt / (length / 2))
    return warped * (0.8 + 0.2 * phase)


def bgm_boss():
    """Boss fights: driving low tremolo guitar, toms and an anvil on the 4."""
    bpm = 144
    beat = 60 / bpm
    riff = [40, 40, 41, 40, 43, 40, 41, 39]
    length = 8 * 4 * beat
    ev = []
    for bar in range(8):
        t0 = bar * 4 * beat
        shift = 0 if bar < 4 else (5 if bar < 6 else 7)
        for i, n in enumerate(riff):
            tt = t0 + i * beat / 2
            ev.append((tt, pluck(midi(n + shift), beat * 0.5, 0.99, 0.55, seed=bar * 8 + i) * 0.7))
            ev.append((tt, pluck(midi(n + shift + 7), beat * 0.5, 0.99, 0.5, seed=bar * 8 + i + 99) * 0.35))
        for b in range(4):
            ev.append((t0 + b * beat, drum_kick() * 0.9))
            if b in (1, 3):
                ev.append((t0 + b * beat, drum_snare() * 0.6))
            ev.append((t0 + b * beat + beat / 2, shaker() * 1.2))
        ev.append((t0 + 3 * beat, metal([(1100, 1), (2750, 0.5), (4400, 0.25)], 0.6, 0.15) * 0.25))
    # tense high tremolo strings
    for bar in range(8):
        t0 = bar * 4 * beat
        d = 4 * beat
        tt = t_(d)
        note = midi(64 + (0 if bar % 2 == 0 else 1))
        trem = osc(note, d, 'saw') * (0.6 + 0.4 * np.sin(2 * np.pi * 12 * tt))
        ev.append((t0, lp(trem, 2500) * env(d, 0.05, None, 1, 0.1) * 0.08))
    return loop_render(length, ev, 0.18, 1.2)


def harmonica(n, d):
    f = midi(n)
    tt = t_(d)
    src = osc(f * (1 + 0.01 * np.sin(2 * np.pi * 5 * tt)), d, 'square') * 0.5 + osc(f, d, 'saw') * 0.5
    return formant(src, [(f * 2, 0.6), (1400, 1), (2600, 0.4)], q=3) * env(d, 0.06, None, 1, 0.2) * 1.5


def bgm_night():
    """Night Shift: slow, lonely twang, harmonica and crickets."""
    bpm = 72
    beat = 60 / bpm
    prog = ['Em', 'Em', 'C', 'C', 'Am', 'Am', 'B7', 'B7']
    length = len(prog) * 4 * beat
    ev = []
    for bar, ch in enumerate(prog):
        t0 = bar * 4 * beat
        notes = CHORDS[ch]
        for i, idx in enumerate([0, 2, 3, 4, 3, 2]):
            ev.append((t0 + i * beat * 2 / 3, pluck(midi(notes[idx % len(notes)]), 2.0, 0.997, 0.4, seed=bar * 10 + i) * 0.4))
        ev.append((t0, pluck(midi(notes[0] - 12), 4 * beat, 0.999, 0.2, seed=bar + 300) * 0.6))
    mel = [(71, 2), (69, 1), (67, 1), (64, 4), (67, 2), (69, 1), (71, 1), (72, 4),
           (69, 2), (67, 1), (64, 1), (62, 4), (63, 2), (66, 2), (71, 4)]
    t = 0
    for n, d in mel:
        ev.append((t * beat, harmonica(n, d * beat * 0.95) * 0.12))
        t += d
    # crickets
    for k in range(int(length * 1.5)):
        tc = rng.uniform(0, length - 0.3)
        chirp = osc(4300, 0.12) * (np.sin(2 * np.pi * 30 * t_(0.12)) > 0) * env(0.12, 0.005, None, 1, 0.02) * 0.04
        ev.append((tc, chirp))
    return loop_render(length, ev, 0.35, 2.4)


def bgm_title():
    """Title screen: a lazy, sun-baked guitar and whistle by the drive-thru."""
    bpm = 92
    beat = 60 / bpm
    prog = ['Am', 'G', 'F', 'E', 'Am', 'G', 'F', 'E']
    length = len(prog) * 4 * beat
    ev = []
    for bar, ch in enumerate(prog):
        t0 = bar * 4 * beat
        notes = CHORDS[ch]
        for i in range(8):
            idx = [0, 2, 3, 4, 2, 3, 4, 3][i]
            ev.append((t0 + i * beat / 2, pluck(midi(notes[idx % len(notes)]), 1.2, 0.995, 0.45, seed=bar * 8 + i) * 0.35))
        ev.append((t0, pluck(midi(notes[0] - 12), 4 * beat, 0.999, 0.2, seed=bar + 900) * 0.55))
        ev.append((t0 + 2 * beat, woodblock(800) * 0.12))
    mel = [(76, 1.5), (74, 0.5), (72, 2), (71, 1.5), (72, 0.5), (74, 2),
           (72, 1.5), (71, 0.5), (69, 2), (68, 4)]
    ev.append((4 * 4 * beat, whistle([(n, d * beat) for n, d in mel]) * 0.25))
    return loop_render(length, ev, 0.3, 2.0)


# ---- Main menu: "Something's Up at the Drive-Thru" --------------------------
# An original tiptoeing tune for the menu only: pizzicato strings, upright
# bass, a honky-tonk saloon piano, a little banjo and brushes. Playful and a
# bit suspicious (someone is up to something behind the counter), never
# scary. D minor, 104 BPM, 32 bars (~74 s), seamless.

def _mrng(seed):
    return np.random.default_rng(10_000 + seed)


def pizz(n, d=0.45, vel=1.0, seed=0):
    """Pizzicato string: a short, woody Karplus-Strong pluck with a body."""
    x = pluck(midi(n), d, 0.982, 0.55, seed=seed)
    body = bp(x, 250, 2600)
    return (0.6 * x + 0.7 * body) * env(d, 0.002, d * 0.35) * vel


def upright(n, d=0.5, vel=1.0, seed=0):
    """Upright bass: a round, thumpy low pluck."""
    x = pluck(midi(n), d, 0.995, 0.18, seed=seed)
    thump = osc(midi(n), d) * env(d, 0.003, 0.12) * 0.5
    return lp(x + thump, 900) * env(d, 0.002, None, 1, 0.05) * vel


def saloon_piano(n, d=0.6, vel=1.0, seed=0):
    """Honky-tonk upright piano: stretched partials, two strings out of tune."""
    t = t_(d)
    f0 = midi(n)
    out = np.zeros(len(t))
    for cents in (-7, 8):
        f = f0 * 2 ** (cents / 1200)
        for k in range(1, 9):
            fk = f * k * np.sqrt(1 + 0.0004 * k * k)
            if fk > SR / 2.2:
                break
            out += np.sin(2 * np.pi * fk * t) * np.exp(-t * (1.6 + 0.7 * k)) / k ** 1.25
    hammer = bp(_mrng(seed).uniform(-1, 1, len(t)), 1500, 6000) * env(d, 0.0005, 0.008) * 0.25
    tone = lp(out * 0.5 + hammer, 1800 + 3200 * vel)
    return tone * env(d, 0.002, None, 1, 0.06) * vel


def banjo(n, d=0.5, vel=1.0, seed=0):
    """Banjo: bright and twangy, with the drum-head ring."""
    x = pluck(midi(n), d, 0.988, 0.95, seed=seed)
    ring = bp(x, 1800, 5200)
    return (0.5 * x + 0.8 * ring) * env(d, 0.001, d * 0.4) * vel


def brush(d=0.22, vel=1.0, seed=0):
    r = _mrng(seed)
    swish = bp(r.uniform(-1, 1, int(SR * d)), 2500, 9000)
    return swish * env(d, 0.012, 0.07) * 0.35 * vel


def snap(seed=0):
    r = _mrng(seed)
    d = 0.08
    return (bp(r.uniform(-1, 1, int(SR * d)), 1800, 5000) * env(d, 0.0005, 0.012)
            + osc(2100, d) * env(d, 0.0005, 0.006) * 0.3) * 0.55


MENU_CHORDS = {  # (bass root, comping voicing) in midi
    'Dm': (38, [57, 62, 65]), 'Gm': (43, [58, 62, 67]), 'Bb': (46, [58, 62, 65]),
    'A7': (45, [55, 61, 64]), 'F': (41, [57, 60, 65]), 'Gm6': (43, [58, 64, 67]),
}

# The tiptoe tune (bars of (beat, note, length)); None is a held breath.
MENU_A = [
    [(0, 62, .5), (1, 65, .5), (1.5, 69, .5), (2, 68, .25), (2.25, 69, .5)],
    [(0.5, 70, .5), (1, 69, .5), (1.5, 67, .5), (2, 65, .5), (2.5, 64, .5), (3, 62, .75)],
    [(0, 67, .5), (1, 70, .5), (1.5, 74, .5), (2, 73, .25), (2.25, 74, .5), (3, 72, .5), (3.5, 70, .5)],
    [(0, 69, .5), (1, 65, .5), (2, 62, .5), (3, 64, .25), (3.25, 65, .25), (3.5, 66, .25)],
    [(0, 67, .5), (0.5, 70, .5), (1, 74, .5), (2, 72, .5), (2.5, 70, .5), (3, 69, .5), (3.5, 67, .5)],
    [(0, 69, .5), (1, 73, .5), (1.5, 76, .5), (2, 79, .75), (3, 76, .25), (3.25, 73, .25), (3.5, 69, .5)],
    [(0, 74, .5), (1, 62, .25), (1.25, 62, .25), (2, 69, .5), (3, 62, .5)],
    [(0, 61, .5), (0.5, 64, .5), (1, 67, .5), (1.5, 70, .5), (2, 69, .5), (2.5, 68, .5),
     (3, 67, .25), (3.25, 66, .25), (3.5, 65, .25), (3.75, 64, .25)],
]
MENU_A_PROG = ['Dm', 'Dm', 'Gm', 'Dm', 'Bb', 'A7', 'Dm', 'A7']
MENU_B = [
    [(0, 74, 1), (1, 72, .5), (1.5, 70, .5), (2, 69, 1), (3, 70, .5), (3.5, 72, .5)],
    [(0, 72, 1.5), (1.5, 69, .5), (2, 65, 1)],
    [(0, 67, .5), (0.5, 70, .5), (1, 74, .5), (1.5, 77, .5), (2, 76, .5), (2.5, 74, .5), (3, 73, 1)],
    [(0, 76, .5), (1, 73, .5), (2, 69, .5), (2.5, 67, .5), (3, 64, 1)],
    [(0, 74, .5), (0.5, 77, .5), (1, 74, .5), (1.5, 72, .5), (2, 70, 1), (3, 72, .5), (3.5, 74, .5)],
    [(0, 72, .5), (0.5, 74, .5), (1, 72, .5), (1.5, 69, .5), (2, 65, 1.5)],
    [(0, 67, .5), (1, 70, .5), (2, 76, .5), (3, 74, .5)],
    # The suspicious pause: one held note, then the strings creep back in.
    [(0, 73, 1.5), (2, 64, .25), (2.5, 67, .25), (3, 70, .25), (3.5, 73, .25)],
]
MENU_B_PROG = ['Bb', 'F', 'Gm', 'A7', 'Bb', 'F', 'Gm6', 'A7']


def bgm_menu():
    """Main menu theme: original, quirky and a little suspicious."""
    bpm = 104
    beat = 60 / bpm
    bars = 32
    length = bars * 4 * beat
    hum = _mrng(1)
    ev = []

    def at(bar, b):  # a hair of human timing
        return max(0.0, (bar * 4 + b) * beat + hum.normal(0, 0.006))

    sections = [('A', 0), ('A2', 8), ('B', 16), ('A3', 24)]
    for name, start in sections:
        prog = MENU_B_PROG if name == 'B' else MENU_A_PROG
        tune = MENU_B if name == 'B' else MENU_A
        for i in range(8):
            bar = start + i
            ch = prog[i]
            root, voicing = MENU_CHORDS[ch]
            nxt_root = MENU_CHORDS[(prog + prog)[i + 1]][0]
            # Upright bass: a tiptoe two-feel in A, a sly walk in B.
            if name == 'B':
                walk = [root, root + 7, root + 5 if i % 2 else root + 3, nxt_root + (1 if nxt_root < root + 6 else -1)]
            else:
                walk = [root, None, root + 7, nxt_root - 1 if i % 2 else None]
            for b, n in enumerate(walk):
                if n is None:
                    continue
                ev.append((at(bar, b), upright(n, beat * 0.9, 0.85 + hum.uniform(-.08, .08), seed=bar * 4 + b)))
            # Saloon piano comping: soft off-beat stabs (2 and 4).
            if name != 'A' or i >= 4:
                for b in (1, 3):
                    for k, n in enumerate(voicing):
                        ev.append((at(bar, b) + k * 0.006, saloon_piano(n, beat * 0.55, 0.32, seed=bar * 9 + b * 3 + k) * 0.32))
            # The tune: pizzicato first, the piano takes it in A2 and B, and
            # both (piano an octave up, quieter) in the last A.
            for b, n, dur in tune[i]:
                if name in ('A', 'A3'):
                    ev.append((at(bar, b), pizz(n, max(0.25, dur * beat * 1.1), 1.5, seed=bar * 31 + int(b * 4))))
                if name in ('A2', 'B'):
                    ev.append((at(bar, b), saloon_piano(n + 12, max(0.35, dur * beat * 1.6), 0.6, seed=bar * 37 + int(b * 4)) * 0.75))
                if name == 'A3':
                    ev.append((at(bar, b) + 0.01, saloon_piano(n + 12, max(0.3, dur * beat * 1.4), 0.5, seed=bar * 41 + int(b * 4)) * 0.45))
            # Pizzicato answers under the piano in A2: a two-note shrug.
            if name == 'A2' and i % 2 == 1:
                ev.append((at(bar, 3), pizz(voicing[0], 0.3, 0.55, seed=bar)))
                ev.append((at(bar, 3.5), pizz(voicing[2], 0.3, 0.55, seed=bar + 1)))
            # A little banjo: light forward rolls in A2 and B, every other bar.
            if name in ('A2', 'B') and i % 2 == 0:
                roll = [voicing[0] + 12, voicing[1] + 12, voicing[2] + 12, voicing[1] + 12]
                for k, n in enumerate(roll):
                    ev.append((at(bar, 2 + k * 0.5), banjo(n, 0.45, 0.28, seed=bar * 13 + k)))
            # Brushes on 2 and 4, a whisper of shaker, a soft kick on 1.
            for b in (1, 3):
                ev.append((at(bar, b), brush(0.22, 0.8 + hum.uniform(-.1, .1), seed=bar * 2 + b)))
            for b8 in range(8):
                if b8 % 2:
                    ev.append((at(bar, b8 / 2), shaker() * 0.35))
            ev.append((at(bar, 0), drum_kick(0.2) * 0.22))
            # Tick-tock woodblock (someone's watching the clock), A sections only.
            if name in ('A', 'A3'):
                for b in range(4):
                    ev.append((at(bar, b), woodblock(1150 if b % 2 == 0 else 880) * 0.07))
            # A finger snap at the end of each phrase.
            if i in (3, 7):
                ev.append((at(bar, 3.5), snap(seed=bar) * 0.6))
    x = loop_render(length, ev, 0.26, 1.8)
    # Gentle glue: a soft limiter keeps it moderate and even (no spiky
    # snaps or kicks poking out of the mix).
    x = x / (np.max(np.abs(x)) + 1e-9)
    return np.tanh(1.5 * x) / np.tanh(1.5)


# ---- The extended story: one tune per place (Chapters 5-9) ------------------
# Same band (plucked guitar, whistle, harmonica, woodblock), each place in
# its own key, tempo and mood, so a new chapter sounds like a new place.

CHORDS.update({
    'A': [45, 52, 57, 61, 64], 'E7': [40, 47, 50, 56, 59, 64],
    'Cmaj7': [48, 52, 55, 59, 64], 'Fmaj7': [41, 48, 52, 57, 60],
    'Bb': [46, 53, 58, 62, 65],
})


def theremin(notes, beat):
    """A wobbly sine 'theremin' line (Area 57): long glides between notes."""
    out = []
    t = 0.0
    for n, d in notes:
        dur = d * beat
        tt = t_(dur)
        f = midi(n) * (1 + 0.012 * np.sin(2 * np.pi * 5.5 * tt))
        out.append((t, osc(f, dur) * env(dur, 0.12, None, 1, 0.25) * 0.5))
        t += dur
    return out


def bgm_motel():
    """The Roadside Motel: a lazy poolside lounge strum, a sleepy whistle."""
    bpm = 84
    beat = 60 / bpm
    prog = ['E', 'E', 'A', 'A', 'E', 'E', 'B7', 'B7']
    length = len(prog) * 4 * beat
    ev = []
    for bar, ch in enumerate(prog):
        t0 = bar * 4 * beat
        notes = CHORDS[ch]
        for i, idx in enumerate([0, 3, 2, 4, 3, 2, 4, 3]):
            ev.append((t0 + i * beat / 2, pluck(midi(notes[idx % len(notes)]), 1.4, 0.996, 0.5, seed=bar * 8 + i) * 0.33))
        ev.append((t0, pluck(midi(notes[0] - 12), 4 * beat, 0.999, 0.2, seed=bar + 1200) * 0.55))
        for b in range(4):
            ev.append((t0 + b * beat + beat / 2, shaker() * 0.8))
    mel = [(68, 2), (71, 1), (73, 1), (71, 4), (69, 2), (68, 1), (66, 1), (64, 4),
           (68, 2), (71, 1), (76, 1), (75, 4), (73, 2), (71, 2), (68, 4)]
    ev.append((0, whistle([(n, d * beat) for n, d in mel]) * 0.22))
    return loop_render(length, ev, 0.32, 2.0)


def bgm_grocery():
    """The Grocery Store: aisle-five easy listening (a bossa shuffle)."""
    bpm = 104
    beat = 60 / bpm
    prog = ['Cmaj7', 'Cmaj7', 'Am', 'Am', 'Dm', 'Dm', 'G', 'G']
    length = len(prog) * 4 * beat
    ev = []
    clave = [0, 1.5, 3, 4.5, 6]  # in eighths over two bars, bossa-ish
    for bar, ch in enumerate(prog):
        t0 = bar * 4 * beat
        notes = CHORDS[ch]
        for k, off in enumerate([0, 1.5, 2.5, 3.5]):
            ev.append((t0 + off * beat, strum(notes[-4:], 0.35, 0.006, 0.985, 0.6, seed=bar * 5 + k, down=k % 2 == 0) * 0.3))
        ev.append((t0, pluck(midi(notes[0] - 12), 1.4 * beat, 0.998, 0.25, seed=bar + 1300) * 0.6))
        ev.append((t0 + 2 * beat, pluck(midi(notes[0] - 5), 1.4 * beat, 0.998, 0.25, seed=bar + 1350) * 0.5))
        if bar % 2 == 0:
            for c in clave:
                ev.append((t0 + c * beat, woodblock(1200) * 0.18))
    mel = [(72, 1.5), (71, 0.5), (69, 2), (67, 4), (69, 1.5), (71, 0.5), (72, 2), (74, 4),
           (77, 1.5), (76, 0.5), (74, 2), (72, 2), (71, 2), (67, 4)]
    ev.append((4 * beat * 0, whistle([(n, d * beat) for n, d in mel]) * 0.2))
    return loop_render(length, ev, 0.25, 1.6)


def bgm_area57():
    """Area 57: a tiptoe bass, a theremin and a radar ping. Nothing suspicious."""
    bpm = 96
    beat = 60 / bpm
    prog = ['Em', 'Em', 'C', 'C', 'Em', 'Em', 'B7', 'B7']
    length = len(prog) * 4 * beat
    ev = []
    for bar, ch in enumerate(prog):
        t0 = bar * 4 * beat
        root = CHORDS[ch][0] - 12
        for b in range(4):
            ev.append((t0 + b * beat, pluck(midi(root + (0, 7, 12, 7)[b]), beat * 0.9, 0.994, 0.3, seed=bar * 4 + b) * 0.6))
        ev.append((t0, metal([(1760, 1), (3520, 0.3)], 0.5, 0.25) * 0.08))  # radar ping
        ev.append((t0 + 2 * beat, shaker() * 0.6))
    mel = [(76, 2), (79, 2), (78, 3), (74, 1), (76, 4), (72, 2), (71, 2), (75, 4),
           (76, 2), (83, 2), (81, 3), (79, 1), (78, 8)]
    ev += [(t, x * 0.16) for t, x in theremin(mel, beat)]
    return loop_render(length, ev, 0.38, 2.6)


def bgm_factory():
    """The Burger Factory: an assembly-line gallop, anvils on the beat."""
    bpm = 120
    beat = 60 / bpm
    prog = ['Dm', 'Dm', 'Bb', 'Bb', 'Dm', 'Dm', 'A', 'A']
    length = len(prog) * 4 * beat
    ev = []
    for bar, ch in enumerate(prog):
        t0 = bar * 4 * beat
        notes = CHORDS[ch]
        root = notes[0] - 12
        for i in range(8):
            ev.append((t0 + i * beat / 2, pluck(midi(root + (0, 0, 12, 0, 7, 0, 12, 10)[i]), beat * 0.45, 0.99, 0.5, seed=bar * 8 + i) * 0.55))
        for b in range(4):
            ev.append((t0 + b * beat, drum_kick(0.2) * 0.6))
            ev.append((t0 + b * beat, metal([(900, 1), (2250, 0.45), (3600, 0.2)], 0.35, 0.1) * (0.14 if b % 2 else 0.2)))
            ev.append((t0 + b * beat + beat / 2, shaker() * 0.9))
        ev.append((t0, strum(notes[-4:], 0.6, 0.008, 0.99, 0.6, seed=bar + 1400) * 0.3))
    mel = [(74, 1), (74, 0.5), (77, 0.5), (76, 2), (74, 1), (72, 1), (70, 2), (69, 2),
           (74, 1), (74, 0.5), (77, 0.5), (81, 2), (79, 1), (77, 1), (76, 4)]
    t = 4 * 4 * beat
    for n, d in mel:
        ev.append((t, harmonica(n, d * beat * 0.9) * 0.1))
        t += d * beat
    return loop_render(length, ev, 0.2, 1.2)


def bgm_corporate():
    """Corporate Headquarters: a pompous little march for the board."""
    bpm = 108
    beat = 60 / bpm
    prog = ['C', 'C', 'F', 'C', 'C', 'G', 'F', 'G']
    length = len(prog) * 4 * beat
    ev = []
    for bar, ch in enumerate(prog):
        t0 = bar * 4 * beat
        notes = CHORDS[ch]
        for b in range(4):
            ev.append((t0 + b * beat, pluck(midi(notes[0] - 12 + (0 if b % 2 == 0 else 7)), beat * 0.8, 0.996, 0.3, seed=bar * 4 + b) * 0.6))
            ev.append((t0 + b * beat + beat / 2, strum(notes[-3:], 0.25, 0.005, 0.98, 0.7, seed=bar * 9 + b) * 0.25))
            if b in (1, 3):
                ev.append((t0 + b * beat, drum_snare(0.12) * 0.3))
        ev.append((t0, drum_kick() * 0.5))
    mel = [(72, 1), (76, 1), (79, 2), (77, 1), (76, 1), (74, 2), (72, 1), (74, 1), (76, 1), (77, 1), (79, 4),
           (81, 1), (79, 1), (77, 2), (76, 1), (74, 1), (72, 2), (71, 2), (74, 2), (72, 4)]
    t = 0.0
    for n, d in mel:
        ev.append((t, harmonica(n, d * beat * 0.9) * 0.11))
        t += d * beat
    return loop_render(length, ev, 0.28, 1.8)


def bgm_mothership():
    """Area 58, the Mothership: a bright retro space gallop. Theremin lead,
    a bubbling arpeggio, a soft radar ping. Still a Western underneath."""
    bpm = 112
    beat = 60 / bpm
    prog = ['G', 'G', 'Em', 'Em', 'C', 'D', 'G', 'D']
    length = len(prog) * 4 * beat
    ev = []
    for bar, ch in enumerate(prog):
        t0 = bar * 4 * beat
        notes = CHORDS[ch]
        root = notes[0] - 12
        for b in range(4):
            ev.append((t0 + b * beat, pluck(midi(root + (0, 7, 12, 7)[b]), beat * 0.85, 0.994, 0.3, seed=bar * 4 + b) * 0.55))
            if b in (1, 3):
                ev.append((t0 + b * beat, shaker() * 0.7))
        # The bubbling arpeggio (the tanks).
        for i in range(8):
            n = notes[-3:][i % 3] + 12
            ev.append((t0 + i * beat / 2, pluck(midi(n), beat * 0.4, 0.985, 0.7, seed=bar * 8 + i + 900) * 0.16))
        ev.append((t0, drum_kick(0.2) * 0.45))
        ev.append((t0 + 2 * beat, metal([(1568, 1), (3136, 0.3)], 0.5, 0.25) * 0.06))
    mel = [(79, 2), (83, 2), (81, 3), (79, 1), (76, 4), (74, 2), (76, 2), (78, 4),
           (79, 2), (86, 2), (84, 3), (83, 1), (81, 4), (79, 4)]
    ev += [(t, x * 0.15) for t, x in theremin(mel, beat)]
    return loop_render(length, ev, 0.32, 2.2)


# ----------------------------------------------------------------------------

MUSIC = ['bgm_western_loop', 'sfx_banjo_hallucination', 'bgm_boss', 'bgm_night', 'bgm_title', 'bgm_menu',
         'bgm_motel', 'bgm_grocery', 'bgm_area57', 'bgm_factory', 'bgm_corporate',
         'bgm_mothership']
# The place tunes are denser: lower peaks put them at the main theme's
# loudness (about 0.15 RMS), so a new chapter never jumps in volume.
MUSIC_PEAK = {'bgm_menu': 0.72, 'bgm_motel': 0.63, 'bgm_grocery': 0.63, 'bgm_area57': 0.72,
              'bgm_mothership': 0.68}
# Loudness targets (peak) so the mix is balanced without code changes.
QUIET = {'sfx_siren': 0.55, 'sfx_spark': 0.5, 'sfx_tractor_beam': 0.6, 'sfx_car_horn': 0.7, 'sfx_ketchup_clog': 0.75, 'sfx_unplug': 0.7,
         'sfx_fever_end': 0.65, 'sfx_alvie_meow': 0.75,
         'sfx_ui_tap': 0.35, 'sfx_hoofstep': 0.4, 'sfx_chew': 0.45, 'sfx_casing_tink': 0.45,
         'sfx_wind': 0.5, 'sfx_radio_click': 0.55, 'sfx_shaker': 0.5, 'sfx_miss': 0.55,
         'sfx_crunch': 0.6, 'sfx_coin': 0.6, 'sfx_wiper_scrub': 0.55}


def write(name, x, music=False):
    x = hp(x, 25 if music else 40)  # no rumble / DC offset
    x = fades(x, 0.0 if music else 0.002, 0.0 if music else 0.02)
    x = norm(x, MUSIC_PEAK.get(name, 0.8) if music else QUIET.get(name, 0.89))
    pcm = (x * 32767).astype(np.int16)
    os.makedirs(OUT, exist_ok=True)
    for ext in ('wav', 'mp3'):
        old = os.path.join(OUT, f'{name}.{ext}')
        if os.path.exists(old):
            os.remove(old)
    if music:
        wavfile.write(os.path.join(OUT, f'{name}.wav'), SR, pcm)
        return
    with tempfile.NamedTemporaryFile(suffix='.wav', delete=False) as tmp:
        wavfile.write(tmp.name, SR, pcm)
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', tmp.name, '-ac', '1',
                    '-codec:a', 'libmp3lame', '-b:a', '96k', os.path.join(OUT, f'{name}.mp3')], check=True)
    os.remove(tmp.name)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--only', nargs='*')
    args = ap.parse_args()
    gens = {k: v for k, v in globals().items() if (k.startswith('sfx_') or k.startswith('bgm_')) and callable(v)}
    for name, fn in sorted(gens.items()):
        if args.only and name not in args.only:
            continue
        x = fn()
        write(name, x, music=name in MUSIC)
        print(f'{name:28s} {len(x) / SR:5.2f}s')


if __name__ == '__main__':
    sys.exit(main())
