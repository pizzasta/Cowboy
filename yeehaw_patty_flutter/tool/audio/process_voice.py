#!/usr/bin/env python3
"""Turn raw phone recordings into game-ready voice lines.

    python3 tool/audio/process_voice.py ~/Downloads/yeehaw.m4a vo_patty_yeehaw
    python3 tool/audio/process_voice.py take3.wav vo_karen_manager --character karen

Any format ffmpeg reads works (.m4a from iPhone Voice Memos, .mp3, .wav,
.ogg ...). The result lands in assets/audio/<name>.mp3 and the game picks it
up automatically. The character is guessed from the file name if not given.

What it does: trims silence at both ends, removes rumble and hiss, levels
the loudness so every line sits at the same volume, and adds a light
character flavor (Patty: bright and punchy; Karen: a harsh "mid-rant" edge;
Linda: dry, deadpan and close).
"""

import argparse
import os
import shutil
import subprocess
import sys

OUT = os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'audio')

COMMON = [
    # Trim leading/trailing silence (keeps the natural breath before a line).
    'silenceremove=start_periods=1:start_threshold=-45dB:start_silence=0.08',
    'areverse',
    'silenceremove=start_periods=1:start_threshold=-45dB:start_silence=0.12',
    'areverse',
    'highpass=f=80',          # phone handling rumble
    'afftdn=nf=-30',          # light hiss reduction
]

CHARACTER = {
    'alvie': [
        # Male, low and dry: warmth in the chest, no pitch shift (record it
        # low), and a gentle compressor so the mumbles still read.
        'highpass=f=70',
        'equalizer=f=140:t=q:w=1.0:g=3',      # chest
        'equalizer=f=3000:t=q:w=1.0:g=-2',    # less bite: he's tired
        'acompressor=threshold=-20dB:ratio=3:attack=10:release=120:makeup=3',
    ],
    'patty': [
        'equalizer=f=3500:t=q:w=1.2:g=4',     # presence: bright, cutting
        'equalizer=f=250:t=q:w=1.0:g=-3',     # less boxy
        'acompressor=threshold=-18dB:ratio=4:attack=5:release=80:makeup=3',
    ],
    'karen': [
        'highpass=f=180',
        'equalizer=f=2200:t=q:w=0.8:g=6',     # nasal, shouty
        'asoftclip=type=tanh',                # a little strain in the voice
        'acompressor=threshold=-20dB:ratio=6:attack=3:release=60:makeup=4',
    ],
    'linda': [
        'equalizer=f=150:t=q:w=1.0:g=3',      # close-mic, unbothered
        'lowpass=f=7000',
        'acompressor=threshold=-22dB:ratio=3:attack=10:release=120:makeup=2',
    ],
}

FINAL = ['loudnorm=I=-16:TP=-1.5:LRA=7', 'afade=t=in:d=0.01']


def guess(name):
    for c in CHARACTER:
        if c in name:
            return c
    return 'patty'


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('input', help='your raw recording (any format)')
    ap.add_argument('name', help='game file name, e.g. vo_patty_yeehaw')
    ap.add_argument('--character', choices=sorted(CHARACTER), help='voice flavor (default: from the name)')
    args = ap.parse_args()
    if not shutil.which('ffmpeg'):
        sys.exit('ffmpeg is needed: https://ffmpeg.org/download.html')
    if not os.path.exists(args.input):
        sys.exit(f'not found: {args.input}')
    name = args.name.removesuffix('.mp3')
    character = args.character or guess(name)
    chain = ','.join(COMMON + CHARACTER[character] + FINAL)
    os.makedirs(OUT, exist_ok=True)
    out = os.path.join(OUT, f'{name}.mp3')
    for ext in ('wav', 'm4a', 'ogg', 'aac'):  # one file per name
        old = os.path.join(OUT, f'{name}.{ext}')
        if os.path.exists(old):
            os.remove(old)
    subprocess.run(
        ['ffmpeg', '-y', '-loglevel', 'error', '-i', args.input, '-af', chain,
         '-ac', '1', '-ar', '44100', '-codec:a', 'libmp3lame', '-b:a', '128k', out],
        check=True,
    )
    print(f'{character:6s} -> {os.path.normpath(out)}')


if __name__ == '__main__':
    main()
