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
flutter test           # 79 tests: every sound has a real file, Linda's timing, taps and saves, every image the code uses is registered, Alvie's dialogue, shift modifiers, props, daily special, outfits, saves + migration, the state machine, endings, burger art hooks, shop, badges, hats and stats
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
| `lib/game/game_state.dart` | The one `GameState` enum: `boot`, `intro`, `title`, `tutorial`, `playing`, `paused`, `boss`, `gamble`, `victory`, `gameOver`. |
| `lib/game/yeehaw_game.dart` | The game: the state machine (`_enter`), waves, bosses, tutorial, HIGH NOON, FEVER-DREAM, clogging, ranch, ice cream machine, gamble, endings, Night Shift and the HUD. |
| `lib/game/alvie_dialogue.dart` | Alvie's lines: rate-limited (one every 6 s), never repeats her last 4, talks like a manager from Wave 8. |
| `lib/game/shift_modifiers.dart` | The 7 optional house rules, their gold bonuses, and the per-combination high-score key. |
| `lib/game/interactive_props.dart` | Locations (Drive-Thru, Gas Station, County Fair), their breakable props, chain reactions and hidden collectibles. |
| `lib/game/daily_special.dart` | Today's Special: one challenge per calendar day. |
| `lib/game/targets.dart` | Burger art hooks: each target's `normal` / `damaged` / `defeated` sprite, with graceful fallbacks. |
| `lib/game/components/` | Targets (motion, taunts, toothpick flags, box opening), particles, stains, splats, banners, ranch globs, dust and the text renderer. |
| `lib/game/tuning.dart` | **Every gameplay number in one place.** Tweak difficulty here. |
| `lib/game/save_manager.dart` | The only code that touches SharedPreferences: type-safe getters with defaults, versioned migration, and Reset All Progress. Old keys are never renamed. |
| `lib/game/game_data.dart` | In-memory save state (high score, Greasy Gold, weapons, badges, hats, endings, settings), the weapon catalog and the badges. |
| `lib/game/sound_manager.dart` | Sound and voice hooks. Missing files fail silently. |
| `lib/game/sprite_loader.dart` | Asset-ready sprite loader. It uses your PNG or JPG if present and draws a labeled Canvas placeholder if not. |
| `lib/ui/intro_overlay.dart` | First-launch lore cards. |
| `lib/ui/title_overlay.dart` | Drive-Thru Menu title screen. |
| `lib/ui/settings_overlay.dart` | Saloon-sign Settings. |
| `lib/ui/drive_thru_gamble_overlay.dart` | The Supersize speaker. |
| `lib/ui/death_receipt_overlay.dart` | The printing receipt, 1-star review and Share. |
| `lib/ui/victory_ending_overlay.dart` | All four endings: "Justice Was Served" plus the three secret ones. |
| `lib/ui/intercom_banner.dart` | The crackling drive-thru intercom that talks at the start of each story wave. |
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

<p align="center"><img src="docs/burgers.png" width="220" alt="The new burgers"></p>

- **Pickle Taunt:** lobbed Classic burgers hang at the top of their arc for 0.7 s, stick out a pickle and go *NYEH!* Hit one mid-taunt for a **PETTY CRIT**: 2× points, +3 Greasy Gold and an X-eyed corpse.
- **Foil-Wrapped Double Bacon Melt:** the first hit rips the foil (silver shards, "FOIL RIPPED!") and it panics; the second hit flattens it.
- **Slider Stampede Box** (Wave 4+): a takeout box lobbed high. The lid flips open at the top of its arc, or sooner if you shoot it, and 3 fast mini sliders charge. A stampede can cost you at most one hat.
- **99¢ Special** (Wave 2+): a small bargain burger with a toothpick flag that zips by. +4 bonus Greasy Gold.
- **The Soggy Side Salad:** don't shoot it. It shows "REALLY? A SALAD?" and costs a hat.
- **HIGH NOON:** an 8-hit streak gives 5 seconds of slow-mo, letterbox bars, sepia and 2× points.
- **FEVER-DREAM:** the rare Ghost Pepper gives 7 seconds of a neon space-desert, a fiery border, googly-eyed swirling burgers, rainbow splats, banjo music and **×5**.
- **Waves:** 22 seconds each, getting faster every wave. Bosses on Waves 3, 5, 7, 9 and 10:
  - **The Manager's Special** (3, 7, 10): the Triple-Decker, 15 / 20 / 25 hits.
  - **The Angry Customer** (5, 9): shoot what she throws, never her. It fills the **CALMED DOWN** meter, and four hits on Patty fill the **COMPLAINT METER** and cost a hat.

  | Wave | Spawn every | New this wave |
  |---|---|---|
  | 1 | 1.40 s | Classics, 1–2 salads |
  | 2 | 1.25 s | Curly Fries, tumbleweeds, 99¢ Special |
  | 3 | 1.15 s | Double Bacon Melt · **Manager's Special** |
  | 4 | 1.05 s | Ranch packets, Ghost Pepper, Slider Stampede |
  | 5 | 0.95 s | Faster salads · **Angry Customer** |
  | 6 | 0.90 s | The soft-serve breach (ice cream machine, guaranteed) |
  | 7 | 0.85 s | **Manager's Special** (20 hits) |
  | 8 | 0.78 s | More ranch |
  | 9 | 0.72 s | **Angry Customer** |
  | 10 | 0.65 s | **The Triple-Decker, 25 hits** |
  | 11+ | down to 0.45 s | Night Shift (endless, 2× gold) |

- **Fair-play guardrails:** salads never spawn within 60 px of a burger; ranch swipes only scrub and never fire; clog, ranch and ice cream are kept at least 4 s apart; RIDE AGAIN resets everything, music speed included.

**The 10-wave story**

<p align="center">
  <img src="docs/story_wave8.png" width="200" alt="Wave 8 sunset with the intercom">
  <img src="docs/story_night.png" width="200" alt="Night Shift with the neon sign">
</p>

- **The intercom:** at the start of every wave a crackling speaker banner slides in for 2.5 s (it never blocks taps): *"Ma'am, you're holding up the line."* … *"Alvie has betrayed us."* … *"Empty the freezer. Give her everything."*
- **The sun sets as you fight:** bright High Noon (Waves 1–3), warm Golden Hour (4–6), blood-orange Sunset (7–9), then Night Shift with a glowing neon DRIVE-THRU sign (10+).
- **Alvie defects:** a glinting gold MANAGER badge from Wave 8. She trembles during bosses, hops and tips her hat in FEVER-DREAM, and dozes off (Zzz) if you stop shooting.

**Title screen extras**
- **DAILY SPECIAL:** one challenge per day, different for each player. Some build up over the day (*Blast 40 burgers today*), some must happen in one run (*Side of Sliders: splat 6 mini sliders*). It pays 50–200 Greasy Gold; tap CLAIM once it's done.
- **Secret Menu:** tap the logo 5 times. Found endings (with replay), cryptic hints for the rest, Alvie's crown, the Perfect Order badge and your roadside collectibles.
- **Time of day:** 10 PM–4 AM the menu gets a Night Shift wash and line; 5–10 AM it reminds you breakfast ends at 10:30. Tips rotate every few seconds.
- **Outfits** (shop tab, free, 10 total): Ranch Hand (100 burgers), Sepia Sheriff (Wave 5), Wanted Outlaw (Wave 7), Night Shift Deputy (beat Wave 10), Ketchup-Stained Apron (500 burgers), Corporate Cowgirl (Employee of the Month), Lettuce Traitor (Healthy Choices ending), Accounting Accomplice (Linda's memo) and Golden Hour Duster (catch the Golden Bun). They're color treatments until outfit art exists (see ART_NEEDED.md).

**Alvie talks** (one speech bubble for all of it)
- A speech bubble over his rocking chair for misses, 5/10/20/30 streaks, rare enemies (Ghost Pepper, 99¢ Special, Slider box), boss waves, chain reactions, being petted, and big shop purchases (120+ Gold).
- At one hat left he says something supportive-ish, and once a run (50%) digs a **spare hat** out from under the fryer. That's the only healing in the game, and No Refunds turns it off.
- From Wave 8 he wears the MANAGER badge and "writes you up" instead.

**Shift modifiers** (title screen, after the tutorial). Mix and match; every combination keeps its own high score.

| Modifier | Effect | Gold |
|---|---|---|
| Black Friday | Spawns twice as often | ×1.5 |
| Understaffed | One hat | ×2.0 |
| Budget Cuts | Rusty Six-Shooter only (your purchases are kept) | ×1.4 |
| Extra Greasy | Everything 30% faster | ×1.4 |
| No Refunds | No spare hat from Alvie | ×1.2 |
| Employee Appreciation Day | Just 2× gold | ×2.0 |
| OSHA Nightmare | More ranch, more ice cream meltdowns, extra barrels with bigger blasts, shorter hazard breaks | ×1.5 |

Bonuses multiply, capped at ×5.

**Pacing: let them laugh first**
- **The first shift** (a player's first run) is deliberately small: burgers, exactly one salad (Wave 2, with a slow-motion beat so they see it and decide), and the death receipt.
  - No Angry Customer, ice cream machine, speaker gamble, ranch, power-ups, UFO, Linda or vending machine.
  - Shift modifiers and the Employee Handbook appear on the menu after that run.
- **The quiet:**
  - High Noon (at an 8-streak) has no banner. The whistle, the slow-down and the letterbox carry it, with a small "HIGH NOON · 2X" caption in the bar.
  - The same breath (slow time, warm sepia, letterbox) marks the quiet before a boss and the exhale after a wave.
- **Fewer banners:** achievements, badges, unlocks, collectibles and documents never interrupt play. They're held and told in one line when the wave ends ("+2 more in the Handbook"), or back on the menu after the first shift.
- **The death receipt is one sentence:** the cause of death, written from how she actually died:
  - the salad;
  - ranch on the lens;
  - the item the customer threw;
  - greed on Supersize;
  - the burger that did it.
  - Wave, score and gold sit quietly on one line under it.

**The roadside**
- The standoff moves down the road, with a crossfade and a location banner at each change:
  - **The Drive-Thru** (desert): Waves 1–3;
  - **The Abandoned Gas Station:** Waves 4–6;
  - **The County Fair:** Waves 7–9;
  - Wave 10 returns to the Drive-Thru for the final showdown ("Back where it started.");
  - Night Shift rotates through all three.
- Each location gets its own props, randomly placed each wave. They're kept off the road, the controls, the characters and the spawn points. Shots that miss every target hit the scenery instead. Props never steal a real hit, and a scenery hit never counts as a miss or breaks a combo.

| Prop | Hits | What happens |
|---|---|---|
| Abandoned truck | 3 | windows crack, smoke, metal debris, sometimes a honk |
| Sign | 1 | wood splinters, topples; a paper notice reads "NO REFUNDS", "GAS 99¢", "COUNTY FAIR"… |
| Ticket booth | 2 | glass and wood; sometimes a coupon, receipt or small reward |
| Ketchup barrel | 2 | explodes, splats nearby burgers, sets off other barrels: **CHAIN REACTION!** |
| Cactus | 3 | takes damage, green fragments |

- Scenery pays a little Greasy Gold, always less than combat.
- Effects respect Reduced Flashing, Screen Shake and Haptics.
- Alvie comments now and then without repeating herself. If Linda is on screen, Linda comments instead.
- Six hidden **collectibles** (two per location, e.g. the 1987 Gas Coupon and the Blue Ribbon for pickles) turn up in broken props. They're tracked on the Secret Menu.
- **Property achievements:** Property Damage, Insurance Nightmare (25 props), Not My Truck, Extra Ketchup (3 burgers with one barrel), Fairground Menace (5 props at the fair), Road Trip (visit all three locations) and Financial Liability (100 props).

**Animation**
- **Characters:**
  - Patty breathes, crossfades between idle and shooting poses, and her shoulders kick on a spring when she fires.
  - Alvie breathes, leans toward the action and reacts to events: she startles at explosions, the boss and the UFO, and stretches after a wave.
  - Linda eases to a stop and back up to speed, with a bob timed to her steps.
- **Burgers:** each type has its own gait:
  - classics bounce unevenly;
  - Double Bacons hop heavily and land hard;
  - sliders skitter;
  - bosses stomp.
- **Encounters:** the UFO accelerates, banks and warms up its beam, and the abducted burger struggles on the way up. The vending machine rocks harder with each tap, and its prize drops out and bounces.
- **Effects:**
  - Debris has weight: lettuce drifts down while metal drops fast.
  - Props rock away from the shot.
  - Cacti sway in the wind.
  - Smoke drifts and spreads out.
  - Everything that walks the road has a contact shadow.
- **Under the hood:** all motion uses delta time and damped springs (`lib/game/motion.dart`).
- **Reduced Motion** (Settings) tones idle motion and wobble down.
- Extra animation frames that switch on automatically are listed in `ART_NEEDED.md`.

**Rare encounters and secrets**
- **Linda from Accounting:** a rare, harmless cow who wanders across the horizon (first sighting after 90–450 s of play, then every 180–600 s; rarer during bosses; never in menus, the tutorial or endings).
  - **What she does:** waddles, stops to chew, turns to glare when tapped, and gets snippier the more you poke her. Tapping her never fires a shot, counts as a miss or breaks a combo, and she never blocks a burger.
  - **Variants:** sunglasses (rare), upside-down floating during FEVER-DREAM, and a folder under her arm that leaks a classified document.
  - **Achievements:** Moo Mind Your Business, Witness Protection, Udderly Suspicious, Beef With the Supplier (10 taps), Creative Accounting. The first document also unlocks the Accounting Accomplice outfit.
  - **Documents:** six of them, all filed in the Employee Handbook.
- **UFO abduction (rare):**
  - **What happens:** a saucer flies in, hovers over a burger and turns on a green beam; the burger panics and floats up, then the UFO leaves.
  - **Variants:**
    - the burger refuses to go;
    - the burger slips out halfway, then gets reeled back in;
    - the UFO flies upside down during FEVER-DREAM;
    - very rarely, it tries to take Linda, and she is not impressed.
  - **Rules:** it can't be shot and never hurts anyone.
  - **Achievements:** First Contact, Take Me to Your Manager, Unidentified Frying Object, Udder Space.
- **Other rare events:** Golden Bun (+100 gold), Burger Funeral, Employee Walkout, the Burger Snitch and a burger in Witness Protection.
- Rare events never overlap each other, Linda or the vending machine.
- **Broken vending machine (from Wave 2):**
  - **Tokens:** every 20 burgers earns a token. Tokens are earned only; there are no purchases and no paid random rewards.
  - **The machine:** it flickers, sparks and shows your tokens.
  - **Taps:** tap 1 shakes it; tap 2 rattles it with an error message; tap 3 dispenses and uses a token. Tapping it never fires a shot or breaks a combo.
  - **Prizes:** gold, a power-up, a spare hat (once per run, only if the shift allows it), an expired coupon, a classified receipt, a mystery collectible or the rare jackpot.
  - **Achievements:** Mechanical Failure, Percussive Maintenance, Questionable Purchase, Jackpot Justice, Loyal Customer (10 uses).
- **Kill-cam:** the final boss kill plays in slow motion with a zoom and letterbox, then a branded snapshot can be shared from the receipt or the victory screen (SHARE KILL-CAM).
- **Secret Night Shift bosses** (25% of Night Shift bosses): the Burger Cartel (bodyguards first), the Drive-Thru Demon and the FDA Violation (mutates at half health).
- **Alvie's tip jar** (sometimes at a 10-streak) and an **Employee of the Month** award (+250 gold) for the Flawless Order.
- **Employee Handbook** (STATS → EMPLOYEE HANDBOOK): every enemy, encounter, secret boss, classified document, piece of property damage, collectible, ending and shift record you've found.
- **Sound:** with no audio files, the game now plays original synthesized Western music and effects. Any real file you add replaces them.

**Juice:** hit-stop and white hit-flashes, topping bursts, decaying screen shake, Patty's recoil and aim tilt, brass shell casings that *tink* off the dirt, ketchup splats that grow with trigger pressure, drooping mustard arcs, the spatula's CLANG, condiment stains that slide down the scenery for 10 s, tumbleweeds that shatter into twigs, wind-blown litter, a wanted-board scoreboard that rattles dust when you're hit, and lost hats that fly to the HUD, get bitten and crumble.

**The 5 tactile chaos features**
1. **Shake to unclog:** sustained fire builds a **SAUCE PRESSURE** heat meter, which jams even the six-shooter. Then "CLOGGED! SHAKE THE BOTTLE!" appears: give the phone 5 firm shakes, with wet haptic thuds, sputtering drops and a "SPLAT-RELOAD!" burst. **No-Shake Mode** in Settings makes it 4 taps instead.
2. **Ranch on the lens:** ranch packets fly at the camera. Pop one far away and it's harmless. Close up, 2–3 globs splat on the lens; scrub them with your thumb and they leave smudged streaks.
3. **Ice cream machine broken:** guaranteed on Wave 6 (the story's soft-serve breach), then a 15% chance per wave. A siren sounds, the machine drops in and starts spraying. Tap the red **UNPLUG!** switch 5 times. Hitting the ice cream instead freezes your weapon for 1.5 seconds.
4. **Drive-thru speaker gamble:** shown after every boss.
   - **YES:** about 1.4× the burgers, a bit faster, a red edge glow and **3× Greasy Gold**.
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

**Three secret endings**

<p align="center">
  <img src="docs/ending_healthy.png" width="180" alt="Healthy Choices ending">
  <img src="docs/ending_alvie.png" width="180" alt="Alvie Takes Over ending">
  <img src="docs/ending_flawless.png" width="180" alt="Flawless Order ending">
</p>

| Ending | How | Reward |
|---|---|---|
| **Healthy Choices** (joke) | Shoot 3 salads in one run | Spa flutes, the Soggy Lettuce Wig, and **TRAITOR TO THE DRIVE-THRU** stamped on the receipt |
| **Alvie Takes Over** | Clear Wave 10 after petting Alvie 10 times that run | Night Shift + a tiny golden crown on Alvie, forever |
| **Flawless Order** (true) | Clear Wave 10 without losing a hat or shooting a salad | Night Shift + the gold **Perfect Order** badge |

Each one plays its own title cards, then slowly pans across its illustration before the stamp lands. Found endings get their own replay button in Settings.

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
  | Soggy Lettuce Wig | Shoot 5 salads total, or 3 in one run (the badge of shame) |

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
| Mustard Repeater | 180 Gold | Fastest fire rate |
| The Golden Spatula | 400 Gold | CLANG knockback, and it never clogs |

## Art: `assets/images/`

All the art you made is already installed. To replace anything, drop in a PNG (or JPG) with the same name. Anything missing is drawn as a labeled placeholder, so the game always runs.

Main art: `bg_desert_sunset`, `bg_fever`, `patty_idle`, `patty_shoot`, `title_patty`, `sidekick_alvie`, `mount_pony`, `burger_classic`, `burger_double_bacon`, `golden_curly_fry`, `hazard_soggy_salad`, `hazard_ranch_packet`, `hazard_tumbleweed`, `powerup_ghost_pepper`, `boss_triple_decker`, `boss_angry_customer`, `fever_burger`, `fever_burger_alt`, `fever_double`, `ui_cowboy_hat_life`, `icon_greasy_gold`, `gold_sacks`.

Weapons and effects: `weapon_ketchup_cannon`, `weapon_mustard_repeater`, `splat_ketchup`, `splat_mustard`, `flying_pickle`, `flying_lettuce`, `flying_cheese`, `thrown_receipt`, `thrown_bag`, `thrown_ranch_cup`, `thrown_fries`, `badge_no_salads`, `badge_burger_brawler`, `badge_manager`.

Burgers: `burger_taunt`, `burger_taunt_damaged`, `burger_taunt_defeated`, `burger_foil`, `burger_foil_damaged`, `burger_foil_defeated`, `slider_box` (the lid animation is cut from this one image), `slider_mini`. Map new looks in `lib/game/targets.dart`.

Endings: `ending_healthy.jpg`, `ending_alvie.jpg`, `ending_flawless.jpg`, `badge_perfect_order`.

Polish-pack art: `hat_paper_crown`, `hat_tin_foil`, `hat_lettuce_wig` (drawn on Patty), `hat_icon_*` (shop portraits), `alvie_polaroid`, `alvie_peek`.

**Still needed:** see [`ART_NEEDED.md`](ART_NEEDED.md) for every missing image, with exact filenames, sizes and descriptions.

## Sound and voice: `assets/audio/`

**The whole soundtrack is original and already installed:** 60 sound effects and 5 music loops, synthesized from scratch by `tool/audio/generate_audio.py`. No samples or third-party audio are used, so there's nothing to license. To tweak a sound, edit its function and re-run:

```bash
python3 tool/audio/generate_audio.py                 # everything
python3 tool/audio/generate_audio.py --only sfx_moo  # just one
```

Any file you drop in with the same name replaces the generated one (`.wav`, `.mp3`, `.m4a`, `.ogg` or `.aac`).

**Music** changes with the game: `bgm_title` (lazy guitar and whistle on the menu), `bgm_western_loop` (main theme: galloping guitar, clip-clop and a whistled melody), `bgm_boss` (driving riff, toms, anvil), `bgm_night` (Night Shift: lonely twang, harmonica and crickets) and `sfx_banjo_hallucination` (FEVER-DREAM banjo breakdown). The loops are `.wav`, so they repeat with no gap; the music ducks under the pause menu and the receipt.

**Sound effects** (`.mp3`):

| Moment | Sounds |
|---|---|
| Shooting | `sfx_revolver`, `sfx_spatula_clang`, `sfx_casing_tink`, `sfx_miss` (ricochet) |
| Hits | `sfx_burger_splat`, `sfx_crunch` (fries), `sfx_twig_snap` (tumbleweeds), `sfx_sizzle` (ghost pepper), `sfx_foil_rip`, `sfx_box_pop`, `sfx_pickle_taunt`, `sfx_ka_ching` (PETTY CRIT) |
| Hazards | `sfx_ketchup_clog`, `sfx_bottle_shake`, `sfx_splat_reload`, `sfx_ranch_splat`, `sfx_wiper_scrub`, `sfx_siren`, `sfx_freeze`, `sfx_unplug`, `sfx_whoosh` (thrown items), `sfx_thud` |
| Getting hurt | `sfx_hat_lost`, `sfx_chomp`, `sfx_salad_fail`, `sfx_game_over`, `sfx_receipt_print` |
| Waves and bosses | `sfx_radio_click`, `sfx_speaker_crackle`, `sfx_speaker_sigh`, `sfx_order_bell` (boss incoming), `sfx_boss_down`, `sfx_wave_clear`, `sfx_high_noon_whistle`, `sfx_fever_end` |
| Endings | `sfx_western_whistle`, `sfx_record_scratch`, `sfx_spa_flutes` |
| Scenery and secrets | `sfx_prop_hit`, `sfx_metal_hit`, `sfx_wood_break`, `sfx_glass_break`, `sfx_car_horn`, `sfx_tractor_beam`, `sfx_vend_rattle`, `sfx_spark`, `sfx_coin`, `sfx_wind`, `sfx_vending`, `sfx_ufo`, `sfx_document`, `sfx_achievement` |
| Characters | `sfx_alvie_meow`, `sfx_tip_jar`, `sfx_moo`, `sfx_moo_annoyed`, `sfx_chew`, `sfx_hoofstep` |
| Menus | `sfx_ui_tap` (wooden buttons), the revolver (red neon buttons) |

**Still needed: voice lines.** A silent comedy doesn't get a 10: record the six in `docs/VOICE_RECORDING.md` first. They can't be faked convincingly, so they stay silent (no beeps) until real recordings are added. `docs/VOICE_RECORDING.md` has the full script (including four optional extra lines for the boss kill, game over, salad shot and Linda's documents), and `tool/audio/process_voice.py` trims and levels your takes:

| File | Line |
|---|---|
| `vo_patty_yeehaw` | "YEE-HAW!" (entering FEVER-DREAM) |
| `vo_patty_eat_mustard` | "EAT MUSTARD, YOU PATTY!" (entering FEVER-DREAM) |
| `vo_karen_manager` | "I WANT TO SPEAK TO THE FRONTIER MANAGER!" (Angry Customer arrives) |
| `vo_karen_unacceptable` | "THIS IS UNACCEPTABLE!" (you shot the customer) |

## Demo mode, for screenshots and trailers

This jumps straight to any scene:

```bash
flutter run --dart-define=YP_DEMO=victory
# also: night, gamble, customer, machine, fever, receipt, stats, alvie, shop_hats, hats, battery, rate,
#       action, clog, ranch, wave1..wave10, burgers, burger_showcase,
#       ending_healthy, ending_alvie, ending_flawless, title, daily, secret,
#       shop_outfits, modifiers, props, encounters, linda, linda_glasses,
#       linda_folder, linda_fever, ufo, ufo_linda, vending, location_gas,
#       location_fair, wreck_gas, wreck_fair, rare, soak, humanbot
#       (YP_HOUR=23 previews the night menu; YP_PERF=true shows a frame-time overlay)
```

It's off in normal builds.

## Saves, settings and the app lifecycle

- **Non-destructive saves:** every key that ever shipped keeps its name. `SaveManager` reads everything type-safely (a corrupted value falls back to its default instead of crashing) and migrates old saves in place (`yp.saveVersion`, currently 2).
- **Saved:** intro/tutorial/Night Shift flags, completed runs, Greasy Gold, weapons, hats, outfits (reserved), badges, endings, Handbook discoveries (the first time you see each target or ending), daily-challenge date + claimed flag, best score per shift (`day`, `night`), lifetime stats, and the settings below.
- **Settings:** Banjo Intensity, Splat Volume, Phone Jiggle (haptics), No-Shake Mode, **Screen Shake** (0–100%) and **Reduced Flashing**. **Reset All Progress** at the bottom of Settings asks twice and keeps your settings.
- **Backgrounding:** a call, notification shade or app switch pauses the run, silences the music and stops the accelerometer. Nothing is lost; you come back to the Pause menu.

## Store kit: `store/`

<p align="center"><img src="store/feature_graphic_1024x500.png" width="512" alt="Google Play feature graphic"></p>

- `app_icon_1024.png`: Patty's grin with the Ketchup Cannon and Mustard Repeater crossed over a desert sunset. No transparency. It's already installed in the iOS, Android and web icon sets (and the Swift app).
- `feature_graphic_1024x500.png`: the Google Play banner.
- `screenshots/ios/` (1290 × 2796) and `screenshots/android/` (1080 × 1920): five captioned, real in-game screenshots.
- `listing.md`: app name, subtitle, short and full description, ready to paste.
- `privacy-policy.html`: "Yeehaw Patty collects zero personal data." Both stores need it at a public URL. GitHub Pages only serves private repos on paid plans, so the easiest free options are dragging the file into Netlify Drop or deploying it to Vercel.

## App Store / Google Play notes

- **Privacy:** declare **Data Not Collected** (App Store) and **No data collected** (Play Data safety). Everything stays on the device.
- **Fonts:** Rye, Special Elite and Courier Prime are bundled under the SIL Open Font License / Apache 2.0, both fine for commercial apps.
- **Content rating:** cartoon violence against food.
