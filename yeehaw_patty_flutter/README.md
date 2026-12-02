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

You need the [Flutter SDK](https://docs.flutter.dev/get-started/install) (3.50 or newer). For iOS you also need a Mac with Xcode 26; for Android, Android Studio.

```bash
cd yeehaw_patty_flutter
flutter pub get
flutter run            # pick an iPhone simulator, Android emulator or a plugged-in phone
flutter test           # 94 tests: endings (Healthy Choices played through), saves, economy, taps, sounds, animation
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
| `lib/game/yeehaw_game.dart` | The game: the state machine, waves, bosses, tutorial, hazards, encounters and endings. |
| `lib/game/save_manager.dart` | Non-destructive, type-safe saves. |
| `lib/game/sound_manager.dart` | Synthesized music, sound effects and voice hooks. |
| `lib/ui/` | Title, settings, shop, stats, death receipt and ending overlays. |

## Store kit: `store/`

- `app_icon_1024.png`: Patty's app icon.
- `feature_graphic_1024x500.png`: the Google Play banner.
- `screenshots/ios/` and `screenshots/android/`: ready-to-review in-game screenshots.
- `listing.md`: app name, subtitle, short and full description.
- `privacy-policy.html`: public privacy-policy page source.

## App Store / Google Play notes

- **Privacy:** declare **Data Not Collected** (App Store) and **No data collected** (Play Data safety). Everything stays on the device.
- **Fonts:** Rye, Special Elite and Courier Prime are bundled under permissive licenses.
- **Content rating:** cartoon violence against food.
