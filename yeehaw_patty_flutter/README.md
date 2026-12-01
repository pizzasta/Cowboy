# Yeehaw Patty: Flutter + Flame edition
### Cowgirl vs. Cheeseburger, one codebase for the App Store and Google Play

<p align="center">
  <img src="docs/title.png" width="200" alt="Drive-Thru Menu title screen">
  <img src="docs/fever_dream.png" width="200" alt="FEVER-DREAM mode">
  <img src="docs/receipt.png" width="200" alt="Death Receipt">
</p>

These are real screenshots of this code running, captured from the web build.

- **Flutter 3.50 + Flame 1.38**, in Dart.
- **Packages:** `sensors_plus` for shaking, `shared_preferences` for saves, `audioplayers` for sound, `share_plus` for the Death Receipt share sheet, `battery_plus` for the Low Battery Outlaw buff, and `in_app_review` for the official store review dialog.
- **Fully offline:** no servers, no ads, no tracking.
- **Portrait only**, for one-handed thumb play.

## Run it locally

You need the [Flutter SDK](https://docs.flutter.dev/get-started/install) (3.50 or newer). For iOS you also need a Mac with Xcode 26; for Android, Android Studio.

```bash
cd yeehaw_patty_flutter
flutter pub get
flutter run            # pick an iPhone simulator, Android emulator or a plugged-in phone
flutter test           # 8 tests: save data, the shop, badges, hats, stats, run counting, and booting to the title screen
```

**Tip:** shaking only works on a real phone. Simulators, emulators and the web build automatically fall back to "TAP THE GUN 4 TIMES".

## Export for the stores

### iOS: `.ipa` for the App Store
1. Open `ios/Runner.xcworkspace` in Xcode 26.
2. Go to **Runner ▸ Signing & Capabilities**. Choose your **Team** and change the bundle ID `com.yeehawpatty.game` to your own.
3. Build it:
   ```bash
   flutter build ipa --release
   ```
4. The archive lands in `build/ios/archive/` and the `.ipa` in `build/ios/ipa/`. Upload it with **Xcode ▸ Organizer ▸ Distribute App**, or with the Transporter app.

Already configured for you:
- minimum iOS 15;
- portrait only and full screen;
- `ITSAppUsesNonExemptEncryption = NO`, so there's no encryption question on each upload;
- a Photos usage message, so "Save Image" from the share sheet works.

### Android: `.aab` for Google Play
1. Create an upload key once:
   ```bash
   keytool -genkey -v -keystore ~/yeehaw-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. Create `android/key.properties`. Don't commit this file.
   ```properties
   storePassword=YOUR_STORE_PASSWORD
   keyPassword=YOUR_KEY_PASSWORD
   keyAlias=upload
   storeFile=/Users/you/yeehaw-upload.jks
   ```
3. Change `applicationId` in `android/app/build.gradle.kts` (`com.yeehawpatty.game`) to your own.
4. Build it:
   ```bash
   flutter build appbundle --release
   ```
5. Upload `build/app/outputs/bundle/release/app-release.aab` in the Play Console.

Already configured for you:
- `targetSdk 36` (Android 16) and `minSdk 24`;
- portrait lock;
- the **Back** button opens the Pause menu during play instead of closing the app (`PopScope`).

Without `key.properties`, release builds fall back to debug keys so `flutter run --release` still works, but the Play Console won't accept them.

## Project layout

| Path | What it does |
|---|---|
| `lib/main.dart` | App entry. Portrait lock, Back-button handling, auto-pause when backgrounded, and wiring for every overlay. |
| `lib/game/yeehaw_game.dart` | The game: waves, bosses, tutorial, HIGH NOON, FEVER-DREAM, clogging, ranch, ice cream machine, gamble, Night Shift and the HUD. |
| `lib/game/components/` | Targets, particles, splats, banners, ranch globs, dust and the text renderer. |
| `lib/game/tuning.dart` | **Every gameplay number in one place.** Tweak difficulty here. |
| `lib/game/game_data.dart` | Saved data (high score, Greasy Gold, weapons, badges, settings, flags), the weapon catalog and the badges. |
| `lib/game/sound_manager.dart` | Sound and voice hooks. Missing files fail silently. |
| `lib/game/sprite_loader.dart` | Asset-ready sprite loader. It uses your PNG or JPG if present and draws a labeled Canvas placeholder if not. |
| `lib/ui/intro_overlay.dart` | First-launch lore cards. |
| `lib/ui/title_overlay.dart` | Drive-Thru Menu title screen. |
| `lib/ui/settings_overlay.dart` | Saloon-sign Settings. |
| `lib/ui/drive_thru_gamble_overlay.dart` | The Supersize speaker. |
| `lib/ui/death_receipt_overlay.dart` | The printing receipt, 1-star review and Share. |
| `lib/ui/victory_ending_overlay.dart` | Wave 10 "Justice Was Served" and the Night Shift unlock. |
| `lib/ui/weapon_shop_overlay.dart`, `badges_overlay.dart`, `pause_overlay.dart` | Shop, badges and pause. |

## What's in the game

**The story so far**
- **First-launch intro:** "She asked for NO pickles." → "They gave her extra." → "Now the Drive-Thru pays." → white flash and gunshot. Tap to skip. You can replay it from Settings.
- **Drive-Thru Menu title screen:**
  - a flickering neon **PULL UP TO THE WINDOW** button, plus WEAPON SHOP, BADGES and SETTINGS planks;
  - your stats listed like menu items;
  - a random deadpan tip;
  - Alvie rocking and tumbleweeds rolling by.
- **First-run tutorial:**
  1. *"Tap the burger. Do not hesitate."* A slow-motion burger comes at you.
  2. *"Do NOT shoot the salad."* Leave it alone for 2.5 seconds and you get "Good."
  3. *"Shake your phone like a stubborn Heinz bottle."* A forced clog.

  Burgers that reach you during the tutorial don't cost a hat.

**Core loop**
- **Targets:** tap to quick-draw. Classic burgers (+10), Double Bacon Melts (2 taps, +25) and Golden Curly Fries (+50).
- **The Soggy Side Salad:** don't shoot it. It shows "REALLY? A SALAD?" and costs a hat.
- **HIGH NOON:** a 10-hit streak gives 5 seconds of slow-mo, letterbox bars, sepia and 2× points.
- **FEVER-DREAM:** the rare Ghost Pepper gives 7 seconds of a neon space-desert, a fiery border, googly-eyed swirling burgers, rainbow splats, banjo music and **×5**.
- **Waves:** each wave is 24 seconds of regular play, then a boss. Bosses alternate:
  - **The Manager's Special:** 15 taps on the Triple-Decker.
  - **The Angry Customer:** shoot what she throws, never her. It fills the **CALMED DOWN** meter, and four hits on Patty fill the **COMPLAINT METER** and cost a hat.

**The 5 tactile chaos features**
1. **Shake to unclog:** sustained fire builds a **SAUCE PRESSURE** heat meter, which jams even the six-shooter. Then "CLOGGED! SHAKE THE BOTTLE!" appears: give the phone 5 firm shakes, with wet haptic thuds, sputtering drops and a "SPLAT-RELOAD!" burst. **No-Shake Mode** in Settings makes it 4 taps instead.
2. **Ranch on the lens:** ranch packets fly at the camera. Pop one far away and it's harmless. Close up, 2–3 globs splat on the lens; scrub them with your thumb and they leave smudged streaks.
3. **Ice cream machine broken:** a 15% chance per wave from Wave 3. A siren sounds, the machine drops in and starts spraying. Tap the red **UNPLUG!** switch 5 times. Hitting the ice cream instead freezes your weapon for 1.5 seconds.
4. **Drive-thru speaker gamble:** shown after every boss.
   - **YES:** 2× burgers, faster, a red edge glow and **3× Greasy Gold**.
   - **NO:** "Suit yourself..." and a **Salad Revenge** wave of offended salads that block your shots.
5. **Death receipt:**
   - it prints down from a slot, itemizing your run with a red FATAL line;
   - it ends with TOTAL: YOU ARE COOKED, "Served by: Alvie the Cat", a **VISIT AGAIN (OR DON'T)** stamp and a fake **★☆☆☆☆ review** based on how you died;
   - it has **SHARE RECEIPT** (exports a PNG) and **HIDE BUTTONS FOR SCREENSHOT**.

**Wave 10: "Justice Was Served"**
- **Clearing Wave 10's Triple-Decker** cuts the music to silence and plays the story cards: "The Drive-Thru surrendered." → "She opened the bag. Checked the bun." → "No pickles." → (whistle) → smash cut to **"THEY FORGOT THE RANCH."**
- **The unlock:** the **NIGHT SHIFT UNLOCKED (ENDLESS MODE — 2x GOLD)** stamp slams down.
- **KEEP BLASTING** rolls into Wave 11+ with your streak intact, under moonlit night lighting at 2× Greasy Gold.
- **CASH OUT** banks the run and returns to the title screen.
- **Replay:** "Replay Ending" appears in Settings once you've unlocked it.

**Badges:** No Salads Allowed, Burger Brawler, Manager's Badge, Certified Ketchup Shaker, and a secret one.

**5-star polish pack**

<p align="center">
  <img src="docs/hats.png" width="180" alt="Hats & Cosmetics">
  <img src="docs/stats_wall.png" width="180" alt="Employee of the Month stats wall">
  <img src="docs/low_battery.png" width="180" alt="Low Battery Outlaw">
  <img src="docs/rate_prompt.png" width="180" alt="Drive-Thru iPad rate prompt">
</p>

- **Low Battery Outlaw:** if the phone's real battery is at or below 15% when a run starts, a golden banner announces 1.5× Greasy Gold for the run.
- **Petting Alvie:** tap Alvie on the title screen or mid-run (taps on her pet her, they don't fire). She meows, hops and tips her hat. **10 rapid taps** give her tiny sunglasses and flash "EMPLOYEE OF THE MONTH". The first time, you also get the secret **Certified Cat Petter** badge and 10 free Greasy Gold.
- **Hats & Cosmetics (100% free):** a **HATS** tab in the shop. Hats are drawn on Patty in-game, and all of them cost 0 Gold.

  | Hat | How to unlock |
  |---|---|
  | Paper Fast-Food Crown | Survive 3 waves without shooting a salad |
  | Tin Foil Hat | Survive a Hot Sauce Hallucination without losing a hat |
  | Soggy Lettuce Wig | Shoot 5 salads total (the badge of shame) |

- **Employee of the Month stats wall:** **STATS** on the title screen opens a crooked corkboard with Alvie's Polaroid. It tracks lifetime Burgers Blasted, Salads Disrespected, Public Phone Shakes, Ranch Globs Wiped, Highest Wave and High Score.
- **Drive-Thru iPad rate prompt:** after your 4th completed run, a POS tablet swivels in: *"It's just gonna ask you a quick question..."*
  - **5 STARS (Feed Alvie)** opens the official App Store / Google Play review dialog.
  - **NO TIP** gets "Alvie will remember this."

  It shows only once. Per store rules, rating gives no in-game reward.

**Weapon shop:**

| Weapon | Cost | Effect |
|---|---|---|
| Rusty Six-Shooter | Free | Jams if you get greedy |
| The Ketchup Cannon | 50 Gold | Massive splatters |
| Mustard Repeater | 120 Gold | Fastest fire rate |
| The Golden Spatula | 250 Gold | CLANG knockback, and it never clogs |

## Art: `assets/images/`

All the art you made is already installed. To replace anything, drop in a PNG (or JPG) with the same name. Anything missing is drawn as a labeled placeholder, so the game always runs.

Main art: `bg_desert_sunset`, `bg_fever`, `patty_idle`, `patty_shoot`, `title_patty`, `sidekick_alvie`, `mount_pony`, `burger_classic`, `burger_double_bacon`, `golden_curly_fry`, `hazard_soggy_salad`, `hazard_ranch_packet`, `hazard_tumbleweed`, `powerup_ghost_pepper`, `boss_triple_decker`, `boss_angry_customer`, `fever_burger`, `fever_burger_alt`, `fever_double`, `ui_cowboy_hat_life`, `icon_greasy_gold`, `gold_sacks`.

Weapons and effects: `weapon_ketchup_cannon`, `weapon_mustard_repeater`, `splat_ketchup`, `splat_mustard`, `flying_pickle`, `flying_lettuce`, `flying_cheese`, `thrown_receipt`, `thrown_bag`, `thrown_ranch_cup`, `thrown_fries`, `badge_no_salads`, `badge_burger_brawler`, `badge_manager`.

Polish-pack art: `hat_paper_crown`, `hat_tin_foil`, `hat_lettuce_wig` (drawn on Patty), `hat_icon_*` (shop portraits), `alvie_polaroid`, `alvie_peek`.

**Still placeholders** (send art and they swap in): `badge_cat_petter`, `weapon_golden_spatula`, `event_ice_cream_machine`, `unplug_switch`, `splat_ranch_lens`, `thrown_ice_cream`, `thrown_bolt`, `drive_thru_speaker`, `badge_ketchup_shaker`.

## Sound and voice: `assets/audio/`

Use `.wav`, `.mp3`, `.m4a`, `.ogg` or `.aac`. Missing files are silently skipped.

| File | When |
|---|---|
| `bgm_western_loop` | Background music |
| `sfx_banjo_hallucination` | FEVER-DREAM banjo solo (without it, the main loop plays sped up) |
| `sfx_revolver`, `sfx_spatula_clang` | Shots |
| `sfx_burger_splat` | Hits |
| `sfx_ketchup_clog`, `sfx_bottle_shake`, `sfx_splat_reload` | Clog, wet shake, unclog |
| `sfx_wiper_scrub` | Windshield-wiper ranch scrubbing |
| `sfx_salad_fail` | You shot the salad |
| `sfx_high_noon_whistle` | HIGH NOON |
| `sfx_siren` | Boss waves and the ice cream machine |
| `sfx_freeze`, `sfx_unplug` | Weapon frozen; machine unplugged |
| `sfx_speaker_crackle`, `sfx_speaker_sigh` | The drive-thru speaker |
| `sfx_receipt_print` | The death receipt |
| `sfx_western_whistle`, `sfx_record_scratch` | The Wave 10 ending |
| `sfx_alvie_meow` | Tiny garbled cowboy meow when you pet Alvie, unlock a weapon or hat, or earn a badge |
| `sfx_tip_jar` | Alvie becomes Employee of the Month |
| `vo_patty_yeehaw`, `vo_patty_eat_mustard` | Patty entering FEVER-DREAM ("YEE-HAW!", "EAT MUSTARD, YOU PATTY!") |
| `vo_karen_manager`, `vo_karen_unacceptable` | The Angry Customer ("I WANT TO SPEAK TO THE FRONTIER MANAGER!", "THIS IS UNACCEPTABLE!") |

## Demo mode, for screenshots and trailers

This jumps straight to any scene:

```bash
flutter run --dart-define=YP_DEMO=victory
# also: night, gamble, customer, machine, fever, receipt, stats, alvie, shop_hats, hats, battery, rate
```

It's off in normal builds.

## App Store / Google Play notes

- **Privacy:** declare **Data Not Collected** (App Store) and **No data collected** (Play Data safety). Everything stays on the device.
- **Fonts:** Rye, Special Elite and Courier Prime are bundled under the SIL Open Font License / Apache 2.0, both fine for commercial apps.
- **Content rating:** cartoon violence against food.
