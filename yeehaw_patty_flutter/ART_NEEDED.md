# Art still needed

Everything below already works in the game today. Where art is missing, the game draws a stand-in in code. Drop a PNG with the **exact filename** into `assets/images/` and it replaces the stand-in automatically, with no code changes.

**All sprites:**
- transparent PNG;
- no text labels, no background, no drop-shadow box;
- facing the camera unless noted;
- the painted cartoon style of the existing art (`burger_taunt.png`, `sidekick_alvie.png`).

## 1. Needed: shown in the game today as code-drawn stand-ins

| File | What it is | Suggested size |
|---|---|---|
| `weapon_golden_spatula.png` | The Golden Spatula weapon (shop icon). Gold, gleaming, a bit ridiculous. | 512 × 512 |
| `event_ice_cream_machine.png` | Broken soft-serve machine that drops in mid-wave. Sparking, leaking, angry. | 600 × 800 |
| `unplug_switch.png` | Big red UNPLUG wall switch / plug you tap 5 times. | 256 × 256 |
| `thrown_ice_cream.png` | A soft-serve glob the machine hurls at you. | 256 × 256 |
| `thrown_bolt.png` | A loose bolt/nut the machine spits out. | 128 × 128 |
| `splat_ranch_lens.png` | Ranch dressing splattered on the camera lens: white, drippy, semi-transparent edges. | 512 × 512 |
| `drive_thru_speaker.png` | The crackly drive-thru speaker post (Supersize gamble screen). | 512 × 768 |
| `badge_ketchup_shaker.png` | Badge: Certified Ketchup Shaker. Round medal like the other badges. | 360 × 360 |
| `badge_cat_petter.png` | Secret badge: Certified Cat Petter (Alvie in sunglasses). Round medal. | 360 × 360 |

Small effects (the code-drawn versions are fine; art is a bonus):

| File | What it is | Size |
|---|---|---|
| `fx_foil.png` | A crumpled shard of foil (Double Bacon foil rip) | 64 × 64 |
| `fx_twig.png` | A single tumbleweed twig (tumbleweeds shatter into these) | 64 × 64 |
| `fx_casing.png` | A brass revolver shell casing | 48 × 48 |

## 2. Hidden until you add them: scenery and encounters

These used to be drawn in code. Now they **don't appear at all** until their image is in `assets/images/`; each one switches on by itself when you add the file.
- **Linda the cow:** needs `encounter_linda.png`.
- **UFO event:** needs `encounter_ufo.png`.
- **Vending machine:** needs `encounter_vending.png`. Tokens only drop once the machine exists.
- **Roadside props:** the pickup, signs, booth and barrels each need their own file.
- **Location banner:** "THE GAS STATION" / "THE COUNTY FAIR" only shows once that location has its backdrop.


| File | What it is | Suggested size |
|---|---|---|
| `prop_vehicle.png` | Abandoned, sun-bleached pickup truck, side view (Gas Station). | 800 × 450 |
| `prop_sign.png` | Weathered wooden sign on a post, **blank board**: the game writes "GAS 99¢" / "COUNTY FAIR" on it. | 600 × 570 |
| `prop_booth.png` | Small kiosk / ticket booth with a service window; **leave the lower front blank** for "PAY HERE" / "TICKETS". | 400 × 460 |
| `prop_barrel.png` | Wooden condiment barrel (ketchup label). It explodes. | 300 × 390 |
| `encounter_linda.png` | Linda from Accounting: a cow in a tiny cowboy hat, side view, walking right. | 400 × 300 |
| `encounter_ufo.png` | Flying saucer with a green tractor beam, abducting a burger. | 500 × 400 |
| `encounter_vending.png` | Broken, dented drive-thru vending machine. | 300 × 460 |
| `bg_gas_station.jpg` | Full backdrop for Waves 4–6. Same framing as `bg_desert_sunset.jpg`: portrait, road vanishing point and horizon in the same place. | 1039 × 2258 |
| `bg_county_fair.jpg` | Full backdrop for Waves 7–9, same framing. | 1039 × 2258 |

Already have art: cactus (`prop_cactus.png`, from your landscape) and resting tumbleweeds (`hazard_tumbleweed.png`).

## 3. Optional: outfits

Each outfit currently tints Patty. For real clothes, supply both poses at the same size and pose as `patty_idle.png` / `patty_shoot.png` (538 × 653):

| Outfit | Files |
|---|---|
| Ranch Hand | `patty_idle_ranch.png`, `patty_shoot_ranch.png` |
| Sepia Sheriff | `patty_idle_sepiaSheriff.png`, `patty_shoot_sepiaSheriff.png` |
| Wanted Outlaw | `patty_idle_outlaw.png`, `patty_shoot_outlaw.png` |
| Night Shift Deputy | `patty_idle_night.png`, `patty_shoot_night.png` |
| Ketchup-Stained Apron | `patty_idle_ketchupApron.png`, `patty_shoot_ketchupApron.png` |
| Corporate Cowgirl | `patty_idle_manager.png`, `patty_shoot_manager.png` |
| Lettuce Traitor | `patty_idle_salad.png`, `patty_shoot_salad.png` |
| Accounting Accomplice | `patty_idle_accounting.png`, `patty_shoot_accounting.png` |
| Golden Hour Duster | `patty_idle_goldenHour.png`, `patty_shoot_goldenHour.png` |

## 4. Only if you want these effects later

These need art split into layers, so they aren't built yet:
- **Parallax:** separate sky / far mesas / mid ground / road layers.
- **Hat and bandana flutter:** Patty's hat and bandana as their own pieces.
- **Alvie's eyes following targets:** Alvie without pupils, plus a separate pupil.

## Done

Everything else is installed: Patty, Alvie, the pony, all burgers (including taunt, foil and slider states), bosses, hazards, splats, weapons (except the spatula), the endings' three illustrations, badges (except the two above), hats, the app icon, the feature graphic and the store screenshots.
