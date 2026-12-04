# Voice recording kit

> **Every line now has a voice.** The game ships with synthesized voices for
> Alvie, Patty, Linda and the tiny aliens, made offline with Piper (see
> `docs/VOICE_CREDITS.md` and `tool/audio/make_voices.py`). This kit is for
> replacing any of them with a real recording later: record the line, save
> it over the file of the same name, then run
> `python3 tool/audio/make_voices.py --lengths-only` so the game knows how
> long the new take runs. Bank file names for every line are in
> `lib/game/voice_bank.dart`.

Six lines that matter (plus two extras), about 10 minutes with a phone. They're what make clips funny, so it's worth a few takes each.

## How to record

1. Use a closet or a car: soft surfaces make the cleanest sound. Turn off fans and the TV.
2. Use the phone's voice memo app, held about a hand's width from your mouth, slightly to the side so the P's and B's don't pop.
3. Do **3 takes of each line**, with a short pause between them, and keep the best. Over-acting is right: the game is loud and silly.
4. Don't worry about silence at the start or end, background hum or volume. The script fixes all of that.

## Turn a take into a game file

```bash
python3 tool/audio/process_voice.py ~/Downloads/yeehaw.m4a vo_patty_yeehaw
```

The second word is the file name from the table. The script cleans it up and saves it to `assets/audio/`, and the game uses it on the next build. Needs `ffmpeg` (`brew install ffmpeg` on a Mac).

## The lines

A silent comedy doesn't get a 10. Record these six first: the four punchlines plus the two clip-spreaders. Each one plays at its moment, and the music dips under it automatically so the line always lands.

### The six that matter (silent until recorded)

| # | File | Who | Line | When it plays | Delivery |
|---|---|---|---|---|---|
| 1 | `vo_patty_yeehaw` | Patty | "YEE-HAW." | Entering FEVER-DREAM | Pure joy, a war cry. Stretch the "HAAAW". |
| 2 | `vo_patty_eat_mustard` | Patty | "EAT MUSTARD, YOU PATTY!" | Entering FEVER-DREAM (alternates with #1) | Unhinged, like it's the best line she's ever thought of. |
| 3 | `vo_karen_manager` | Karen | "I WANT TO SPEAK TO THE FRONTIER MANAGER!" | The Angry Customer arrives | Shrill and self-important. Lean on "FRONTIER". |
| 4 | `vo_karen_unacceptable` | Karen | "THIS. IS. UNACCEPTABLE." | You shot the customer | Each word its own sentence. Full stops. |
| 5 | `vo_patty_boss_kill` | Patty | "Order up." | The boss kill-cam | Cool, quiet, one-liner hero. Not shouted. |
| 6 | `vo_patty_salad` | Patty | "Ugh. A salad?" | You shot a salad | Disgusted, like she stepped in something. This one is in every first run. |

### Nice to have

| File | Who | Line | When it plays | Delivery |
|---|---|---|---|---|
| `vo_patty_game_over` | Patty | "...I asked for no pickles." | Game over | Defeated, almost a whisper. |
| `vo_linda_classified` | Linda | "That is classified." | Tapping Linda | Bored office voice. Chewing gum is a bonus. |

### Alvie the Cat (male voice)

Alvie is a **male** cat: a low, dry, deadpan voice, like a night-shift
manager who has seen everything. Never cute, never high-pitched. Until a line
is recorded he meows (pitched low). Speak low rather than pitching it down
afterwards; the script's Alvie preset (picked from the `vo_alvie_` name) adds
chest warmth without changing the pitch.

| File | Line | When it plays | Delivery |
|---|---|---|---|
| `vo_alvie_streak` | "...Not bad, cowgirl." | High Noon streak | Grudging respect, barely awake. |
| `vo_alvie_near_death` | "You're down to one hat. Just saying." | Last hat | Flat, mildly concerned. |
| `vo_alvie_boss` | "Here comes management." | A boss arrives | Bored dread. |
| `vo_alvie_salad` | "A salad. Really." | You shot a salad | Deeply disappointed dad. |
| `vo_alvie_petted` | "...Mrrrow. Don't tell anyone." | You petted him | Purring, a little embarrassed. |
| `vo_alvie_ufo` | "I'm not seeing this." | The UFO shows up | Deadpan, eyes closed. |
| `vo_alvie_accounting` | "Well, there goes accounting." | The UFO leaves with Linda | Unbothered, like he's noting the weather. |

## Tips

- Patty and Karen can be the same person: Karen just needs a higher, tighter voice.
- To try a different flavor, add `--character patty`, `--character karen` or `--character linda`.
- To remove a line, delete its file from `assets/audio/` and that moment goes silent again.

## Fixing a mispronounced generated line

The generated voices read a respelled script; the captions never change.
Add the word to `PHONETIC` in `tool/audio/make_voices.py` (plain respelling
like `a ree-fund`, or exact phonemes in `[[ ... ]]`), then regenerate only
the affected clips:

```
python3 tool/audio/make_voices.py --models <piper models> --redo vo_alvie_im_not_filing_that_176b,vo_alvie_im_not_filing_that_176b_late
```

Each take is scored by a speech recognizer against the caption, and words in
`VOWELS` (currently "livestock" and "filing") must also measure the right
first vowel (the "i" in "five", not "give"); a take that fails is redone.
Every other clip is left untouched.
