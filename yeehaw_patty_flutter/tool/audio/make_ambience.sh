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
# Motel: a pool filter burbling, an ice machine hum, a soft breeze.
syn m1.wav pinknoise gain -12 bandpass 700 500h tremolo 6.5 35 tremolo 0.4 40 gain -6
syn m2.wav sine 60 sine 180 remix - gain -32
syn m3.wav brownnoise gain -12 lowpass 450 tremolo 0.08 55 gain -4
sox -m m1.wav m2.wav m3.wav -b 16 motel.wav
# Grocery: fluorescent buzz and the freezer aisle's steady hum.
syn g1.wav sine 120 sine 360 remix - gain -32
syn g2.wav square 120 gain -12 lowpass 1600 gain -34
syn g3.wav pinknoise gain -12 lowpass 700 gain -10
sox -m g1.wav g2.wav g3.wav -b 16 grocery.wav
# Area 57: open desert wind and a faint, steady electrical whine.
syn a1.wav brownnoise gain -12 lowpass 550 tremolo 0.06 75
syn a2.wav sine 3100 tremolo 0.31 60 gain -36
syn a3.wav pinknoise gain -12 bandpass 1200 500h tremolo 0.19 70 gain -14
sox -m a1.wav a2.wav a3.wav -b 16 area57.wav
# Factory: machinery thrumming at a slow, regular beat.
syn f1.wav brownnoise gain -10 lowpass 300 tremolo 1.5 60
syn f2.wav square 55 gain -12 lowpass 400 gain -26
syn f3.wav pinknoise gain -12 bandpass 2500 1000h tremolo 3 70 gain -18
sox -m f1.wav f2.wav f3.wav -b 16 factory.wav
# Corporate: office air conditioning and a quiet room tone.
syn o1.wav pinknoise gain -12 lowpass 900 gain -6
syn o2.wav sine 100 remix - gain -36
syn o3.wav brownnoise gain -12 lowpass 200 tremolo 0.05 30 gain -6
sox -m o1.wav o2.wav o3.wav -b 16 corporate.wav
# Mothership: a deep engine hum, life support, and the tanks bubbling.
syn s1.wav sine 48 sine 96 remix - tremolo 0.13 25 gain -26
syn s2.wav pinknoise gain -12 lowpass 700 tremolo 0.09 40 gain -10
syn s3.wav pinknoise gain -12 bandpass 900 600h tremolo 7.5 70 tremolo 0.37 60 gain -18
sox -m s1.wav s2.wav s3.wav -b 16 mothership.wav

python3 - <<'PY'
import wave, numpy as np
for n in ('desert', 'gas', 'fair', 'night', 'motel', 'grocery', 'area57',
          'factory', 'corporate', 'mothership'):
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
for n in desert gas fair night motel grocery area57 factory corporate mothership; do
  ffmpeg -loglevel error -y -i "${n}_loop.wav" \
    -af "loudnorm=I=-30:TP=-6:LRA=7" -ar 22050 -ac 1 -b:a 40k \
    "$OUT/amb_${n}.mp3"
done
ls -la "$OUT"/amb_*.mp3
