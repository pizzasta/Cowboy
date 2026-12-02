# Yeehaw Patty
### Cowgirl vs. Cheeseburger

A deadpan quick-draw arcade game: gritty Western meets a glossy fast-food commercial. Tap the burgers. Never the salad. Never the customer.

## The shipping version: Flutter

**[`yeehaw_patty_flutter/`](yeehaw_patty_flutter/README.md) is the official game.** One Flutter + Flame codebase builds for the **App Store and Google Play** (and the web, for testing). Build, test and store instructions are in its README.

```bash
cd yeehaw_patty_flutter
flutter pub get
flutter analyze && flutter test
flutter run --release
```

Supporting documents:
- [`docs/DEVICE_TEST_CHECKLIST.md`](yeehaw_patty_flutter/docs/DEVICE_TEST_CHECKLIST.md): the three-question phone pass before release.
- [`docs/AUDIT_REPORT.md`](yeehaw_patty_flutter/docs/AUDIT_REPORT.md): performance, accessibility, store compliance and saves.
- [`ART_NEEDED.md`](yeehaw_patty_flutter/ART_NEEDED.md): remaining art, including the frames and layers that unlock more animation.
- [`docs/VOICE_RECORDING.md`](yeehaw_patty_flutter/docs/VOICE_RECORDING.md): the six voice lines to record.
- [`store/`](yeehaw_patty_flutter/store): store listing text, screenshots and the privacy policy.

**CI** (`.github/workflows/`) runs automatically on every pull request. On push, `game-validation` runs for `main`, `stability-polish` and the integration branch (`ccr-41822538-qi9ysb`). `stability-checks` and `asset-audit` run on pushes to `main`. Pushes to any other branch aren't built until they have a pull request.

| Workflow | What it checks |
|---|---|
| `game-validation` | `flutter analyze`, the full test suite, an Android debug APK and an iOS simulator build |
| `stability-checks` | analyze, tests and a web release build |
| `asset-audit` | images and audio (only when `assets/` changes) |
| `web-build` | the playable web version (on `main` only, see below) |

**Play it in a browser.** There are two hosting options. Both are separate from the store builds and never touch the Android or iOS projects, signing or store settings.

- **GitHub Pages:** every push to `main` publishes a test build at **https://pizzasta.github.io/Cowboy/**. It's also attached to each run as a downloadable `yeehaw-patty-web` artifact. You can start it by hand too: Actions → *Yeehaw Patty web build* → Run workflow.
- **Vercel:** import the repository in Vercel and set **Root Directory** to `yeehaw_patty_flutter`. Its `vercel.json` installs Flutter and runs `flutter build web --release`.

> **One-time setup for the live page:** in the repository, open **Settings → Pages** and set **Source** to **GitHub Actions**. Until then, use the `yeehaw-patty-web` artifact from the run. It's built for the `/Cowboy/` address, so:
>
> ```bash
> mkdir -p web-test/Cowboy && unzip yeehaw-patty-web.zip -d web-test/Cowboy
> cd web-test && python3 -m http.server 8000
> # open http://localhost:8000/Cowboy/
> ```

## Legacy prototype: Swift

`YeehawPatty/` and `YeehawPatty.xcodeproj` hold the original native Swift / SwiftUI / SpriteKit prototype. It's kept for reference only: it isn't maintained, doesn't have the Flutter edition's content or fixes, and isn't what ships. `APP_STORE_KIT.md` and `GAMEPLAY_REVISIONS.md` describe that prototype.
