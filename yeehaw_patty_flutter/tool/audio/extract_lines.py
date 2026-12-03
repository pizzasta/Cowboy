#!/usr/bin/env python3
"""Lists every line Alvie, Patty and Linda can say, straight from the code.

    python3 tool/audio/extract_lines.py > tool/audio/voice_lines.json

Reads the dialogue where it lives (alvie_dialogue.dart, linda.dart and the
conversation in yeehaw_game.dart) so the voice script never drifts from the
speech bubbles. `make_voices.py` turns the list into audio. A test
(test/voice_test.dart) checks that every line the game shows has a voice.
"""

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GAME = ROOT / 'lib' / 'game'

# A Dart string literal (single or double quoted, no raw/triple strings here).
LIT = r"""(?:'(?:[^'\\\n]|\\.)*'|"(?:[^"\\\n]|\\.)*")"""
# Adjacent literals ('a ' 'b') are one string.
LITS = rf'{LIT}(?:\s*{LIT})*'


def unquote(group):
    parts = re.findall(LIT, group)
    out = ''
    for p in parts:
        body = p[1:-1]
        body = body.replace("\\'", "'").replace('\\"', '"').replace('\\$', '$')
        out += body
    return out


def literals_in(text):
    """Each string (joined across adjacent literals) in [text]."""
    return [unquote(m.group(0)) for m in re.finditer(LITS, text)]


def block(src, start_pattern):
    """The bracketed block that follows [start_pattern]."""
    m = re.search(start_pattern, src)
    if not m:
        raise SystemExit(f'not found: {start_pattern}')
    i = m.end()
    opener = src[i - 1]
    closer = {'[': ']', '{': '}', '(': ')'}[opener]
    depth = 1
    j = i
    while depth:
        c = src[j]
        if c in "'\"":
            q = c
            j += 1
            while src[j] != q:
                j += 2 if src[j] == '\\' else 1
        elif c == opener:
            depth += 1
        elif c == closer:
            depth -= 1
        j += 1
    return src[i : j - 1]


def call_args(src, start):
    """The text of a call's first arguments from [start] to its first named
    argument or closing paren (whichever comes first, at depth 0)."""
    depth = 0
    j = start
    while j < len(src):
        c = src[j]
        if c in "'\"":
            q = c
            j += 1
            while src[j] != q:
                j += 2 if src[j] == '\\' else 1
        elif c in '([{':
            depth += 1
        elif c in ')]}':
            if depth == 0:
                break
            depth -= 1
        elif depth == 0 and re.match(r'(priority|patience|hold)\s*:', src[j:]):
            break
        j += 1
    return src[start:j]


def main():
    lines = []  # (speaker, text, kind)

    def add(speaker, text, kind):
        text = text.strip()
        if text and (speaker, text) not in [(s, t) for s, t, _ in lines]:
            lines.append((speaker, text, kind))

    alvie = (GAME / 'alvie_dialogue.dart').read_text()
    for name in ('lines', 'managerLines'):
        body = block(alvie, rf'static const Map<AlvieMoment, List<String>> {name} = \{{')
        for t in literals_in(body):
            add('alvie', t, 'pool')

    linda = (GAME / 'linda.dart').read_text()
    for name in ('openers', 'mutters', 'afterUfo', 'lines'):
        for t in literals_in(block(linda, rf'static const {name} = \[')):
            add('linda', t, 'pool')

    game = (GAME / 'yeehaw_game.dart').read_text()
    for t in literals_in(block(game, r'static const _lindaDamageLines = \[')):
        add('linda', t, 'pool')
    ignore = re.search(rf'const ignore = ({LIT});', game)
    ignore = unquote(ignore.group(1)) if ignore else None

    def speaker_args(speaker, start, kind):
        args = call_args(game, start)
        found = literals_in(args)
        for t in found:
            if '${s.lowScore}' in t:
                for score in ('3', '4.5', '2'):
                    add(speaker, t.replace('${s.lowScore}', score), kind)
            elif '$' not in t:
                add(speaker, t, kind)
        if re.fullmatch(r'\s*ignore\s*,?\s*', args) and ignore:
            add(speaker, ignore, kind)

    for m in re.finditer(r'BanterLine\(\s*Speaker\.(\w+),', game):
        speaker_args(m.group(1), m.end(), 'story')
    for m in re.finditer(r'\bl\(\s*Speaker\.(\w+),', game):
        speaker_args(m.group(1), m.end(), 'story')
    # Wave banter helpers: a(...) is Alvie, p(...) is Patty.
    wave = block(game, r'void _queueWaveBanter\(int n\) \{')
    for m in re.finditer(rf'\b([ap])\(({LITS}|ignore)\)', wave):
        who = 'alvie' if m.group(1) == 'a' else 'patty'
        t = ignore if m.group(2) == 'ignore' else unquote(m.group(2))
        add(who, t, 'wave')
    for m in re.finditer(rf'(?:alvieSayLine|_alvieLine)\(({LITS})\)', game):
        add('alvie', unquote(m.group(1)), 'story')
    for m in re.finditer(rf'\.\.line\s*=\s*({LITS})', game):
        add('linda', unquote(m.group(1)), 'story')

    json.dump(
        [{'speaker': s, 'text': t, 'kind': k} for s, t, k in lines],
        sys.stdout,
        indent=1,
        ensure_ascii=False,
    )
    print()


if __name__ == '__main__':
    main()
