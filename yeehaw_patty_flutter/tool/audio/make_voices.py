#!/usr/bin/env python3
"""Voices every line in the game with Piper, a free, offline text-to-speech
engine. Nothing here runs in the game: it writes ordinary .mp3 files and a
Dart table, so the app needs no new dependency and works offline.

    pip install piper-tts librosa faster-whisper
    python3 tool/audio/extract_lines.py > tool/audio/voice_lines.json
    python3 tool/audio/make_voices.py --models ~/piper-voices

Writes:
  assets/audio/vo_*.mp3       one file per line (two takes for lines that
                              come back all shift)
  lib/game/voice_bank.dart    which file voices which line, and its length

Every clip is checked with an offline speech recognizer (Whisper) and
re-synthesized if it came out garbled.

Voice models (download from huggingface.co/rhasspy/piper-voices). All
three characters use one model whose license allows commercial use:
  en_US-libritts_r-medium   LibriTTS-R, CC BY 4.0 (credit in
                            docs/VOICE_CREDITS.md)

`--preview DIR` instead renders the casting samples for the web playtest:
three candidate voices per character, a few lines each.
"""

import argparse
import hashlib
import io
import json
import random
import re
import subprocess
import sys
import tempfile
import wave
from difflib import SequenceMatcher
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
AUDIO = ROOT / 'assets' / 'audio'
BANK = ROOT / 'lib' / 'game' / 'voice_bank.dart'
LINES = Path(__file__).resolve().parent / 'voice_lines.json'

LIBRITTS = 'en_US-libritts_r-medium'

# Each character: a model + speaker, and how they talk. `late` is the
# second take, used from Wave 6 on (and for a repeat): Alvie wearier,
# Patty more unhinged, Linda even flatter.
#   length: >1 slower. noise: expressiveness. noisew: rhythm wobble.
#   pitch: semitones (shifted after synthesis, tempo kept).
CAST = {
    'alvie': dict(
        model=LIBRITTS, speaker=533, length=1.3, noise=0.55, noisew=0.6,
        pitch=-1.0, eq='bass=g=3:f=140,treble=g=-2',
        late=dict(length=1.45, noise=0.42, noisew=0.5, pitch=-1.6),
    ),
    'patty': dict(
        model=LIBRITTS, speaker=853, length=0.9, noise=0.8, noisew=0.9,
        pitch=0.8, eq='treble=g=2',
        late=dict(length=0.84, noise=0.95, noisew=1.0, pitch=1.6),
    ),
    'linda': dict(
        model=LIBRITTS, speaker=220, length=1.75, noise=0.25, noisew=0.3,
        pitch=-1.2, eq='highpass=f=90',
        late=dict(length=1.95, noise=0.15, noisew=0.25, pitch=-1.6),
    ),
}

# The casting call for the web playtest: the cast above first, then two
# alternatives each (all commercial-use licenses).
CANDIDATES = {
    'alvie': [
        dict(CAST['alvie'], label='A: LibriTTS-R #533 (chosen)'),
        dict(CAST['alvie'], speaker=137, label='B: LibriTTS-R #137'),
        dict(CAST['alvie'], model='en_US-norman-medium', speaker=None,
             label='C: Norman (public domain)'),
    ],
    'patty': [
        dict(CAST['patty'], label='A: LibriTTS-R #853 (chosen)'),
        dict(CAST['patty'], speaker=796, label='B: LibriTTS-R #796'),
        dict(CAST['patty'], model='en_US-kristin-medium', speaker=None,
             pitch=2.0, label='C: Kristin (public domain)'),
    ],
    'linda': [
        dict(CAST['linda'], label='A: LibriTTS-R #220 (chosen)'),
        dict(CAST['linda'], speaker=1, label='B: LibriTTS-R #1'),
        dict(CAST['linda'], model='en_US-kathleen-low', speaker=None,
             pitch=0, label='C: Kathleen (CC0)'),
    ],
}
PREVIEW_LINES = {
    'alvie': ["I'm not even gonna acknowledge that.",
              'Well, there goes accounting.',
              'Kitchen says the ice cream machine is fine.',
              'Bold choice. Wrong, but bold.'],
    'patty': ['A fair! Corn dogs!', 'YEE-HAW.',
              'EAT MUSTARD, YOU PATTY!', "Linda, you're a ten."],
    'linda': ['THAT IS CLASSIFIED.', 'I HAVE BEEN PROBED BY BETTER AUDITORS.',
              'STILL FASTER THAN ACCOUNTING.', 'CAN WE GO HOME NOW.'],
}

# Lines that keep the file names the game already knows (docs/VOICE_RECORDING.md).
NAMED = {
    ('alvie', 'Well, there goes accounting.'): 'vo_alvie_accounting',
    ('alvie', '...Not bad, cowgirl.'): 'vo_alvie_streak',
    ('alvie', "You're down to one hat. Just saying."): 'vo_alvie_near_death',
    ('alvie', 'Here comes management.'): 'vo_alvie_boss',
    ('alvie', 'A salad. Really.'): 'vo_alvie_salad',
    ('alvie', "...Mrrrow. Don't tell anyone."): 'vo_alvie_petted',
    ('alvie', "I'm not seeing this."): 'vo_alvie_ufo',
    ('linda', 'THAT IS CLASSIFIED.'): 'vo_linda_classified',
}

# Shouts with no speech bubble (the game plays them by file name).
SHOUTS = {
    'vo_patty_yeehaw': ('patty', 'YEE-HAW.', 'Yee haaaw!'),
    'vo_patty_eat_mustard': ('patty', 'EAT MUSTARD, YOU PATTY!',
                             'Eat mustard, you patty!'),
    'vo_patty_boss_kill': ('patty', 'Order up.', 'Order up.'),
    'vo_patty_salad': ('patty', 'Ugh. A salad?', 'Ugh. A salad?'),
    'vo_patty_game_over': ('patty', '...I asked for no pickles.',
                           '... I asked for no pickles.'),
}

# The tiny aliens: nonsense syllables, sped up and pitched way up.
GIBBERISH = [
    'Zib zorb, nee nee kalop?', 'Blib! Blib blorp.', 'Meeka zoo, tik tik.',
    'Oonga bleep, oonga blorp!', 'Zzt. Pib pib pib?', 'Kreeb nob, sploo!',
    'Nim nim, zarga zoop.', 'Bweep? Bweep bweep!',
]
SQUEAKS = ['Eep!', 'Meep!', 'Yip!', 'Eek!', 'Wheep!', 'Pip!']

# Words the voice gets wrong, respelled for the voice only (the caption
# keeps the real word). [[ ... ]] is raw phonemes (eSpeak IPA, as Piper
# reads them). Found by tool/audio/review_voices.py and by ear.
PHONETIC = [
    # "LIVE-stock" rhymes with five: the model said "liv-stock" from the
    # plain spelling; a slightly longer /a/ opens the diphthong.
    (r"\blivestock\b", '[[ lˈaːɪvstˌɑːk ]]'),
    # Dropping the g broke the stem: "sig-nin", "rittin", "fillin", "comm-in".
    (r"\bsignin'", '[[ sˈaɪnɪn ]]'),
    (r"\bwritin'", "wrytin'"),
    (r"\bfilin'", '[[ fˈaːɪlɪn ]]'),
    (r"\bcomin'", "cummin'"),
    # The noun: "a REE-fund", "a buh-FAY".
    (r"\ba refund\b", 'a ree-fund'),
    (r"\bbuffet\b", '[[ bʌfˈeɪ ]]'),
    # A purr-meow, not the letters M-R-R.
    (r"\bmrrrow\b", '[[ mˈɜːɹaʊ ]]'),
    # The letters, said clearly (it came out "however").
    (r"\bHR\b", 'H. R.'),
    # The extended story (found by the recognizer check):
    # "Porcelinda" -> a breath after "of course".
    (r"\bOf course Linda\b", 'Oh, of course. Linda'),
    # "the dawn. Afloat?"
    # "tried to scan her"
    (r"\bthe scanner\b", 'the scan-ner'),
    # The Mothership: "Define VIG", "my head is floatin'".
    (r"\bDefine 'big\.'", 'Define. Big!'),
    (r"\bMy hat is\b", 'My hat, is'),
]

# Words that keep their g in the drawl ("accountin'" was heard as "a count").
# ("investigatin'" was heard as "investing at"; "writin'" as "rain").
DRAWL_KEEP = {'accounting', 'investigating', 'writing', 'containing',
              'kidding', 'floating'}

NUMBERS = {'1987': 'nineteen eighty-seven', '400': 'four hundred',
           '4.5': 'four point five', '3': 'three', '2': 'two'}


def spoken(speaker, text):
    """What the voice actually reads (the bubble keeps the original)."""
    if re.fullmatch(r'\s*\*.*\*\s*', text):
        return None  # a stage direction: no voice
    t = re.sub(r'\s*\(\d+\)', '', text)  # 'one (1) more' reads once
    t = re.sub(r'\(([^)]*)\)', r'\1', t)
    for k, v in NUMBERS.items():
        t = re.sub(rf'(?<![\d.]){re.escape(k)}(?![\d.])', v, t)
    if speaker == 'linda' or t.isupper():
        # Bubbles shout in capitals; the voice shouldn't spell them out.
        t = t.lower()
        t = re.sub(r'(^|[.!?]\s+)([a-z])', lambda m: m.group(1) + m.group(2).upper(), t)
        t = re.sub(r"\bi\b", 'I', t)
    if speaker in ('alvie', 'patty'):
        # A little drawl: droppin' the g.
        t = re.sub(r"\b(\w{3,})ing\b",
                   lambda m: m.group(0) if m.group(0).lower() in DRAWL_KEEP
                   else m.group(1) + "in'", t)
    if speaker == 'patty':
        t = re.sub(r'(?<!\.)\.$', '!', t.strip())
    for pat, sub in PHONETIC:
        t = re.sub(pat, sub, t, flags=re.I)
    return t.strip()


def readable(say):
    """The spoken text with phonemes turned back into words, for the
    speech-recognizer check."""
    back = {'lˈaːɪvstˌɑːk': 'livestock', 'sˈaɪnɪn': 'signing',
            'fˈaːɪlɪn': 'filing',
            'ɹˈiːfʌnd': 'refund', 'bʌfˈeɪ': 'buffet', 'mˈɜːɹaʊ': ''}
    return re.sub(r'\[\[\s*(.*?)\s*\]\]', lambda m: back.get(m.group(1), ''),
                  say).replace('H. R.', 'HR').replace("wrytin'", "writing") \
        .replace("fylin'", 'filing').replace("cummin'", 'coming') \
        .replace('ree-fund', 'refund').replace('Oh, of course. Linda', 'Of course Linda') \
        .replace('scan-ner', 'scanner')


# Vowel checks: (word as heard, lowest F1 in Hz at the start of its first
# vowel). /aI/ opens wide (~1000 Hz in Patty's voice, as in "five"); the
# wrong /I/ stays near 450 Hz.
VOWELS = {'livestock': ('stock', 800), 'filing': ('fil', 650)}


def slug(speaker, text):
    words = re.sub(r"[^a-z0-9 ]", '', text.lower()).split()[:4]
    h = hashlib.sha1(f'{speaker}|{text}'.encode()).hexdigest()[:4]
    return f"vo_{speaker}_{'_'.join(words) or 'line'}_{h}"


_voices = {}


def voice(models, name):
    from piper import PiperVoice
    if name not in _voices:
        _voices[name] = PiperVoice.load(str(Path(models) / f'{name}.onnx'))
    return _voices[name]


def synth(models, cfg, text):
    from piper import SynthesisConfig
    v = voice(models, cfg['model'])
    buf = io.BytesIO()
    with wave.open(buf, 'wb') as w:
        v.synthesize_wav(text, w, syn_config=SynthesisConfig(
            speaker_id=cfg.get('speaker'), length_scale=cfg['length'],
            noise_scale=cfg['noise'], noise_w_scale=cfg['noisew']))
    return buf.getvalue()


def encode(wav_bytes, out, pitch=0.0, eq=None, extra=None, rate=None):
    """Trim, re-pitch, level and encode one clip as small mono MP3."""
    with wave.open(io.BytesIO(wav_bytes)) as w:
        sr = w.getframerate()
    f = rate or 2 ** (pitch / 12)
    chain = [
        'silenceremove=start_periods=1:start_threshold=-48dB',
        'areverse', 'silenceremove=start_periods=1:start_threshold=-48dB',
        'areverse',
    ]
    if abs(f - 1) > 1e-3:
        chain += [f'asetrate={sr * f:.0f}', f'aresample={sr}']
        if rate is None:
            chain.append(f'atempo={1 / f:.4f}')  # keep the pace
    if eq:
        chain.append(eq)
    if extra:
        chain.append(extra)
    chain += ['loudnorm=I=-16:TP=-1.5:LRA=9', 'apad=pad_dur=0.05']
    with tempfile.NamedTemporaryFile(suffix='.wav') as tmp:
        tmp.write(wav_bytes)
        tmp.flush()
        subprocess.run(
            ['ffmpeg', '-v', 'error', '-y', '-i', tmp.name, '-af', ','.join(chain),
             '-ac', '1', '-ar', '22050', '-c:a', 'libmp3lame', '-b:a', '48k',
             '-map_metadata', '-1', str(out)], check=True)
    return duration_ms(out)


def duration_ms(path):
    out = subprocess.run(
        ['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of',
         'csv=p=0', str(path)], capture_output=True, text=True, check=True)
    return round(float(out.stdout) * 1000)


_asr = None


def heard(path):
    global _asr
    import librosa
    from faster_whisper import WhisperModel
    if _asr is None:
        _asr = WhisperModel('base.en', device='cpu', compute_type='int8')
    y, _ = librosa.load(str(path), sr=16000)
    segs, _ = _asr.transcribe(y, beam_size=1, language='en')
    return ' '.join(s.text for s in segs)


DIGITS = {'1': 'one', '2': 'two', '3': 'three', '4': 'four', '5': 'five',
          '10': 'ten', '400': 'four hundred', '1987': 'nineteen eighty seven'}


def words(t):
    t = t.lower().replace("in'", 'ing').replace('-', ' ')
    t = re.sub(r'\d+', lambda m: f" {DIGITS.get(m.group(0), m.group(0))} ", t)
    return re.sub(r"[^a-z0-9' ]", ' ', t).split()


def score(said, wanted):
    return SequenceMatcher(None, words(said), words(wanted)).ratio()


_asr_words = None


def first_vowel_f1(path, word):
    """F1 (Hz) near the start of the first vowel of [word] (or of the word
    before it, when the recognizer splits "lyve stock")."""
    global _asr_words
    import librosa
    import numpy as np
    from faster_whisper import WhisperModel
    if _asr_words is None:
        # The small model places word boundaries far better than base.en.
        _asr_words = WhisperModel('small.en', device='cpu', compute_type='int8')
    y, sr = librosa.load(str(path), sr=16000)
    segs, _ = _asr_words.transcribe(y, language='en', word_timestamps=True)
    ws = [w for s in segs for w in s.words]
    start = None
    for i, w in enumerate(ws):
        t = w.word.lower().strip(" .,?!'-")
        if word in t:
            split = t.startswith(word) and i > 0 and len(t) <= len(word) + 2
            start = ws[i - 1].start if split else w.start
            break
    if start is None:
        return None
    seg = y[int(start * sr):int((start + 0.3) * sr)]
    hop, win = int(0.01 * sr), int(0.025 * sr)
    e = np.array([np.sqrt(np.mean(seg[i:i + win] ** 2))
                  for i in range(0, max(0, len(seg) - win), hop)])
    if not len(e):
        return None
    loud = np.where(e > e.max() * 0.35)[0]
    if not len(loud):
        return None
    f1s, k = [], loud[0]
    while k < len(e) and e[k] > e.max() * 0.35 and k < loud[0] + 15:
        fr = seg[k * hop:k * hop + win] * np.hamming(win)
        fr = np.append(fr[0], fr[1:] - 0.63 * fr[:-1])
        roots = [z for z in np.roots(librosa.lpc(fr, order=12)) if np.imag(z) >= 0]
        fs = sorted(x for x in np.angle(roots) * sr / (2 * np.pi) if 250 < x < 3500)
        if fs:
            f1s.append(fs[0])
        k += 1
    return float(np.percentile(f1s, 75)) if f1s else None


def render_line(models, cfg, text, out, check=True, tries=5, good=0.8):
    """Synthesizes until the recognizer understands it (keeps the best), and
    any vowel listed in VOWELS comes out right."""
    best = None
    words_ = readable(text)
    for _ in range(tries):
        ms = encode(synth(models, cfg, text), out, cfg.get('pitch', 0), cfg.get('eq'))
        s = score(heard(out), words_) if check else 1.0
        for w, (part, low) in VOWELS.items():
            if check and w in words_.lower():
                f1 = first_vowel_f1(out, part)
                if f1 is None or f1 < low:
                    s = min(s, 0.3)  # the very thing we're fixing: reject
        if best is None or s > best[0]:
            best = (s, out.read_bytes(), ms)
        if s >= good:
            break
    out.write_bytes(best[1])
    return best[2], best[0]


def take(cfg, late):
    c = dict(cfg)
    if late:
        c.update(cfg['late'])
    return c


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--models', help='folder of Piper .onnx voices')
    ap.add_argument('--lengths-only', action='store_true',
                    help='just re-measure the vo_ files (after dropping in a '
                         'real recording with tool/audio/process_voice.py)')
    ap.add_argument('--preview', help='render casting samples here instead')
    ap.add_argument('--no-check', action='store_true')
    ap.add_argument('--only-missing', action='store_true',
                    help='keep every vo_ file that already exists and only '
                         'synthesize lines that have none (new dialogue)')
    ap.add_argument('--redo', help='comma-separated vo_ names (or @file) to '
                    're-synthesize; every other file is kept')
    ap.add_argument('--index', help='write the web playtest voice page index '
                    '(JSON) here, from the bank and --preview samples')
    args = ap.parse_args()
    check = not args.no_check
    if args.lengths_only:
        return refresh_lengths()
    if args.index:
        return write_index(Path(args.index))
    if not args.models:
        ap.error('--models is required')

    if args.preview:
        return preview(args.models, Path(args.preview), check)

    lines = json.loads(LINES.read_text())
    keep = args.only_missing or bool(args.redo)
    redo = set()
    if args.redo:
        spec = args.redo
        if spec.startswith('@'):
            spec = Path(spec[1:]).read_text()
        redo = {n.strip() for n in re.split(r'[,\s]+', spec) if n.strip()}
        for n in redo:
            (AUDIO / f'{n}.mp3').unlink(missing_ok=True)
    if not keep:
        for old in AUDIO.glob('vo_*.mp3'):
            old.unlink()
    bank, clips, report = {}, {}, []

    def make(cfg, say, name):
        out = AUDIO / f'{name}.mp3'
        if keep and out.exists():
            clips[name] = duration_ms(out)
            return
        ms, s = render_line(args.models, cfg, say, out, check,
                            tries=12 if name in redo else 5,
                            good=0.85 if name in redo else 0.8)
        clips[name] = ms
        report.append((s, name, say))
        print(f'  new: {name}', file=sys.stderr)

    for i, line in enumerate(lines):
        who, text = line['speaker'], line['text']
        say = spoken(who, text)
        if not say:
            continue
        base = NAMED.get((who, text)) or slug(who, text)
        lates = [False, True] if line['kind'] == 'pool' else [False]
        files = []
        for late in lates:
            name = base + ('_late' if late else '')
            make(take(CAST[who], late), say, name)
            files.append(name)
        key = f"{who}|{' '.join(text.strip().lower().split())}"
        bank[key] = files
        print(f'[{i + 1}/{len(lines)}] {who}: {text}', file=sys.stderr)
    for name, (who, _, say) in SHOUTS.items():
        make(CAST[who], say, name)
    gib, squeaks = [], []
    rng = random.Random(7)
    for kind, texts, rate, out_list in (
        ('gibberish', GIBBERISH, 1.85, gib), ('squeak', SQUEAKS, 2.1, squeaks)
    ):
        for j, t in enumerate(texts):
            name = f'vo_alien_{kind}_{j + 1:02d}'
            out_list.append(name)
            if keep and (AUDIO / f'{name}.mp3').exists():
                clips[name] = duration_ms(AUDIO / f'{name}.mp3')
                continue
            cfg = dict(CAST['patty'], length=0.8, noise=0.9)
            wavb = synth(args.models, cfg, t)
            clips[name] = encode(
                wavb, AUDIO / f'{name}.mp3',
                rate=rate * rng.uniform(0.95, 1.08),
                extra='vibrato=f=11:d=0.25,volume=0.8')
    write_bank(bank, clips, gib, squeaks)
    report.sort()
    print('lowest recognizer scores:', file=sys.stderr)
    for s, name, say in report[:12]:
        print(f'  {s:.2f} {name}: {say}', file=sys.stderr)
    total = sum(p.stat().st_size for p in AUDIO.glob('vo_*.mp3'))
    print(f'{len(clips)} clips, {total / 1e6:.1f} MB', file=sys.stderr)


def write_index(out):
    """Every line with its takes, for the playtest's voice page."""
    # (dart format may wrap an entry over several lines.)
    bank = dict(re.findall(r"^  '((?:alvie|patty|linda)\|.*?)': \[(.*?)\],",
                           BANK.read_text(), flags=re.M | re.S))
    by_who = {'alvie': [], 'patty': [], 'linda': [], 'aliens': []}
    for line in json.loads(LINES.read_text()):
        key = f"{line['speaker']}|{' '.join(line['text'].strip().lower().split())}"
        key = key.replace("'", "\\'")
        if key in bank:
            files = re.findall(r"'([^']+)'", bank[key])
            by_who[line['speaker']].append(dict(text=line['text'], takes=files))
    for name, (who, text, _) in SHOUTS.items():
        by_who[who].append(dict(text=text + '  (shout)', takes=[name]))
    clips = re.findall(r"^  '(vo_alien_[a-z_0-9]+)':", BANK.read_text(), flags=re.M)
    for c in clips:
        kind, n = c.split('_')[2], int(c.split('_')[3])
        by_who['aliens'].append(dict(text=f'{kind.title()} #{n}', takes=[c]))
    cast = out.parent / 'cast' / 'cast.json'
    out.write_text(json.dumps(dict(
        cast=json.loads(cast.read_text()) if cast.exists() else {},
        lines=by_who), indent=1))


def refresh_lengths():
    """Re-measures every vo_ file listed in the bank, so a re-recorded
    line keeps its bubble up for as long as the new take runs."""
    text = BANK.read_text()

    def measure(m):
        name = m.group(1)
        for ext in ('mp3', 'm4a', 'wav', 'aac'):
            f = AUDIO / f'{name}.{ext}'
            if f.exists():
                return f"  '{name}': {duration_ms(f)},"
        return m.group(0)

    BANK.write_text(re.sub(r"^  '(vo_[a-z0-9_]+)': \d+,$", measure, text, flags=re.M))


def dart_str(s):
    return "'" + s.replace('\\', '\\\\').replace("'", "\\'").replace('$', '\\$') + "'"


def write_bank(bank, clips, gib, squeaks):
    out = [
        '// GENERATED by tool/audio/make_voices.py. Do not edit by hand.',
        "// Which recorded take(s) voice each line, and how long every voice file runs.",
        '',
        "/// 'speaker|line' (see VoiceDirector.key) -> files, in take order",
        '/// (early shift, then late shift).',
        'const Map<String, List<String>> voiceLines = {',
    ]
    for k in sorted(bank):
        files = ', '.join(dart_str(f) for f in bank[k])
        out.append(f'  {dart_str(k)}: [{files}],')
    out += ['};', '', '/// Every vo_ file -> length in milliseconds.',
            'const Map<String, int> voiceClipMs = {']
    for k in sorted(clips):
        out.append(f'  {dart_str(k)}: {clips[k]},')
    out += ['};', '', "/// The tiny aliens' gibberish and squeaks.",
            'const List<String> alienGibberish = [']
    out += [f'  {dart_str(g)},' for g in gib]
    out += ['];', 'const List<String> alienSqueaks = [']
    out += [f'  {dart_str(g)},' for g in squeaks]
    out += ['];', '']
    BANK.write_text('\n'.join(out))


def preview(models, outdir, check):
    """Casting samples: every candidate voice reading the same lines."""
    outdir.mkdir(parents=True, exist_ok=True)
    manifest = {}
    for who, cands in CANDIDATES.items():
        manifest[who] = []
        for ci, cfg in enumerate(cands):
            samples = []
            for li, text in enumerate(PREVIEW_LINES[who]):
                name = f'{who}_{ci}_{li}.mp3'
                render_line(models, cfg, spoken(who, text), outdir / name, check, tries=3)
                samples.append(dict(file=name, text=text))
            manifest[who].append(dict(label=cfg['label'], samples=samples))
    (outdir / 'cast.json').write_text(json.dumps(manifest, indent=1))


if __name__ == '__main__':
    main()
