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
- the ice cream machine, UNPLUG switch and thrown ice cream;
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

## 4. Animation frames and layers (optional, but they unlock real movement)

The game already animates everything it can without distorting your art:
- breathing, recoil, pose blending and contact shadows;
- each burger's gait, plus hit springs;
- Linda's eased walk, Alvie's reactions;
- the UFO's banking and the vending machine's rocking;
- debris weight and wind.

What it **can't** do convincingly is move part of a character, such as eyelids, legs, a tail or hair. Those need the extra art below. Each file switches on automatically when it's in `assets/images/`.

**Wired up already:** drop the file in and it works. Draw each frame at the same size, framing and feet position as the base sprite, so frames line up exactly.

| File | What it is | Matches |
|---|---|---|
| `patty_idle_blink.png` | Patty's idle pose with her eyes closed (nothing else changed) | `patty_idle.png` (538 × 653) |
| `sidekick_alvie_blink.png` | Alvie with his eyes closed | `sidekick_alvie.png` |
| `encounter_linda_blink.png` | Linda with her eyes closed | `encounter_linda.png` |
| `encounter_linda_walk_1.png` … `_4.png` | A 4-frame walk cycle: (1) right fore and left hind legs forward, (2) passing, (3) left fore and right hind legs forward, (4) passing. Head bob and tail swing included. | `encounter_linda.png` |

The walk frames are timed by the distance Linda walks, so her legs never skate. They're used while she walks; blinks are used when she stands still.

**Needs a little code once the art exists** (each is about an hour of work):

| What | Files | Why |
|---|---|---|
| Patty's hair, bandana and coat moving on their own | Patty without them (`patty_idle_body.png`), plus each piece as its own layer at the same canvas size (`patty_hair.png`, `patty_bandana.png`, `patty_coat_tail.png`) | Each piece swings on a spring from its pivot (neck, shoulders, waist) |
| Patty's facial expressions | `patty_face_grin.png`, `patty_face_squint.png`, `patty_face_shock.png`: just the face area, same canvas | Swapped on events: streaks, near-death, the boss |
| Alvie's ears, tail and eyes | Alvie without ears, tail or pupils, plus `alvie_ear_left.png`, `alvie_ear_right.png`, `alvie_tail.png`, `alvie_pupil.png` | Ear twitches, tail flicks, eyes following the action |
| Alvie's poses | `sidekick_alvie_stretch.png`, `sidekick_alvie_sleep.png`, `sidekick_alvie_startled.png` | Real poses instead of scaling the sitting one |
| Linda's head turn, ears, tail and jaw | `encounter_linda_look.png` (head turned to camera), plus `linda_tail.png` and `linda_jaw.png` layers | A true head turn, tail swish, chewing |
| Burger toppings that move separately | Per burger: `burger_classic_bun_top.png`, `_patty.png`, `_cheese.png`, `_lettuce.png`, `_bun_bottom.png` | Toppings wobble and fly apart on impact |
| Foil that moves and tears | `burger_foil_flap_1.png`, `_2.png` (a loose corner), plus a 3-frame tear: `burger_foil_tear_1.png` … `_3.png` | The foil flutters, then rips in stages |
| Pickle tongue | `burger_taunt_1.png` … `_3.png` (tongue in, halfway, all the way out) | An expressive taunt instead of a pop |
| Parallax | Separate sky, far mesas, mid ground and road layers for each backdrop | Depth when the camera moves |
| The pony breathing and swishing | `mount_pony_tail.png` (tail as its own layer, same canvas) and `mount_pony_blink.png` | A tail swish and blinks. Today it only breathes and shifts its weight. |
| The customer walking | `boss_angry_customer_walk_1.png`, `_2.png` (alternate steps, same canvas and feet line) | A real stride instead of a hop and lean |
| A wilted salad | `hazard_soggy_salad_wilted.png` (the same salad, collapsed) | Its shot-down moment as drawn art; today it sags at most 12% in code |

## Done

Everything else is installed: Patty, Alvie, the pony, all burgers (including taunt, foil and slider states), bosses, hazards, splats, weapons (except the spatula), the endings' three illustrations, badges (except the two above), hats, the app icon, the feature graphic and the store screenshots.

## Audio

Every sound effect and all music are done, including the new metal hit, wood break, tractor beam, vending rattle and spark sounds (original, generated by `tool/audio/generate_audio.py`). Still needed: the voice-line recordings listed in `docs/VOICE_RECORDING.md` (four core lines plus four optional ones). The game runs without them.
