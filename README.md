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

CI (`.github/workflows/`) runs `flutter analyze`, the test suite, an Android debug APK build and an iOS simulator build on every push.

## Legacy prototype: Swift

`YeehawPatty/` and `YeehawPatty.xcodeproj` hold the original native Swift / SwiftUI / SpriteKit prototype. It's kept for reference only: it isn't maintained, doesn't have the Flutter edition's content or fixes, and isn't what ships. `APP_STORE_KIT.md` and `GAMEPLAY_REVISIONS.md` describe that prototype.
