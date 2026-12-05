# Environmental decluttering and visual polish

> **Note (December 2026):** this is a historical record. Since it was written, shake-to-unclog became tap-to-unclog (No-Shake Mode is gone) and the ice cream machine left normal play.

The goal of this pass: you can tell a burger or a salad from the scenery
at a glance, on a small phone, with the brightness turned down, in every
location. The rule was to make the scenery quieter, not to make the targets
louder or faster. Nothing here changes spawning, speed, damage or timing.

## What changed

### The paintings (`tool/art/declutter_backdrops.py`)
The original backdrops are kept, untouched, in `tool/art/src/backdrops/`.
The script makes the shipped versions from them. Each location has its own
settings, and the work happens only where you shoot: the middle band of the
screen. The sky and the outer edges keep their detail, colour and
personality.

- **In the play band:** a gentle blur, less saturation and flatter contrast.
  Booth fronts, crowds, signage and bunting fall back into the distance.
- **Atmospheric depth:** a light haze on the ground toward the horizon
  only, so far things read as far.
- **County fair (day and night):** the Ferris wheel stays sharp and
  recognisable. Booths, crowd, strings of lights and the painted alien are
  softened into the background. The night fair loses less colour, so it
  still glows.
- **Gas station:** the station, the sign and the truck still read, but the
  centre of the lot is clear.
- **Fever Dream (pink):** keeps its colour, with less busy detail behind the
  targets.
- **Drive-thru:** the lightest touch; it was already calm.

Because the paintings are calmer, the darkening layers were eased so
nothing gets gloomier: gas station 0.08 → 0.05, county fair 0.20 → 0.13,
Fever Dream 0.15 → 0.12, after hours 0.24 → 0.20.

### Props and machines
- **Breakable props sit at the edges.** Fair barrels are at the left and
  right edges. The gas station's truck and barrel pair are at the right
  edge; the pair stays close so chain reactions still work. The desert
  cactus is off-centre. There are the same number of props, so gold is
  unchanged.
- **The ice cream machine** appears at 22% in from one side, never in the
  middle. Its plug sits on the inner side.
- **No target look-alikes:** the litter no longer includes fries, which
  looked like the curly-fry target; it's receipts and bags now.

### Animation and particles
- **The everyday fair balloons are off** (`Ambience.everydayBalloons`). The
  rare sights, including the Alvie and Linda balloons, still happen.
- **Drifting dust fades toward the centre of the screen**, so it lives at
  the edges.

### Story moments wait for a quiet beat
Linda, the alien, and the background banter scenes still all happen, but now
they wait while more than 3 burgers are on screen. They wait for at most
10 seconds into a wave, so they are never skipped (`Tuning.sceneQuietBurgers`,
`sceneQuietWait`). No dialogue, story beat, ending or interactive mechanic was
removed.

## Visual hierarchy
From loudest to quietest:

1. **Targets:** full colour and contrast; their own glow after hours.
2. **Hazards:** unchanged.
3. **Interactive props and machines:** full colour, at the edges.
4. **Scenery:** softened in the play band, detailed at the edges and in the sky.

## Before and after
Screenshots are in `docs/declutter/`. Each image shows the old build on the
left and the new one on the right, with the same frozen targets in both:

- `look1`–`look13`: every wave. Wave 9 is after hours (glow); waves 11–13
  are Night Shift.
- `fever`: Fever Dream (pink).
- `machine`, `vending`: the ice cream and vending machines.

They are also on the web playtest at `declutter.html`.

## Checks

- **Balance:** compared with a simulation of 600 runs each, average skill,
  no assist.
  - Before: wave 7.79 ± 0.07, gold 84.3.
  - After: wave 8.00 ± 0.07, gold 86.7.
  - Not harder. Both match the baseline from before the enhancement pass
    (8.06 / 7.97). So the small dip noted in `ENHANCEMENT_PASS.md` was most
    likely run-to-run noise.
- **Tests:** `flutter analyze` is clean and 221 tests pass. The new
  `test/declutter_test.dart` checks three things:
  - each shipped backdrop has the source's size, is calmer in the play band
    (lower saturation and lower contrast) and is unchanged at the edges;
  - props are at the edges and the machine is off-centre;
  - the darkening layers didn't get darker.

## Licenses
No new outside assets. The shipped backdrops are made from the game's own
paintings by a script, so their license is unchanged.
