#!/usr/bin/env bash
# Location ambience beds, synthesized from noise and tones with SoX (free,
# no samples, nothing to license). Each bed's tail is crossfaded into its
# head so it loops without a seam, then levelled and encoded small.
#
#   tool/audio/make_ambience.sh        (needs sox, ffmpeg, python3 + numpy)
set -euo pipefail
OUT="$(cd "$(dirname "$0")/../.." && pwd)/assets/audio"
W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT
cd "$W"
R=22050; D=26
syn() { sox -n -r $R -c 1 -b 16 "$1" synth $D "${@:2}"; }

# Drive-thru: desert wind, gusting slowly.
syn w1.wav brownnoise gain -12 lowpass 600 tremolo 0.09 70
syn w2.wav pinknoise gain -12 bandpass 900 400h tremolo 0.23 80 gain -12
sox -m w1.wav w2.wav -b 16 desert.wav
# Gas station: the neon's electric hum over a low breeze.
syn h1.wav sine 120 sine 240 remix - gain -30
syn h2.wav square 120 gain -12 lowpass 900 tremolo 0.4 30 gain -28
syn h3.wav brownnoise gain -12 lowpass 400 tremolo 0.11 60 gain -6
sox -m h1.wav h2.wav h3.wav -b 16 gas.wav
# County fair: a distant crowd murmuring.
syn c1.wav pinknoise gain -10 bandpass 500 300h tremolo 3.1 40 tremolo 0.21 50
syn c2.wav pinknoise gain -10 bandpass 1100 500h tremolo 4.3 45 tremolo 0.13 60 gain -4
syn c3.wav brownnoise gain -12 lowpass 250 gain -4
sox -m c1.wav c2.wav c3.wav -b 16 fair.wav
# After hours: crickets and a night breeze.
syn k1.wav sine 4300 tremolo 28 100 tremolo 1.7 100 gain -22
syn k2.wav sine 4700 tremolo 31 100 tremolo 1.13 100 gain -26
syn k3.wav brownnoise gain -12 lowpass 500 tremolo 0.07 60
sox -m k1.wav k2.wav k3.wav -b 16 night.wav

python3 - <<'PY'
import wave, numpy as np
for n in ('desert', 'gas', 'fair', 'night'):
    with wave.open(f'{n}.wav') as f:
        rate = f.getframerate()
        a = np.frombuffer(f.readframes(f.getnframes()), np.int16).astype(np.float32)
    x = 2 * rate  # crossfade the last 2 s into the first 2 s
    body, tail = a[:-x].copy(), a[-x:]
    k = np.linspace(0, 1, x)
    body[:x] = body[:x] * k + tail * (1 - k)
    with wave.open(f'{n}_loop.wav', 'wb') as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(rate)
        f.writeframes(np.clip(body, -32768, 32767).astype(np.int16).tobytes())
PY
for n in desert gas fair night; do
  ffmpeg -loglevel error -y -i "${n}_loop.wav" \
    -af "loudnorm=I=-30:TP=-6:LRA=7" -ar 22050 -ac 1 -b:a 40k \
    "$OUT/amb_${n}.mp3"
done
ls -la "$OUT"/amb_*.mp3
