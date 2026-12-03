# Yeehaw Patty 1.0.0 (build 1): testing report

**Date:** December 3, 2026
**Branch:** `ccr-41822538-qi9ysb` (pull request #12 into `main`)

This report keeps what was verified separate from what could not be verified here. Nothing in the "not verified" list should be assumed to work until you have checked it yourself.

## 1. Results

| Check | How | Result |
|---|---|---|
| Static analysis | `flutter analyze` (Flutter 3.50, `flutter_lints` 6) | **No issues** |
| Full test suite | `flutter test`: 177 tests in 25 files, with no tests skipped or excluded | **177 / 177 pass** (exit 0), locally and in CI ("Stability and web checks") |
| Night Shift at 30 FPS | `qa_stress_test.dart`, "long Night Shift session at 30 FPS stays bounded". Also covers 60 and 120 FPS. | **Pass.** It was only ever excluded on ChatGPT's web branch, and that exclusion has been removed. |
| Android release bundle | CI `release-builds.yml` → `flutter build appbundle --release` | **Built:** `app-release.aab`, 84.6 MB. Debug-signed, because the upload-key secrets aren't set yet (see the checklist). |
| iOS release archive | CI on macOS 26 with Xcode 26.6 / **iOS SDK 26.5** → `flutter build ipa --release --no-codesign` | **Built:** `Runner.xcarchive`, 194 MB, unsigned. Bundle `com.yeehawpatty.game`, version 1.0.0 (1), MinimumOSVersion 16.0, DTSDKName iphoneos26.5. `PrivacyInfo.xcprivacy` is present. |
| Android debug APK and iOS simulator build | CI "Yeehaw Patty validation" | **Pass** |
| Web build | CI and local `flutter build web --release` | **Pass** |
| Artwork budget | `tools/audit_assets.py` (CI "Artwork size audit") | **Pass:** 22.0 MB on disk, about 110 MB estimated RGBA |
| No test switches in store builds | The CI `guard` job fails if a store build passes `--dart-define` | **Pass** |

## 2. What the automated suite covers

Every test drives the real game class through its real input path (taps go through `pointerDown` / `pointerUp`). None of them stub out game rules.

- **Waves and bosses:** a full campaign at 60 FPS (Waves 1–10, each boss, the victory screen, no crash). The Wave 3–7 rhythms. Night Shift soaks at 30, 60 and 120 FPS, with memory and target counts kept bounded.
- **Endings:**
  - All four (Justice Was Served, Healthy Choices, Alvie Takes Over, Flawless Order) are reachable from the rules.
  - Each one is remembered once and survives a reload.
  - The traitor ending (three salads) is covered.
- **Unlockables:**
  - Weapons can be bought, equipped and persisted. A player without enough gold can't buy one.
  - A broken saved weapon falls back to the starter.
  - Hats, outfits and badges unlock once and persist.
- **Encounters:**
  - Linda:
    - her Wave 1 corner cameo;
    - the walk, hitches and mutters;
    - the secret unlocked after ten taps;
    - she waits out boss fights;
    - the Missing Ranch file after the first ranch wipe.
  - The UFO lifts Linda completely and flies off, at most once per run. It moves the same at 30, 60 and 120 FPS.
  - Three tiny aliens fall out afterwards, walk off in single file (the last one trips and runs to catch up) and leave. They are harmless: no lives lost, nothing to shoot. Alvie says "Well, there goes accounting." Linda comes back wearing an antenna.
  - The customer and the salad hazards.
  - The weapon perks (mustard slow, spatula knock-down, ketchup stagger).
- **Saves:**
  - Garbage in every save key never crashes boot or a run.
  - Old saves migrate without losing anything, including saves from before the rebalance.
  - Reset keeps the settings.
- **Settings:**
  - Music, sound effects, voices and haptics are separate and saved.
  - The OS Reduce Motion setting is the default until the player chooses.
  - Screen Shake and Reduced Motion control the ending shake.
- **Intro:** a fresh install plays the three pickle-intro cards in order, then the title. Replay Lore replays them.
- **UI fit:** every menu fits on 320×568, 360×640, 375×812 and 430×932 screens.
- **Offline:**
  - The app has no networking code.
  - The Android release manifest gets no `INTERNET` permission; the CI release job prints the shipped permissions.
  - Every test runs without a network.

## 3. Balance (simulated)

The bot harness `test/balance/balance_sim.dart` plays complete runs at beginner, average and skilled levels for each weapon. `docs/AUDIT_REPORT.md` §9 has the weapon and economy tables, and §10 has the wave-by-wave difficulty curve.

**Difficulty curve (§10):**
- Each wave is a small, even step harder than the last.
- New enemies arrive one wave at a time, and specials never stack.
- The pink Fever Dream is calmer.
- Busy backdrops are dimmed behind the action.

Average player, free gun:

| Measure | Before | After |
|---|---|---|
| Mean wave reached | 6.1 | 7.8 |
| Reach Wave 7 | 30% | 77% |
| Clear Wave 10 | 0% | 5% |

`test/difficulty_curve_test.dart` guards it:
- even steps;
- rhythm peaks capped;
- one new enemy per wave;
- one special at a time;
- a gentle opening to every wave;
- Linda, the UFO and the aliens leave difficulty alone.

**Web, checked separately:** the real web build was played in headless Chromium by the game's own human-like bot (average skill, 3 tabs). The headless simulation averages 7.8 waves at this skill.

| Web pass | Runs | Waves reached |
|---|---|---|
| 3x speed, before the Wave 7 tweak | 9 | 7, 7, 7, 7, 7, 9, 7, 6, 6 |
| Old build (before the rebalance), 2x speed | 24 | mean 5.7 (3–8) |
| New build, 2x speed | 20 | mean 7.1 (5–10): 7, 8, 9, 6, 7, 6, 5, 9, 8, 5, 7, 6, 10, 6, 9, 8, 6, 8, 5, 7 |

Wider desktop windows now get the phone-shaped playfield. The web bot gains about 1.4 waves from the rebalance, in line with the headless simulation (6.1 → 7.8).

**Native mobile difficulty could not be tested here** (no devices). The game logic is the same code on every platform. What differs on a phone is touch latency and frame pacing; see section 5.

In short:

- **Wave 1 deaths:** beginners rarely die there.
- **Rough-patch assist:** it kicks in after three early deaths and switches off once the player reaches Wave 7.
- **Economy:**
  - The first weapon purchase comes after about two or three runs.
  - The Golden Spatula takes several sessions.
  - No currency can be bought.

## 4. Browser checks (Playwright, phone viewport 390×844, touch)

Run against a local release web build of the playtest branch:
- Intro, then the title, with no page errors.
- Touch taps and mouse clicks both shoot.
- The tutorial runs, then Wave 1.
- A run ends in a Death Receipt, and RIDE AGAIN works.
- The weapon shop opens with all four weapons. The Six-Shooter now has artwork in place of the 🤠 emoji placeholder.
- Progress (`highScore`, `greasyGold`, `runsCompleted`, `hasSeenIntro`) is in browser local storage and survives a reload.

## 5. Not verified, and why

| Item | Why it couldn't be verified | How to verify |
|---|---|---|
| Play on a real iPhone and a real Android phone | No physical devices here; CI builds only. | TestFlight and a Play internal test, using the checklist below. |
| Shake to unclog, haptics, the battery buff | These need real sensors. Tests cover the logic and the tap fallback, not the hardware. | Shake a real phone with No-Shake Mode off; feel the haptics. |
| Audio interruptions (calls, Siri, other apps' music, silent switch) | The audio session is set to ambient on iOS, and Android ignores audio focus, but nothing was checked on hardware. | Start a call mid-run, and play Spotify alongside. |
| Notch, Dynamic Island and gesture-bar insets | Tested only at simulated sizes. | Look at the HUD and the bottom buttons on an iPhone 15–17 and a gesture-nav Android phone. |
| Frame rate on low-end hardware | Simulated frame-rate tests only. | Play Night Shift on an older Android phone (3–4 GB RAM). |
| Difficulty on a real phone | The curve is measured by bots (headless, and in a desktop browser). Real thumbs, touch latency and screen glare can't be simulated. | Play Waves 1–10 on an iPhone and an Android phone. Note the wave you die on and why. Expect Waves 1–4 to be comfortable and Waves 9–10 to be a real fight. |
| Signed upload acceptance (App Store Connect processing, the Play Console's checks) | Needs your Apple and Google accounts and signing keys. | Upload, following the README. |
| App Review and Play policy review | Only Apple and Google can decide. | Submit. |
| **Voice acting, including Alvie's male voice** | No recorded voice files exist. The seven Alvie voice slots and the volume channel are wired up, but nothing plays until real recordings are added. No voice was synthesized or faked. Everything else has full audio: music, sound effects and the cat sounds. | Record the lines in `docs/VOICE_RECORDING.md` (Alvie's table is marked male voice) and add them to `assets/audio/` as `vo_alvie_*` (`.wav`, `.mp3`, `.m4a`, `.ogg` or `.aac`). |

## 6. Verdict

- **Code, tests and both store builds:** they pass. This is a release candidate.
- **Not yet ready to submit to the stores.** The owner items in `docs/RELEASE_CHECKLIST.md` come first:
  - signing;
  - store accounts and records;
  - a hosted privacy policy;
  - a test on a real device.
- Voice acting is optional for release. The game is complete without it.
