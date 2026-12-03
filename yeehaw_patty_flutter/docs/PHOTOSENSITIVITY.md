# Photosensitivity audit

This audit checks whether anything in Yeehaw Patty flashes often enough, or over a large enough area, to put players with photosensitive epilepsy at risk. It found three scenes over the limit. All three now pass, along with every other scene tested.

This is a self-check against the published thresholds, using our own tools. It is **not** a certified test. For a store or ratings body that asks for one, a Harding test (FPA or Harding Test) on a capture from a real device is still the standard.

## The rule

This follows WCAG 2.2 §2.3.1 *Three Flashes or Below Threshold*, which uses the same numbers as Ofcom and ITU-R BT.1702.

**Nothing may flash more than 3 times in any one second over a significant area.**

- **General flash.** A pair of opposing changes in relative luminance of at least 0.1, where the darker state is below 0.8.
- **Red flash.** A pair of opposing transitions to or from saturated red, with R / (R+G+B) ≥ 0.8. The size of a change is measured in red quantity, (R − G − B) × 320, and must be at least 20.
- **Significant area.** A combined 25% of a 10° visual field. On a phone held at about 30 cm, that is roughly **6% of the screen**, and that is the limit used here.

## How it was measured

1. **Record.** `node tool/qa/record_scene.js <url> <dir> [seconds] [skip]` records a scene of the web build at 360×640. It uses Chrome's screencast, so it captures every painted frame with its timestamp.
2. **Analyze.** `python3 tool/qa/flash_check.py <dir> [--area 0.06] [--map out.png]` checks the recording.
   - The screen is split into a grid of blocks, about 1.8% of the screen each.
   - Each block is averaged in linear light, so a sprite sliding by a few pixels, or a screen shake, is not counted as a flash.
   - For every block it counts general and red flash transitions, then finds the worst one-second window.
   - A scene fails when the blocks flashing more than 3 times in the same second cover more than the area limit. The exit code is 1 on failure.
   - `--map` draws the failing blocks over a frame: yellow for general flashes, magenta for red.
3. **Check the analyzer itself** on synthetic clips:

| Clip | Expected | Got |
|---|---|---|
| Full-screen 5 Hz white strobe | fail | FAIL |
| Full-screen 2 Hz blink | pass | PASS |
| Small spot (under 6%) strobing at 5 Hz | pass | PASS |
| Full-screen 5 Hz red strobe | fail | FAIL |

**Limits of the method:**
- The game runs at 28–45 fps in this container, which uses software rendering, so a strobe faster than about 15 Hz could alias. Every flicker in the code was therefore also checked by reading its formula. Those formulas are the inventory below.
- The settings used here are the defaults, with Reduced Flashing **off**. That is the worst case.

## Sources in the code

| Source | Before | After | Area |
|---|---|---|---|
| **Fever Dream border** | flickered at 4.8 Hz (`sin(t·30)`) | breathes at 0.6 Hz (`sin(t·4)`), smaller swing | ~30% of the screen: **was the main failure** |
| **Gunfire light** (muzzle and impact pools) | a new flash on every shot, up to 8 a second with the repeater | light from the same source returning within ⅓ s holds steady at the level it had reached, then fades once. Rapid fire is one glow, and a single shot still flashes | small per pool, but it failed on the dark After Hours scene |
| Red "hurt" vignette | rose again on every hit | rises at most once per 0.34 s; while hits keep coming it holds instead of pulsing | screen edges |
| White boss-kill flash | one-off | at most once per 0.34 s | full screen, once |
| Drive-thru neon stutter | ~3.7 a second | under 1.5 a second | small |
| Vending cabinet bulb | up to ~2.7 + 0.8 a second | under 1.5 a second | small |
| UFO beam shimmer | 4.8 Hz, ±15% | 1.3 Hz, ±12% | beam column |
| Title-screen neon buttons | ~1.1 a second | about 0.5 a second | small |
| UFO rim lights, Supersized red edge, Ferris-wheel bulbs | already ≤ 1.3 Hz | unchanged | |
| Intro white strobe | a single 90 ms flash | unchanged (one flash) | full screen |

The rules are enforced in code:
- `LightPool.minFlashGap` in `lib/game/lighting.dart`;
- `Tuning.minScreenFlashGap` with `_redFlash` / `_whiteFlash` in `yeehaw_game.dart`.

New tests in `test/lighting_test.dart` check that:
- 8 shots a second give no repeated flashing;
- 1 shot a second still flashes each time;
- no fire rate produces more than 3 flashes a second.

**Reduced Flashing** (in Settings) still does everything it did before: dimmer light that fades in, no neon stutter, a steady fever border, and a 0.25 boss flash. With it off, the game now stays under the limit anyway.

## Results

These are the worst one-second window for each scene, recorded for 8 seconds after a 3-second settle, using the `?demo=` scenes of a `YP_DEMO=url` web build.

| Scene | General, before | General, after | Red, after | Result |
|---|---|---|---|---|
| `title` | 0% | 0% | 0% | PASS |
| `wave8` | 0% | 0% | 0.2% | PASS |
| `customer` | 0% | 0% | 0% | PASS |
| `victory` | 0% (red 2.4%) | 0% | 0.2% | PASS |
| `ufo` | 0.5% | 0% | 0% | PASS |
| `night` | 0% | 0% | 0.2% | PASS |
| `play9` (a busy wave played by the bot) | 0% | 0.2% | 0.3% | PASS |
| `fever` | **14.1%** | 0% | 0% | PASS |
| `after_hours` | **6.2%** | 0.7% | 0% | PASS |
| `machine` (ice cream machine) | **7.5%** | 3.0% | 1.4% | PASS |

The ice cream machine's remaining 3% is its white spray of particles moving across the screen. That is motion, not a strobe, and it stays under the limit.

## Overlapping effects (second pass)

The first pass recorded each scene on its own. This pass records the worst overlaps a player can reach:
- each weapon fired as fast as it allows into a crowd of Double Bacons, which explode;
- the Fever Dream (the pink mode) on top;
- the Angry Customer boss on top.

The scene is `?demo=fx&weapon=<id>[&fever=1][&boss=1]`, and it exists only in `YP_DEMO` builds.

**It found one failure.** Golden Spatula + Fever Dream + boss flashed **8.9%** of the screen more than 3 times a second.

- **Cause:** every hit restarted the target's white hit-flash. A fast weapon gave about 15 flashes a second over a sprite 40% of the screen wide. On top of that, each Spatula hit stacked a large pale "CLANG!".
- **Fix:** a target's hit-flash, and the big CLANG!, now start at most once per `Tuning.minScreenFlashGap` (⅓ s). This is the same rule as the lights. Hits in between still count.
- **Test:** a test in `test/wave2_fairness_test.dart` fires the Mustard Repeater at a boss. It counts 30 flash starts in 2 s without the fix, and the test requires 7 or fewer.

| Scene | Before the fix | After, general | After, red | Result |
|---|---|---|---|---|
| Rusty Six-Shooter, rapid fire, explosions | 1.0% | 1.9% | 0.7% | PASS |
| Ketchup Cannon, the same | 1.7% / red 4.7% | 1.4% | 4.3% | PASS |
| Mustard Repeater, the same | 0.9% | 1.9% | 0.5% | PASS |
| Golden Spatula, the same | 2.1% | 5.0% | 1.7% | PASS, but the closest to the limit |
| Mustard Repeater + Fever Dream | 4.5% | 4.3% | 0% | PASS |
| **Golden Spatula + Fever Dream + boss** | **8.9% FAIL** | 4.5% | 0.2% | PASS |
| Ketchup Cannon + boss | n/a | 1.2% | 3.0% | PASS |
| Fever Dream alone | 0% | 0% | 0% | PASS |
| UFO | 0% | 0.2% | 0% | PASS |

The numbers move by a point or two between runs, because the game is random. The Spatula scenes sit at 4.5–5%, and the remaining area there is mostly topping bursts and flung burgers in motion.

These recordings ran at only **16–25 fps**, because the container renders in software. Something strobing faster than about 8–12 Hz could alias, so the per-target and popup limits were also checked in code and by the test. They are not claimed from the recordings alone.

**Settings that remain:**
- Reduced Flashing: dimmer hit-flash (0.3), steady borders, no neon stutter.
- Reduced Motion: less shake and wobble.
- No-Shake Mode: tap to unclog instead of shaking the phone.
- High Visibility.
- Captions for every voice line. Muted play still needs a person to check it (`REGRESSION_CHECKLIST.md` §5).

None of this is a certification. See "Still to do on a device".

## Re-running

```bash
flutter build web --release --no-web-resources-cdn --dart-define=YP_DEMO=url -o /tmp/yp_demo
(cd /tmp/yp_demo && python3 -m http.server 8846 &)
for sc in title wave8 customer victory ufo night play9 fever after_hours machine \
          'fx&weapon=goldenSpatula&fever=1&boss=1' 'fx&weapon=mustardRepeater'; do
  node tool/qa/record_scene.js "http://localhost:8846/?demo=$sc" "/tmp/yp_flash/$sc" 8 3
  python3 tool/qa/flash_check.py "/tmp/yp_flash/$sc"
done
```

`flash_check.py` needs Pillow and NumPy. `record_scene.js` needs Playwright and Chromium.

Run it again after any change to effects, lighting or full-screen color. When adding something that blinks, keep it to 3 times a second or fewer: in practice, `sin(t · k)` with k ≤ 18, and preferably much slower.

## Still to do on a device

- The game's random events (a boss fight with heavy fire, the UFO plus gunfire) were sampled, not exhausted. A ten-minute screen recording on a phone, run through `flash_check.py`, would cover more of them. Use `ffmpeg -i rec.mp4 -vf fps=60 %d.jpg`, then rename the frames to milliseconds.
- A store-grade certificate would need a Harding test.
- An in-game photosensitivity notice at first launch is common practice. The game does not have one; that is a product decision.
