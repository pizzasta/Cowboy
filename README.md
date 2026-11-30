# Yeehaw Patty
### Cowgirl vs. Cheeseburger

A deadpan, hyper-realistic quick-draw arcade game for iPhone. Think gritty Western meets a glossy fast-food commercial.

- Native **Swift + SwiftUI + SpriteKit**. Portrait only, one-handed thumb play.
- **No third-party packages, no SDKs, no servers.** Works fully offline. Saves to `UserDefaults`.
- Playable right away with drawn placeholder art. Drop in photorealistic PNGs to get the full joke.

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
| `YeehawPatty/SpriteAssets.swift` | The asset-ready sprite system. It uses your PNG if one is there, and draws a placeholder if not. |

---

## Build checklist (Xcode 26, iOS 26 SDK)

1. **Create the project.** Xcode → *File ▸ New ▸ Project…* → **iOS ▸ App** → Next.
   - Product Name: `YeehawPatty`
   - Interface: **SwiftUI**, Language: **Swift**, Testing System / Storage: **None**
2. **Remove the template files.** In the Project navigator, delete `ContentView.swift` and the generated `YeehawPattyApp.swift` (choose *Move to Trash*).
3. **Add the game files.** Drag all 7 `.swift` files from this repo's `YeehawPatty/` folder into the `YeehawPatty` group in Xcode. When asked, choose to **copy** the files (*Copy files to destination*) and make sure the **YeehawPatty** target is checked.
4. **Target settings** (click the blue project icon ▸ *YeehawPatty* target ▸ **General**):
   - **Minimum Deployments:** iOS **16.0**
   - **Supported Destinations:** keep **iPhone**. Remove iPad and Mac (Designed for iPad) so the portrait lock is honored.
   - **Device Orientation:** check **Portrait** only.
   - **Status Bar Style:** tick *Hide during application launch* (optional).
   - Under the **Info** tab, add `Requires full screen` (`UIRequiresFullScreen`) = `YES`.
5. **Run it.** Pick an iPhone simulator or your phone and press ⌘R. You should land on the main menu with placeholder art. Tap **DRAW!**
6. **Add your art** (optional, any time). See below.
7. **Add your sounds** (optional, any time). See below.

> **If you see Swift 6 concurrency errors:** new Xcode 26 projects default to *Main Actor* isolation, which this code is written for. If your project is set differently, go to *Build Settings*, search "Default Actor Isolation" and set it to **MainActor**.

---

## Making it look unhinged: the art

Each visual checks `Assets.xcassets` for an image with the **exact** name below. If it finds one, it uses it. Otherwise it draws a placeholder. You don't need to change any code.

**How to add one:** make a transparent PNG, name it exactly as listed (e.g. `burger_classic.png`), and drag it into **Assets.xcassets** in Xcode. Xcode names the image set after the file. Rebuild.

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

**Lining up your art.** Two values at the top of `GameScene.swift` → `enum Tuning` control this:
- `horizonFromTop`: where the road meets the horizon in `bg_desert_sunset`, from 0 (top) to 1 (bottom). Default `0.42`.
- `muzzleOffset`: where the revolver tip is in `cowgirl_shoot`. `x` is measured from the center (+ is right). `y` is measured from her feet (0) to the top of her hat (1). Default `(0.36, 0.885)`.

**Art tips:** Generate dramatic, studio-lit, hyper-realistic images. Have the cowgirl stare straight ahead like a movie poster, and make the burgers glossy like a commercial. Remove the backgrounds (Canva works), then export as PNG.

---

## Sound hooks

Add any of these to the project, dragged in with the target checked. You can use `.wav`, `.mp3`, `.m4a`, `.caf` or `.aif`. Missing files are silently skipped.

| File name | When it plays |
|---|---|
| `sfx_revolver` | Every shot. The Ketchup Cannon plays it pitched down and the Mustard Repeater plays it pitched up. |
| `sfx_burger_splat` | Burger hits and explosions |
| `sfx_salad_fail` | You shot the salad |
| `sfx_high_noon_whistle` | HIGH NOON begins |
| `sfx_spatula_clang` | Every swing of the Golden Spatula |
| `bgm_western_loop` | Background music, looped |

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
- **Lives:** 3 tiny cowboy hats. You lose one when a burger reaches you or when you shoot a salad.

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
