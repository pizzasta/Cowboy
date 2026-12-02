# Final audit report

Final pass after the environment, artwork and rare-encounter integration. Each section covers what was checked, what was found and what changed.

## 1. Performance

**Checked:**
- the soak demo (`YP_DEMO=soak`, invincible, every wave back to back);
- the human-like bot runs;
- the `YP_PERF=true` overlay (FPS and worst frame time).

**Findings:**
- Particle and stain lists are capped (debris 200, ketchup stains 30), so heavy chaos can't grow memory or draw cost without limit.
- Props, the UFO and the vending machine are each one sprite plus a few primitives. The UFO beam is a single gradient.
- The kill-cam snapshot is captured once per boss kill, off the hot path (380 ms after the kill). It is cleared at the start of each run.
- Only one rare event is active at a time, so their costs never stack.

**Limit:** the browser runs here use software rendering (SwiftShader), so their frame times don't reflect a phone. A real-device pass is in `docs/DEVICE_TEST_CHECKLIST.md`, with the `YP_PERF` overlay.

## 2. Code health

- `flutter analyze`: no issues.
- `flutter test`: 52 tests pass, and were stable across repeated runs.
- **Removed:**
  - leftovers from the merge: `Tuning.horizonFromTop` and `Tuning.roadVanishX` (each location now has its own horizon);
  - an unused image, `powerup_chili.png`.
- Audio is disabled in tests (`SoundManager.enabled = false`), which removed a flaky plugin error.

## 3. Assets

- **Sizes:** images 22 MB, audio 7.6 MB.
- **Image coverage:** a test checks that every image the code names is registered.
- **Sound coverage:** a test checks that every sound has a real file. Voice lines (`vo_*`) are optional: they stay silent until recorded.
- **Optional art:** the outfit sprites and `thrown_bolt` fall back to tints or code-drawn stand-ins, with no placeholders shipped.
- **Installed this pass:**
  - `bg_gas_station.jpg`, `bg_county_fair.jpg`;
  - `prop_vehicle`, `prop_sign`, `prop_booth`, `prop_barrel` (+ `prop_barrel_burst`);
  - `encounter_ufo`, `encounter_vending`;
  - five new generated sounds (metal hit, wood break, tractor beam, vending rattle, spark).

## 4. Accessibility

- **Reduced Flashing** now also covers:
  - the FEVER-DREAM border flicker;
  - the tutorial text pulse;
  - the vending machine's light flicker;
  - the UFO's blinking lights;
  - prop hit flashes;
  - the kill-cam white flash (softened to a faint fade).
- **Screen Shake** scales the kill-cam zoom as well as the shakes; set to zero, there is no zoom punch.
- **Haptics** respects its setting for prop breaks, barrel blasts and vending taps.
- **Taps that never cost the player:** tapping Linda or the vending machine never fires a shot, never counts as a miss and never breaks a combo. A shot that hits only scenery is not counted as a miss either.
- **Text:** location banners and messages use the existing banner system (high-contrast outline), and they queue rather than overlap.

## 5. Store compliance

- **No real-money mechanics:**
  - vending tokens are earned only (one per 20 burgers);
  - there are no in-app purchases, no ads and nothing paid;
  - the "random prize" uses earned tokens only, so it isn't a loot box under App Store or Google Play rules.
- **Permissions:** nothing new.
  - The kill-cam share uses the system share sheet (share_plus) with a temporary file, so no photo-library permission is needed.
  - The existing `NSPhotoLibraryAddUsageDescription` stays, for saving the receipt.
  - Android declares no extra permissions.
- **Privacy:** the privacy policy is still accurate. Everything is stored on the device, with no accounts, analytics or network calls.
- **Age rating:** unchanged. The violence is cartoon, against food. The UFO, Alvie and Linda are never hurt.

## 6. Saves

New keys:
- `yp.vendingUses`;
- `yp.fairPropsDestroyed`;
- the `yp.stat.propsDestroyed` stat;
- new Handbook discoveries (`location.*`, award entries) in the existing discoveries list.

All use the `yp.` prefix, so **Reset All Progress** wipes them, and settings are kept. Missing keys read as zero or empty, so older saves load without a migration step.

## 7. Balance audit (headless simulation)

### How it was measured

`test/balance/balance_sim.dart` runs the human-like bot against the real game rules, with real art and real spawns but no rendering. It runs about 50 full games a second. To run it:

```bash
SIM_SKILL=average SIM_RUNS=150 SIM_OUT=/tmp/avg.json flutter test test/balance/balance_sim.dart
```

Options: `SIM_WEAPON`, `SIM_START_WAVE=11` (Night Shift), `SIM_CAP`.

**Profiles:**

| Profile | Reaction | Tap gap | Flat misses | Miss distance | Salads shot on purpose |
|---|---|---|---|---|---|
| Beginner | 0.35–0.6 s | 0.30–0.45 s | 25% | 50–90 px | 10% |
| Average | 0.25–0.45 s | 0.20–0.34 s | 15% | 40–80 px | 4% |
| Skilled | 0.15–0.25 s | 0.14–0.22 s | 6% | 30–60 px | 1% |

The bot uses the starter gun, never buys anything, and takes the speaker gamble 40% of the time.

**The comparison is fair:** "Before" is this same bot on the original tuning (a copy with only the five tuning changes undone). Each version got 690 runs: 150 per profile, 40 per weapon, and 40 per profile starting in Night Shift.

### Changes (each tied to a finding)

| Finding | Change |
|---|---|
| Salads were the top cause of lost hats. A tap that grazed one still counted, because salads kept the burgers' forgiveness margin. | Salads count only on a direct hit (85% of their radius), like the customer. |
| Thrown items left her hand inside her hitbox, so shooting them as they left the hand hit her. 67 of 72 customer hits came from aiming at a thrown item. | The customer counts only on her torso (60% of radius). Her throwing hand is outside it. |
| A Supersized Wave 6 stacked with the scripted ice cream machine. | No ice cream machine during a Supersized wave; it moves to the next wave. |
| Supersizing the finale stacked on the densest wave. | No speaker gamble before Wave 10. |
| Wave 6 was a 1.6× jump in lethality for average players. | Wave 6 spawn gap 0.96 → 1.00 s; Wave 7 0.88 → 0.91 s. |
| Night Shift opened beyond Wave 10's pressure: skilled players survived a median of 2 waves. | Night Shift opens at Wave 8 density and speed, then tightens each wave (floor 0.5 s). |

### Results (before → after, same bot)

| | Before | After |
|---|---|---|
| Beginner: median wave | 4 | 4 |
| Average: median / mean wave | 6 / 5.7 | 6 / 6.2 |
| Average: reached Wave 7+ | 28 / 150 | 60 / 150 |
| Skilled: cleared Wave 10 | 32% | 45% |
| Skilled: mean wave | 9.8 | 10.5 |
| Hats lost to salads (beginner / average / skilled) | 217 / 213 / 160 | 176 / 126 / 101 |
| Accidental Healthy Choices endings (beginner / average / skilled) | 25 / 28 / 13 | 20 / 7 / 3 |
| Night Shift, skilled: waves survived (median / mean / best) | 2 / 2.0 / 6 | 3 / 3.6 / 10 |
| Night Shift, average: waves survived (mean) | 1.1 | 1.2 |

**Lethality** is hats lost per run that reached the wave.

Average:

| Wave | 4 | 5 | 6 | 7 | 8 |
|---|---|---|---|---|---|
| Before | 0.87 | 1.05 | **1.58** | 0.86 | 1.46 |
| After | 0.56 | 0.99 | 1.20 | 1.38 | 1.17 |

Skilled:

| Wave | 5 | 6 | 7 | 8 | 9 | 10 |
|---|---|---|---|---|---|---|
| Before | 0.15 | **0.43** | 0.14 | 0.41 | 0.55 | 1.23 |
| After | 0.10 | 0.17 | 0.17 | 0.49 | 0.52 | 1.09 |

The Wave 6 spikes are gone. Wave 10 stays the hardest wave on purpose.

### Fairness checks

Across about 1,500 lost hats in the "after" runs:
- **No reaction window under 0.8 s:** no burger hit her within 0.8 s of appearing.
- **Gun frozen or clogged:** 0–3% of lost hats.
- **Two or more hazards at once:** at most 1%.
- **7+ burgers on screen:** 1–3%.

No unavoidable deaths were found.

### Weapons

Weapon choice made no measurable difference. Average-skill means ranged from 6.1 to 6.4 with overlapping spread, and no lost hat in any weapon run was caused by a clog. The reason: a human-paced tapper (3–6 taps a second) never reaches any gun's cooldown limit, and every gun does the same damage.

The real differences show only when mashing a boss:

| Weapon | Price | Max taps/s | Heat per shot | Notes |
|---|---|---|---|---|
| Rusty Six-Shooter | free | 11 | 0.03 | |
| Ketchup Cannon | 50 | 6.7 | 0.045 | slower and clogs sooner |
| Mustard Repeater | 180 | 20 | 0.028 | |
| Golden Spatula | 400 | 9 | 0 | never clogs |

The Ketchup Cannon is a mechanical downgrade from the free gun; its value is the mess and feel. This is left as a design decision, not changed here.

### Limits

These are bot results:
- **Real players** read a screen better (they track several targets and anticipate) and worse (fatigue, panic) than the bot.
- **Not in the bot:** upgrades, hats from Alvie, and shift modifiers.
- **The memory test** was a 15-minute browser run with 7 restarts. The JS heap went from about 26 MB to a plateau of about 30–34 MB from minute 7 on, with no runaway growth. Phone memory still needs the device pass.
