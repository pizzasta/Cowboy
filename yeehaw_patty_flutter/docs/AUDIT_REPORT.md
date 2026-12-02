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

## 8. Retention and progression audit

### How it was measured

The same balance harness now also records gold, burgers and run length per run (`gold`, `burgers` and `seconds` in the JSON). The figures below are medians of 60 runs per profile on the starter gun.

| Profile | Run length | Burgers | Greasy Gold | Wave reached |
|---|---|---|---|---|
| Beginner | 1.8 min | 48 | 123 | 4 |
| Average | 3.2 min | 83 | 312 | 6 |
| Skilled | 6.9 min | 210 | 1,011 | 11 |

### By time played (average player)

| When | What the player gets | Verdict |
|---|---|---|
| **First 30 s** | One rotten salad, spotlit, on Wave 2. Shooting it is the first death line. | Good. The rule is learned in one beat, without text. |
| **First 5 min** | Run 1 ends at about Wave 6 with 312 gold. The Ketchup Cannon (50) is already affordable. | Good, but nothing on the receipt said what to aim for. **Fixed:** a NEXT line. |
| **First hour** | The whole weapon shop (630 gold) is bought by about run 3 (beginners by about run 5). Sepia Sheriff and Wanted Outlaw (Waves 5 and 7), Ranch Hand (100 burgers), Fry Cook and Shift Lead ranks. | **Problem:** after the shop, gold has nothing to buy (see below). |
| **5 hours** | Assistant Manager (about 40 min), Corporate Liability (about 1.6 h), Ketchup Apron (500 burgers), the endings and Night Shift (skilled), Handbook discoveries, rare encounters, daily challenges. | The ranks existed but were invisible: they never announced themselves. **Fixed.** |
| **10+ hours** | Legendary Outlaw (10,000 burgers, about 6.5 h), Night Shift depth, the high score for each modifier combination, the remaining Handbook entries and secret endings. | Fine for a score-chasing arcade game. |

### Findings

1. **Gold stops meaning anything after about 15 minutes.**
   - Weapons are the only thing gold buys. Yet gold is the reward attached to almost everything: the daily challenge (50–200), Supersize (3×), Night Shift (2×), shift modifiers (up to 5×), the Golden Bun, jackpots, petty crits, 99¢ Specials and Alvie's tip jar.
   - Once the shop is empty, all of those rewards become numbers that go nowhere.
   - This is the largest retention problem, and it is **not changed here**. `test/weapon_balance_test.dart` pins the prices on purpose, and fixing it means re-pricing or adding a sink. Both are design decisions. See the options below.
2. **Long-term progress was invisible.** Career ranks span roughly 5 minutes to 6.5 hours of play, but they appeared only on the stats board. **Fixed:**
   - The receipt now ends with one NEXT line: the closest unfinished goal, with an exact count, e.g. "SHIFT LEAD IN 212 BURGERS" or "WAVE 7 UNLOCKS WANTED OUTLAW". An affordable weapon always comes first.
   - A promotion during a run is announced as "PROMOTED: SHIFT LEAD".
3. **A daily challenge contradicted the HUD.** The Combo Meal said "10-shot streak (HIGH NOON)", but High Noon now triggers at 8. **Fixed:** the text no longer names High Noon.
4. **Checked, no change needed:**
   - The tutorial and first shift (tuned last pass).
   - Difficulty (§7).
   - Outfits: ten, all earned by play, with clear requirements in the shop.
   - Badges and hats: tied to funny actions, with no grind.
   - Rare encounters: one at a time, gated out of the first shift.
   - Night Shift: unlocked by the ending, 2× gold, tightening each wave.
   - The Employee Handbook: hidden until relevant.
   - No timers, streak penalties, energy, loss aversion, ads or purchases were found or added. Daily challenges simply expire, with no streak to lose.

### Options for the gold problem (your call)

- **A. Re-price the shop.** For example 100 / 600 / 1,500. With the measured income, average players would finish the shop around run 7 (about 25 minutes) and beginners around run 18, so each weapon becomes a real goal. Owned weapons stay owned. This means updating the pinned price test.
- **B. Leave prices, and quiet the gold.** Once every weapon is owned, show gold as part of the score rather than as a currency.
- **C. Add a sink.** Not recommended now, because it is a new feature. Any sink should be cosmetic and deterministic (never a random prize for gold).

### Follow-up: is each weapon worth unlocking?

Measured with the balance bot: 80 runs per weapon per profile, after the weapon-advantage commits.

| Weapon (price) | Beginner: mean wave | Average: mean wave | Average: reached Wave 7+ |
|---|---|---|---|
| Rusty Six-Shooter (free) | 4.36 | 6.30 | 30 / 80 |
| Ketchup Cannon (50) | 4.35 | 6.61 | 45 / 80 |
| Mustard Repeater (180) | 4.34 | 6.25 | 29 / 80 |
| Golden Spatula (400) | 4.44 | 6.31 | 37 / 80 |

**Findings:**
- Each weapon's advantage is real, but it only matters in specific moments:
  - **Burger aim forgiveness:** +4, +6 or +10 px.
  - **Ketchup Cannon:** double boss damage.
  - **Golden Spatula:** never clogs.
- The averages overlap within one standard deviation.
- The Ketchup Cannon's double boss damage shows the clearest gain for average players.
- **The bot cannot measure aim forgiveness.** Its misses land 40–90 px away, so it never benefits from a 4–10 px margin. Human near-misses cluster much closer, so real players will feel it more than this table shows.

**The problem:** the player could see none of these advantages. A forgiven shot looked like any other hit, and double boss damage was silent. Weapons felt like reskins.

**Changed (feedback only; no stats or prices touched):**
- A burger hit that lands only because of the weapon's extra margin shows **CLOSE ENOUGH** in the weapon's colour. It is shown at most once every 1.5 s, so it never spams.
- The receipt adds one line, e.g. **THE GOLDEN SPATULA SAVED 6 SHOTS**.
- Ketchup Cannon boss hits show **x2**.
- **Tests:**
  - Paid forgiveness lands and is counted.
  - A dead-centre hit is not counted.
  - The free gun misses at the same distance.
