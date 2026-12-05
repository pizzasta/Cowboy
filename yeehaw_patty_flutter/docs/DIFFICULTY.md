# Difficulty and pacing

> **Note (December 2026):** this is a historical record. Since it was written, shake-to-unclog became tap-to-unclog (No-Shake Mode is gone) and the ice cream machine left normal play.

Playtesters found Waves 4–10 nearly impossible and Waves 7–13 cluttered.
This page records how that was measured, what changed, and how to check it
again. The rules are pinned by `test/difficulty_test.dart`.

## Measuring with human reaction times

The old balance bot reacted almost instantly, so it could not show what a
person feels. `test/balance/balance_sim.dart` now has a realistic player
(`SIM_SKILL=human`):

- 0.45–0.75 s to notice a new target, plus 0.04 s for each live target
  beyond three, plus 0.15 s while a banner, the intercom or Alvie is talking.
- Thumb travel by Fitts' law (0.08 + 0.1·log2(1 + D/2r) s) and 0.12 s of
  visuomotor lag; 0.3–0.45 s between taps; 12% of taps miss.
- 2.5 s of hands to clear a clog (3 s for ranch); sticks with a target for
  up to 2.5 s instead of flicking between them; takes a salad 6% of the time.
- Starter revolver, no assist, normal touch play on a 390×844 phone.

```
SIM_SKILL=human SIM_DIFFICULTY=classic SIM_RUNS=200 flutter test test/balance/balance_sim.dart
```

On the old rules this player cleared Wave 10 in **0 of 30** runs (median:
died in Wave 4).

## Results now (200 runs each, starter weapon, no assist)

Share of runs that clear Wave 10:

| Difficulty | Realistic player | Beginner bot | Average bot | Skilled bot |
|---|---|---|---|---|
| Casual  | 90% | 74% | 97% | 100% |
| Classic | about 40% | 38% | 90% | 100% |
| Outlaw  | under 1% | 4% | 58% | 99% |

Every main story encounter (the UFO, the gas station, the livestock show,
the glow party, the endings) plays on Casual.

## The three settings (Settings → Difficulty, starts with the next shift)

| | Casual | Classic | Outlaw |
|---|---|---|---|
| Hats | 5 | 3 | 3 |
| Time between burgers | ×1.45 | ×1 | ×0.92 |
| Burger speed | ×0.8 | ×1 | ×1 (never faster) |
| Target size | ×1.15 | ×1 | ×1 |
| Boss health | ×0.65 | ×1 | ×1.25 |
| Breather between events | ×1.6 | ×1 | ×0.8 |
| Most targets at once | 5 | 6 | 8 |
| Specials (salads, ghost peppers, sliders…) | fewer | as designed | more |
| A hat back after a boss win | yes | yes | no |

Outlaw is harder through more targets and patterns, not more speed.

## Pacing rules (all difficulties)

- **One special event at a time.** A hazard (clog, ranch, ice cream
  machine), a special target, a boss or a story scene never overlaps
  another, and each is followed by a breather before the next.
- **A capped crowd.** No more live targets than the cap above, except a
  slider box opening.
- **Staggered arrivals.** Stampedes come in pairs, not all at once; spawning
  thins out while an alien scene plays.
- **Text never hides a target.** Banners and speech bubbles fade to
  see-through where they cover a live target.
- **Busy screens calm down.** From Wave 6, when the screen is busy, fewer
  particles and floating numbers, slower background motion, a slightly dimmer
  backdrop, and only essential lines from Alvie.
- **Bosses telegraph.** The Night Shift boss shows a "!" and a whoosh before
  each throw, with steady gaps between attacks.
- **The story waits for quiet.** Alien scenes start in a lull and the boss
  waits for a scene to finish. The first UFO comes in the player's first
  Wave 1 with the road thinned out, and Wave 1 waits for the whole
  abduction and parade (`ufo_first_shift_test.dart`).

## The curve

Spawn gaps step down gently across Waves 1–10 (1.65 s to 1.28 s), speed
rises about 3% a wave (was 5.5%), and Wave 1 on Classic is unchanged. The
biggest remaining hat costs on Classic are the angry customers (Waves 5 and
9), the Wave 7 boss, and taking the Supersize gamble.

## The extended story (Chapters 5–10)

Each new place resets the intensity: its first wave is easier than the last
place's final wave, and it brings exactly one new idea, on its first wave.
The secret last chapter, Area 58 (the Mothership, Waves 26–30), has five
waves: two to settle in, then zero gravity arrives on its own easier wave
(burgers drift on a fixed, readable loop: aim where they are going), then
the Control Room and the Final Pickle. Its pace never exceeds the original
Wave 8.

Realistic player, 40 runs, starter weapon, starting at the chapter:

| Difficulty | Corporate (Waves 23–25) | Mothership (Waves 26–30) |
|---|---|---|
| Casual  | | 100% finish the story |
| Classic | 68% clear Wave 25 | 83% clear Wave 30 |

Most Mothership hats are lost on Waves 29–30 (the boss and its side
orders), to plain burgers rather than any one mechanic.

```
SIM_SKILL=human SIM_DIFFICULTY=casual SIM_RUNS=40 SIM_START_WAVE=26 flutter test test/balance/balance_sim.dart
```
