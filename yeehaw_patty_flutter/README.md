# Yeehaw Patty: Flutter + Flame edition
### Cowgirl vs. Cheeseburger, one codebase for the App Store and Google Play

<p align="center">
  <img src="docs/title.png" width="200" alt="Drive-Thru Menu title screen">
  <img src="docs/fever_dream.png" width="200" alt="FEVER-DREAM mode">
  <img src="docs/receipt.png" width="200" alt="Death Receipt">
</p>

These are real screenshots of this code running, captured from the web build.

- **Flutter 3.50 + Flame 1.38**, in Dart.
- **Packages:** `sensors_plus` for shaking, `shared_preferences` for saves, `audioplayers` for sound, `share_plus` for the Death Receipt share sheet, `battery_plus` for the Low Battery Outlaw buff, and more.
- **Fully offline:** no servers, no ads, no tracking.
- **Portrait only**, for one-handed thumb play.

## GitHub Pages setup

The web build is deployed with the repository's GitHub Actions workflow. GitHub Pages is not blocked by this setup: it requires one manual flip in **Settings → Pages**, where **Source** must be set to **GitHub Actions**.

After that is selected, the workflow can publish the game at `https://pizzasta.github.io/Cowboy/`.

## Run it locally

You need the [Flutter SDK](https://docs.flutter.dev/get-started/install) (3.50 or newer). For iOS you also need a Mac with Xcode 26; for Android, Android Studio. Store builds are produced by CI (see below), so neither is required to ship.

```bash
cd yeehaw_patty_flutter
flutter pub get
flutter run            # pick an iPhone simulator, Android emulator or a plugged-in phone
flutter test           # the full suite: waves, bosses, endings, saves, economy, Linda/UFO, audio, 30-FPS stability
```

**Tip:** shaking only works on a real phone. Simulators, emulators and the web build automatically fall back to "TAP THE GUN 4 TIMES".

## Release builds and store submission

Store builds come from GitHub Actions (`.github/workflows/release-builds.yml`), so they're built from exactly the source on GitHub. It runs on every push to `main` and on pull requests. You can also start it by hand from **Actions → Release builds → Run workflow**.

| Job | Runner | Produces (Actions → run → *Artifacts*) |
|---|---|---|
| `guard` | Ubuntu | Fails if a store build passes any `--dart-define`, so demo, QA and playtest switches can't ship. |
| `android` | Ubuntu, JDK 17 | `yeehaw-patty-release-aab`: a signed release App Bundle. Without the signing secrets it's named `…-DEBUG-SIGNED-not-for-upload` instead. |
| `ios` | macOS 26, Xcode 26 / iOS 26 SDK | `yeehaw-patty-ios-xcarchive-unsigned`: a release `.xcarchive`, which you sign in Xcode. |

### Fixed identifiers (decide before the first upload; they can never change afterwards)

| | Value | Where |
|---|---|---|
| iOS bundle ID | `com.yeehawpatty.game` | `ios/Runner.xcodeproj` (PRODUCT_BUNDLE_IDENTIFIER) |
| Android application ID | `com.yeehawpatty.game` | `android/app/build.gradle.kts` |
| Version | `1.0.0+1` (name+build) | `pubspec.yaml` `version:`. Bump the `+N` build number for every upload. |

If `com.yeehawpatty.game` is already taken in either store, change both files before uploading, plus the `RunnerTests` bundle ID in the Xcode project.

### Android: Google Play

1. **Create the upload key once**, on your own computer, and back it up somewhere safe. If you lose it, you have to ask Google to reset the key.
   ```bash
   keytool -genkey -v -keystore yeehaw-upload.jks -keyalg RSA -keysize 2048 \
     -validity 10000 -alias upload
   base64 -i yeehaw-upload.jks | tr -d '\n' > yeehaw-upload.b64   # macOS; on Linux: base64 -w0
   ```
2. **Add four repository secrets** under **GitHub → Settings → Secrets and variables → Actions**:

   | Secret | Value |
   |---|---|
   | `ANDROID_UPLOAD_KEYSTORE_BASE64` | the contents of `yeehaw-upload.b64` |
   | `ANDROID_UPLOAD_STORE_PASSWORD` | the keystore password |
   | `ANDROID_UPLOAD_KEY_ALIAS` | `upload` |
   | `ANDROID_UPLOAD_KEY_PASSWORD` | the key password (the same as the store password unless you chose otherwise) |

   The workflow writes the key only for the length of the build, then deletes it. With the secrets set, `build.gradle.kts` refuses to fall back to debug keys (`YP_REQUIRE_RELEASE_SIGNING`).
3. **Run the release-builds workflow.** Download the `yeehaw-patty-release-aab` artifact and unzip it to get `app-release.aab`.
4. **In the Play Console:**
   1. Create the app: name **Yeehaw Patty**, type Game, Free.
   2. Fill in **Store listing**, **Data safety**, **Content rating**, **Target audience**, **Ads** and **App access** from `store/listing.md`.
   3. Add the privacy-policy URL.
   4. Use **Play App Signing** (the default).
   5. Upload `app-release.aab` to **Testing → Internal testing**, add yourself as a tester and install it from the Play Store link.
   6. Once you're happy with it, promote the build to **Production**.
   7. New personal developer accounts must first run a closed test with at least 12 testers for 14 days before Production unlocks.

To build locally instead, put the same values in `android/key.properties` (never commit it; `.gitignore` already excludes it), then run `flutter build appbundle --release`.

Already configured:
- `minSdk 24`, `targetSdk 36` (Android 16);
- an adaptive icon and an Android 12+ splash screen;
- portrait lock;
- the Back button pauses the game instead of quitting;
- no `INTERNET` permission in the release manifest.

### iOS: App Store

1. **In App Store Connect**, under **Apps → +**, create the app: name **Yeehaw Patty**, bundle ID `com.yeehawpatty.game`, SKU of your choice. Register the bundle ID first at developer.apple.com → Identifiers if it isn't listed.
2. **Get the archive:** run the release-builds workflow, download `yeehaw-patty-ios-xcarchive-unsigned`, unzip it and double-click `Runner.xcarchive`. It opens in **Xcode → Organizer**.
   - Or, on your own Mac with Xcode 26:
     ```bash
     cd yeehaw_patty_flutter && flutter pub get && flutter build ipa --release
     ```
     First open `ios/Runner.xcworkspace`, go to **Runner ▸ Signing & Capabilities** and pick your **Team**. That one setting is all the project needs (signing is Automatic).
3. **In Organizer:**
   1. Select the archive and click **Distribute App → App Store Connect → Upload**.
   2. Let Xcode manage signing with your team.
   3. Uploading the CI archive re-signs it with your distribution certificate.
4. **In App Store Connect:**
   1. The build appears under **TestFlight** after processing, which takes about 15–30 minutes.
   2. Install it with the TestFlight app and play it on a real iPhone.
   3. Then fill in the version page (text, keywords and screenshots from `store/`), **App Privacy** ("Data Not Collected"), **Age Rating** and the privacy-policy URL.
   4. Choose the build and **Submit for Review**.

Already configured:
- built with the iOS 26 SDK (Xcode 26), which App Store uploads require;
- minimum iOS 16.0;
- iPhone only;
- portrait, full screen;
- `PrivacyInfo.xcprivacy` (no tracking, no data collected, UserDefaults reason CA92.1);
- `ITSAppUsesNonExemptEncryption = NO`;
- a branded launch screen;
- a Photos *add-only* usage string, used only when the player saves the shared Death Receipt image;
- the audio session is set to "ambient", so the game mixes with the player's music and respects the silent switch.

### Keeping store builds clean

The compile-time switches `YP_DEMO` (screenshots), `YP_PERF` (performance HUD), `YP_HOUR` (clock override) and `YP_LINDA_PLAYTEST` (web playtest only) are all off unless passed with `--dart-define`. The release workflow never passes them, and its `guard` job fails if anyone adds one.

## Web playtest (browser only, not a store build)

The `web-playtest` branch deploys to the Vercel project **yeehaw-patty-playtest** for quick testing on any phone browser. It's the same game as `main`, plus a few browser-only extras:

| Web-only file | Purpose |
|---|---|
| `web/playtest.html` | A menu of jump-to scenes (Linda, the UFO, endings, shop and more) at `/playtest.html`. |
| `vercel.json` (both copies) | Builds with `--dart-define=YP_LINDA_PLAYTEST=true`. That define is what lets `?encounter=<scene>` open a scene. |
| `lib/game/yeehaw_game.dart` | A single six-line hook reading `?encounter=`. It's inert without the define. |
| `.github/workflows/web-playtest.yml` | Analyze, the full test suite and the web build for that branch. |

How the two branches stay in step:
- **main → web-playtest is automatic.** `sync-web-playtest.yml` merges every push to `main` into `web-playtest`, and Vercel redeploys. If the merge conflicts, the workflow fails and says so. Then merge by hand: `git checkout web-playtest && git merge origin/main`.
- **web-playtest → main never happens.** `web-playtest-guard.yml` fails any pull request from `web-playtest` into `main`. Make that check required in **Settings → Branches → main** so it can't be bypassed.
- **Saves:** browser saves live in that browser's local storage, separate from phone saves. Clear site data or use a private tab to start fresh.

## Project layout

| Path | What it does |
|---|---|
| `lib/main.dart` | App entry. Portrait lock, Back-button handling, auto-pause when backgrounded, and wiring for every overlay. |
| `lib/game/yeehaw_game.dart` | The game: the state machine, waves, bosses, tutorial, hazards, encounters and endings. |
| `lib/game/save_manager.dart` | Non-destructive, type-safe saves. |
| `lib/game/sound_manager.dart` | Synthesized music, sound effects and voice hooks. |
| `lib/ui/` | Title, settings, shop, stats, death receipt and ending overlays. |

## Store kit: `store/`

- `app_icon_1024.png`: Patty's app icon.
- `feature_graphic_1024x500.png`: the Google Play banner.
- `screenshots/ios/` and `screenshots/android/`: ready-to-review in-game screenshots.
- `listing.md`: name, subtitle, descriptions, keywords, release notes, privacy label, Data safety and age-rating answers.
- `privacy-policy.html`: public privacy-policy page source.

## App Store / Google Play notes

- **Privacy:** declare **Data Not Collected** (App Store) and **No data collected** (Play Data safety). Everything stays on the device.
- **Fonts:** Rye, Special Elite and Courier Prime are bundled under permissive licenses.
- **Art:** the place paintings (`bg_motel`, `bg_grocery`, `bg_area57`, `bg_corporate`, `bg_mothership`, `bg_mothership_breach`) were supplied by the owner; sources are in `tool/art/src/backdrops/`, decluttered by `tool/art/declutter_backdrops.py`. The Burger Factory is a procedural stand-in. The twist and finale art (`tool/art/twist_art.py`) is composited from those paintings and the game's own sprites with Pillow. Condiment weapon icons come from `tool/art/condiment_icons.py`.
- **Music and ambience:** synthesized by `tool/audio/generate_audio.py` and `tool/audio/make_ambience.sh` (SoX). No samples, nothing to license.
  The main menu theme (`assets/audio/bgm_menu.wav`, "Something's Up at the Drive-Thru") is an original composition made the same way; ownership notes are in `assets/audio/README.txt`.
- **Voices:** Piper with the LibriTTS-R model (CC BY 4.0); see `docs/VOICE_CREDITS.md` for the required credit line.
- **No spoilers:** the store listing and screenshots never show Chapter 10, the Mothership or the Linda twist. Keep it that way.
- **Content rating:** cartoon violence against food.
