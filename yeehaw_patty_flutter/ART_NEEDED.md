# Art still needed

Everything below already works in the game today. Where art is missing, the game draws a stand-in in code. Drop a PNG with the **exact filename** into `assets/images/` and it replaces the stand-in automatically, with no code changes.

**All sprites:**
- transparent PNG;
- no text labels, no background, no drop-shadow box;
- facing the camera unless noted;
- the painted cartoon style of the existing art (`burger_taunt.png`, `sidekick_alvie.png`).

## 1. Gameplay art

**Done (installed):**
- Golden Spatula;
- the ice cream machine, UNPLUG switch and thrown ice cream (retired from play; kept for the `machine` QA scene);
- ranch on the lens and the drive-thru speaker;
- the Ketchup Shaker and Cat Petter badges.

**Still needed:** `thrown_bolt.png`, a loose bolt the machine spits out (128 × 128). A small gray stand-in is drawn until then.

Small effects (the code-drawn versions are fine; art is a bonus):

| File | What it is | Size |
|---|---|---|
| `fx_foil.png` | A crumpled shard of foil (Double Bacon foil rip) | 64 × 64 |
| `fx_twig.png` | A single tumbleweed twig (tumbleweeds shatter into these) | 64 × 64 |
| `fx_casing.png` | A brass revolver shell casing | 48 × 48 |

## 2. Scenery and encounters (installed)

All installed and switched on:

| File | Used for |
|---|---|
| `bg_gas_station.jpg` | Waves 4–6 backdrop (road and horizon measured from the art) |
| `bg_county_fair.jpg` | Waves 7–9 backdrop |
| `prop_vehicle.png` | Abandoned truck: 3 hits, cracked windows, smoke, metal debris |
| `prop_sign.png` | Roadside sign: 1 hit, topples, wood splinters; a paper notice shows a random message ("NO REFUNDS", "GAS 99¢", "COUNTY FAIR"…) |
| `prop_booth.png` | Ticket booth: 2 hits, glass and wood, sometimes a coupon, receipt or small reward |
| `prop_barrel.png`, `prop_barrel_burst.png` | Ketchup barrel: 2 hits, explodes and splats nearby burgers. The intact barrel was built from your burst art, with a painted lid. |
| `prop_cactus.png` | Cactus: takes damage, green fragments |
| `encounter_ufo.png` | UFO abduction (the beam is drawn in code, so the saucer art is used alone) |
| `encounter_vending.png` | Broken vending machine |

**Optional upgrade:** a clean, intact `prop_barrel.png` drawn by an artist (300 × 390) would look better than the built one.

## 3. Optional: outfits

**Done:** Lettuce Traitor, Accounting Accomplice, Golden Hour Duster. Full-body art works fine: it's cropped to the waist-up game framing, and both poses are scaled to match.

Each outfit currently tints Patty. For real clothes, supply both poses at the same size and pose as `patty_idle.png` / `patty_shoot.png` (538 × 653):

| Outfit | Files |
|---|---|
| Ranch Hand | `patty_idle_ranch.png`, `patty_shoot_ranch.png` |
| Sepia Sheriff | `patty_idle_sepiaSheriff.png`, `patty_shoot_sepiaSheriff.png` |
| Wanted Outlaw | `patty_idle_outlaw.png`, `patty_shoot_outlaw.png` |
| Night Shift Deputy | `patty_idle_night.png`, `patty_shoot_night.png` |
| Ketchup-Stained Apron | `patty_idle_ketchupApron.png`, `patty_shoot_ketchupApron.png` |
| Corporate Cowgirl | `patty_idle_manager.png`, `patty_shoot_manager.png` |

## 4. Animation frames and layers

The game animates everything it can without distorting your art:
- **Patty:** breathing, held weight shifts, recoil, pose blending and a falling topple.
- **Alvie:** breathing, cat-like attention, and reactions to events.
- **Linda:** eased walking and stopping, plus a head turn.
- **The burgers:** gaits, landing compression and hit springs.
- **The world:** debris weight, sauce, wind and shadows.

What it can't fake is a body part moving on its own: eyelids, legs, a tail, hair. Those need the files below.

**Rules for every file:**
- Transparent PNG.
- Exactly the same canvas size as the base sprite.
- Feet, or the bottom contact point, on the same pixel row.
- The character in the same position, so frames line up when swapped.
- Layers are drawn on that same full canvas, with everything except the piece left transparent.

### A. Drop in and they work (already wired)

| File | Size (px) | What it is |
|---|---|---|
| `patty_idle_blink.png` | 538 × 653 | `patty_idle.png` with eyes closed; nothing else changes |
| `sidekick_alvie_blink.png` | 438 × 534 | `sidekick_alvie.png` with eyes closed |
| `encounter_linda_blink.png` | 322 × 520 | `encounter_linda.png` with eyes closed |
| `encounter_linda_walk_1.png` | 322 × 520 | Walk 1: right foreleg and left hind leg forward |
| `encounter_linda_walk_2.png` | 322 × 520 | Walk 2: passing pose, legs under the body |
| `encounter_linda_walk_3.png` | 322 × 520 | Walk 3: left foreleg and right hind leg forward |
| `encounter_linda_walk_4.png` | 322 × 520 | Walk 4: passing pose; head and tail slightly swung |
| `encounter_linda_graze.png` | 322 × 520 | Standing, head lowered to the grass (shown while she chews; same feet position as `encounter_linda.png`) |

Blinks play every 2.5–6 seconds, with an occasional double blink. Linda's walk frames advance with the distance she covers, so her legs never skate.

### B. Need about an hour of code each once the art exists

| What it unlocks | Files | Size (px) |
|---|---|---|
| Patty's hair, bandana and coat moving on their own | `patty_idle_body.png` (Patty without them), `patty_hair.png`, `patty_bandana.png`, `patty_coat_tail.png` | 538 × 653 each |
| Patty's expressions (streaks, near-death, the boss) | `patty_face_grin.png`, `patty_face_squint.png`, `patty_face_shock.png` (face area only) | 538 × 653 each |
| Alvie's ears, tail and eyes | `sidekick_alvie_body.png` (no ears, tail or pupils), `alvie_ear_left.png`, `alvie_ear_right.png`, `alvie_tail.png`, `alvie_pupil.png` | 438 × 534 each (the pupil can be 64 × 64) |
| Alvie's real cat poses | `sidekick_alvie_stretch.png`, `sidekick_alvie_sleep.png`, `sidekick_alvie_startled.png` | 438 × 534 each |
| Linda's head turn, tail and jaw | `encounter_linda_look.png` (head turned to camera), `linda_tail.png`, `linda_jaw.png` | 322 × 520 each |
| The pony's tail and blink | `mount_pony_tail.png`, `mount_pony_blink.png` | 613 × 575 each |
| The customer's stride | `boss_angry_customer_walk_1.png`, `boss_angry_customer_walk_2.png` | 603 × 691 each |
| A drawn wilt for a shot salad | `hazard_soggy_salad_wilted.png` | 691 × 460 |
| Toppings flying apart on impact | `burger_classic_bun_top.png`, `_patty.png`, `_cheese.png`, `_lettuce.png`, `_bun_bottom.png` | 474 × 420 each |
| Foil fluttering, then tearing in stages | `burger_foil_flap_1.png`, `burger_foil_flap_2.png`, `burger_foil_tear_1.png` … `_3.png` | 337 × 258 each |
| An expressive pickle taunt | `burger_taunt_1.png` … `burger_taunt_3.png` (tongue in, halfway, all the way out) | 342 × 246 each |
| Parallax depth | For each backdrop: `_sky.png`, `_far.png`, `_mid.png`, `_road.png` (e.g. `bg_desert_sunset_sky.png`) | 1039 × 2258 each |

## Done

Everything else is installed: Patty, Alvie, the pony, all burgers (including taunt, foil and slider states), bosses, hazards, splats, weapons (except the spatula), the endings' three illustrations, badges (except the two above), hats, the app icon, the feature graphic and the store screenshots.

## Audio

Every sound effect and all music are done, including the new metal hit, wood break, tractor beam, vending rattle and spark sounds (original, generated by `tool/audio/generate_audio.py`). Still needed: the voice-line recordings listed in `docs/VOICE_RECORDING.md` (four core lines plus four optional ones). The game runs without them.
