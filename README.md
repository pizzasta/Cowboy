# Yeehaw Patty
### Cowgirl vs. Cheeseburger

A deadpan, hyper-realistic quick-draw arcade game for iPhone. Think gritty Western meets a glossy fast-food commercial.

- Native **Swift + SwiftUI + SpriteKit**. Portrait only, one-handed thumb play.
- **No third-party packages, no SDKs, no servers.** Works fully offline. Saves to `UserDefaults`.
- Playable right away with drawn placeholder art. Drop in photorealistic PNGs to get the full joke.


<p align="center"><img src="docs/screen_mockup.png" width="300" alt="Yeehaw Patty gameplay mockup"></p>

**The art is already installed.** That covers the Drive-Thru backdrop, Yeehaw Patty, all three burgers, the curly fry, the salad and the splatter effects. It also covers the Set 2 extras: Alvie, the pony, Greasy Gold, the weapon art, the tumbleweed, ranch, the chili, the badges, the signposts and the red hats. Everything is in `YeehawPatty/Assets.xcassets`. To swap any of them, replace the PNG in its image set with one of the same name.


> **New: the Flutter + Flame edition** lives in [`yeehaw_patty_flutter/`](yeehaw_patty_flutter/README.md). One codebase ships to both the **App Store and Google Play**. It has the lore intro, the Drive-Thru Menu title screen, the first-run tutorial, the saloon-sign Settings, the Wave 10 "Justice Was Served" ending with Night Shift endless mode, and a shareable Death Receipt. Its README covers running it and exporting the `.ipa` and `.aab`. This folder (`YeehawPatty/`) is the original native Swift/SpriteKit version.

---

## Files

| File | What it does |
|---|---|
| `YeehawPatty/YeehawPattyApp.swift` | App entry point. Locks to portrait and hides the status bar. |
| `YeehawPatty/GameView.swift` | SwiftUI shell: hosts the SpriteKit scene, plus the main menu, pause screen and the "HERE LIES THE COWGIRL" game-over card. |
| `YeehawPatty/GameScene.swift` | The game: targets, tapping, HIGH NOON slow-mo, boss waves, particles, screen shake, letterbox bars, HUD. Gameplay numbers are in `enum Tuning` at the top. |
| `YeehawPatty/WeaponShopView.swift` | The Greasy Gold weapon shop. |
| `YeehawPatty/GameData.swift` | Saves high score, Greasy Gold, unlocked/equipped weapon and settings. Also holds the weapon catalog. |
| `YeehawPatty/SoundManager.swift` | Optional sound hooks (AVFoundation) and haptics. |
| `YeehawPatty.xcodeproj` | The ready-to-open Xcode project. |
| `YeehawPatty/Assets.xcassets` | Where your PNG art and the app icon go. |
| `YeehawPatty/SpriteAssets.swift` | The asset-ready sprite system. It uses your PNG if one is there, and draws a placeholder if not. |

---

## Play it (Mac + Xcode 26)

The repo includes a ready-made Xcode project, so there is nothing to set up by hand.

1. **Download the code.** On GitHub, click the green **Code** button, then **Download ZIP**, and unzip it. If you use git, `git clone` works too.
2. **Open the project.** Double-click **`YeehawPatty.xcodeproj`**.
3. **Pick where to run it.** At the top of the Xcode window, choose an iPhone simulator, such as *iPhone 17 Pro*.
4. **Press ⌘R** (or the ▶ Play button). The game opens on the main menu. Tap **DRAW!**

**To play on your own iPhone:**
1. Plug the phone in and select it at the top of Xcode.
2. Click the blue **YeehawPatty** project icon, then go to *Signing & Capabilities* and choose your **Team** (sign in with your Apple ID if Xcode asks).
3. If Xcode says the bundle identifier is taken, change `com.yeehawpatty.game` to something unique, such as `com.yourname.yeehawpatty`.
4. The first time, your iPhone may ask you to trust the developer. Go to *Settings ▸ General ▸ VPN & Device Management*.

The project is already set to iPhone only, portrait only, full screen, hidden status bar and iOS 16 or later. A placeholder app icon is included. Replace `YeehawPatty/Assets.xcassets/AppIcon.appiconset/AppIcon.png` with your own 1024 × 1024 PNG, which must have no transparency.

---

## Making it look unhinged: the art

Each visual checks `Assets.xcassets` for an image with the **exact** name below. If it finds one, it uses it. Otherwise it draws a placeholder. You don't need to change any code.

**How to add one:** make a transparent PNG, name it exactly as listed (e.g. `burger_classic.png`), and drag it onto **Assets.xcassets** in Xcode's left sidebar. Xcode names the image set after the file. Rebuild.

| Asset name | What it should be | Suggested size |
|---|---|---|
| `bg_desert_sunset` | Cinematic, dusty Wild West road at sunset. The road should vanish at the horizon. | 1290 × 2796 (portrait) |
| `cowgirl_idle` | Serious cowgirl, hand on holstered revolver, feet at the bottom of the image | ~600 × 960 |
| `cowgirl_shoot` | Same cowgirl, revolver raised and pointed up and to the right | ~600 × 960 |
| `burger_classic` | Glistening, studio-lit cheeseburger | ~660 × 510 |
| `burger_double_bacon` | Massive double bacon cheeseburger | ~720 × 720 |
| `golden_curly_fry` | One golden curly fry | ~480 × 480 |
| `hazard_soggy_salad` | Sad Caesar salad in a fogged plastic clamshell | ~660 × 510 |
| `boss_triple_decker` | Giant, monstrous triple-decker | ~1260 × 1440 |
| `splat_ketchup` | Ketchup splatter (top-down) | ~480 × 480 |
| `splat_mustard` | Mustard splatter (top-down) | ~480 × 480 |
| `flying_pickle` | A single pickle chip | ~190 × 190 |
| `flying_lettuce` | A torn lettuce shred | ~250 × 180 |

These are **optional extras**. The placeholders work fine, but you can override them:

| Asset name | What it is |
|---|---|
| `flying_cheese` | Cheese shard debris |
| `fx_muzzle_flash` | Muzzle flash. Use a white or pale flash, because the game tints it per weapon. |
| `icon_cowboy_hat` | The tiny cowboy hats that show your lives |
| `hazard_ice_cream_machine` | The broken soft-serve machine. A drawn placeholder is included. |
| `ice_cream_unplug_switch` | The glowing red UNPLUG switch |
| `thrown_ice_cream` | A glob of melted soft serve |
| `thrown_bolt` | A loose metal bolt |
| `drive_thru_speaker` | The crackling drive-thru speaker post |

**Lining up your art.** Two values at the top of `GameScene.swift` → `enum Tuning` control this:
- `horizonFromTop`: where the road meets the horizon in `bg_desert_sunset`, from 0 (top) to 1 (bottom). It's set to `0.693` for the Drive-Thru backdrop.
- `roadVanishX`: where the road vanishes, from 0 (left) to 1 (right). It's set to `0.266`.
- `muzzleOffset`: where the revolver tip is in `cowgirl_shoot`. `x` is measured from the center (+ is right). `y` is measured from her feet (0) to the top of her hat (1). It's set to `(0.36, 0.86)` for the current art, which is her right revolver.

**Art tips:** Generate dramatic, studio-lit, hyper-realistic images. Have the cowgirl stare straight ahead like a movie poster, and make the burgers glossy like a commercial. Remove the backgrounds (Canva works), then export as PNG.

---

## Sound hooks

Drag any of these into the `YeehawPatty` folder in Xcode's left sidebar. You can use `.wav`, `.mp3`, `.m4a`, `.caf` or `.aif`. Missing files are silently skipped.

| File name | When it plays |
|---|---|
| `sfx_revolver` | Every shot. The Ketchup Cannon plays it pitched down and the Mustard Repeater plays it pitched up. |
| `sfx_burger_splat` | Burger hits and explosions |
| `sfx_salad_fail` | You shot the salad |
| `sfx_high_noon_whistle` | HIGH NOON begins |
| `sfx_spatula_clang` | Every swing of the Golden Spatula |
| `bgm_western_loop` | Background music, looped |
| `sfx_fever_start` | You shot the Ghost Pepper |
| `sfx_siren` | The Angry Customer is coming |
| `sfx_clog_pfft` | Firing while clogged, a dry sad sputter |
| `sfx_bottle_shake` | Every shake, an aggressive wet pffft-splat |
| `sfx_unclog_splat` | The bottle unclogs |
| `sfx_ranch_wipe` | Scrubbing ranch off the lens |
| `sfx_machine_spark` | The broken ice cream machine sputtering |
| `sfx_unplug` | The ice cream machine powers down |
| `sfx_speaker_crackle` | The drive-thru speaker talking |
| `sfx_speaker_sigh` | "Suit yourself." |
| `sfx_receipt_print` | The death receipt printing |
| `bgm_fever_banjo` | FEVER-DREAM music: an aggressively fast, distorted banjo solo, looped |

Audio uses the `.ambient` session. It mixes with the player's own music and respects the silent switch.

---

## How it plays

- **Tap a target to quick-draw.** Tapping empty desert breaks your streak.
- **Classic Cheeseburger:** 1 tap. +10 pts, +1 Greasy Gold.
- **Double Bacon Melt:** armored. The first tap cracks it and the second destroys it. +25 pts, +3 Gold.
- **Golden Curly Fry:** fast. +50 pts, +5 Gold.
- **Soggy Side Salad:** **DO NOT SHOOT.** Shooting it costs 1 life, kills your streak and shows "REALLY? A SALAD?"
- **HIGH NOON:** 10 kills in a row gives 5 seconds of slow-mo, letterbox bars, a golden sepia tint and **2× points**.
- **Boss wave (every 30 s):** "THE MANAGER'S SPECIAL APPROACHES." The Triple-Decker needs 15 taps before it reaches you.
- **Lives:** 3 tiny red cowboy hats. You lose one when a burger reaches you or when you shoot a salad.
- **Feral Tumbleweed:** rolls along the ground. It's a bonus target worth +15 pts and +2 Gold, and it's harmless if it gets away.
- **Dreaded Ranch Dressing:** don't shoot it. If you do, ranch covers the screen for a few seconds and your streak resets. You don't lose a life.
- **Winged Chili:** shoot it for instant HIGH NOON ("SPICY.").
- **Ghost Pepper (Hot Sauce Hallucination):** a rare, blazing pepper streaks across the screen. Shoot it for **7 seconds of FEVER-DREAM and ×5 points**:
  - The sunset turns into a neon space-desert, with a flickering fire border around the screen.
  - Burgers grow googly eyes and tiny cowboy hats, and the boss becomes a multi-eyed horror. Everything swirls unpredictably.
  - Every shot splatters neon sparks and rainbow condiments.
  - The music switches to `bgm_fever_banjo`. If you haven't added that file, the regular loop plays sped up instead.
  - No salads or ranch spawn. It's pure burger chaos.

<p align="center"><img src="docs/fever_mockup.png" width="300" alt="FEVER-DREAM mode mockup"></p>
- **Alvie** rocks in her chair beside the drive-thru and comments on your choices. **The pony** waits patiently with the order.

### Boss wave: The Angry Customer

Boss waves alternate. The Manager's Special comes first, at 30 seconds. Then the siren sounds and a storm-walking, hand-waving **Angry Customer** demands to speak to the manager.

- She lobs **side salads, handfuls of loose fries, crumpled receipts, paper bags and ranch cups** at Patty. Shoot them down. Thrown salads are fine to shoot ("SALAD EXCEPTION.").
- **ANGER LEVEL** drains as she runs out of things to throw. **COMPLAINT METER** fills each time something hits Patty. Four complaints cost a hat.
- **Don't shoot her.** It costs 100 points and your streak ("SHE'S A CUSTOMER."), and she throws three more things.
- Regular burgers keep coming behind her at a slower rate.
- She leaves a 1-star review and storms off. You get +300 points and +20 Greasy Gold. Take **zero complaints** to earn +15 more Gold and the **Manager's Badge**.

<p align="center"><img src="docs/customer_mockup.png" width="300" alt="Angry Customer boss wave mockup"></p>

### Dumb achievement badges

| Badge | How to earn it |
|---|---|
| No Salads Allowed | Score 300+ in a run without shooting a single salad |
| Burger Brawler | Defeat the Manager's Special |
| Manager's Badge | Survive the Angry Customer with zero complaints |

Earned badges light up on the main menu and are announced on the game-over card.

### Ranch on the lens

Dreaded Ranch packets now float up the road **straight at the camera**, growing as they come.

- Shoot one while it's still far away and it pops harmlessly ("RANCH AVERTED.").
- Shoot it up close, or let it reach you, and it bursts onto the **camera lens**. Thick ranch covers half your screen.
- **Scrub it off with your thumb**, back and forth like a windshield wiper, while the burgers keep coming. Touches that start on the ranch scrub instead of shooting. ("LENS CLEAN.")

### CRITICAL ERROR: ICE CREAM MACHINE BROKEN

At random points in a run (first after about 40 seconds, then every 55–80 seconds), a siren sounds and a smoking, sparking soft-serve machine drops onto the road.

- It violently sprays melted ice cream ("BRAIN FREEZE.") and loose bolts ("BONK.") at Patty. Hits count toward the complaint meter, and four cost a hat.
- The machine is bolted down, so shooting it does nothing. **Shoot the glowing red UNPLUG switch** on its side. You get +150 points and +10 Gold, and "SERVICE RESUMES IN 6–8 BUSINESS DAYS."
- If you leave it alone for 16 seconds, it gives up and explodes, with no reward.

### The drive-thru speaker gamble

After every boss wave, a crackling drive-thru speaker asks: *"Would you like to Supersize your next wave?"* The action freezes while you decide.

- **YES:** until the next boss wave there are twice as many burgers, they move faster, and they pay **3× Greasy Gold**.
- **NO:** *sigh* "Suit yourself." Six offended, red-faced salads patrol in front of you to block your shots. Don't shoot them.

### The death receipt

Game over prints a crumpled fast-food receipt down from a slot. It itemizes your run (kills, ranch to the face, customers shot, the FATAL line), then "TOTAL: YOU ARE COOKED" and "Served by: Alvie the Cat", with a barcode at the bottom. Tap **SHARE** to send it as an image.

<p align="center"><img src="docs/receipt_mockup.png" width="260" alt="Death receipt mockup"></p>

### CLOGGED! SHAKE THE BOTTLE!

The **Ketchup Cannon** and **Mustard Repeater** have no reload button. Instead, they clog. The cannon clogs every 18–30 shots and the repeater every 30–48. Runs get 6 seconds of grace before the first clog.

- A giant blinking red **"CLOGGED! SHAKE THE BOTTLE!"** banner pops up. Firing only gets you a sad, dry *pffft*.
- **Physically shake your iPhone.** The game reads Apple's built-in motion sensor through CoreMotion. Each hard shake plays a wet *pffft-splat*, buzzes the phone and fills the meter: `SHAKE ●●●○○○`.
- Six good shakes gives **"UNCLOGGED!"** and condiment explodes across the whole screen.
- Taps help a little (a quarter of a shake each), so nobody gets permanently stuck. On the iPhone simulator, which has no motion sensor, taps count fully ("TAP LIKE YOU MEAN IT!").
- Reading the shake sensor needs no permission pop-up.
- The Rusty Six-Shooter and Golden Spatula never clog.

### Weapon shop

| Weapon | Cost | Effect |
|---|---|---|
| Rusty Six-Shooter | Free | Small ketchup splats |
| The Ketchup Cannon | 50 | Huge red splatters, heavy shot, deeper boom |
| Mustard Repeater | 120 | Yellow splatter, fastest fire rate |
| The Golden Spatula | 250 | Burgers go flying off-screen with a metallic CLANG and massive knockback |

---

## App Store notes

- **App Privacy:** the app collects nothing, so in App Store Connect choose **"Data Not Collected"**.
- **Export compliance:** the app uses no encryption. You can add `ITSAppUsesNonExemptEncryption` = `NO` to the Info tab to skip the question on every upload.
- **App icon:** add a 1024 × 1024 PNG to `Assets.xcassets ▸ AppIcon`.
- Build and archive with Xcode 26 / the iOS 26 SDK (*Product ▸ Archive*). Everything is native, so there's no wrapper for review to flag.
