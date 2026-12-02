# Phone pass: three questions

One pass, on your own phone, with the sound on. Play a normal run, then answer three questions. Nothing else.

```bash
cd yeehaw_patty_flutter
flutter run --release
```

To check the first-run salad without resetting your progress, run `flutter run --release --dart-define=YP_DEMO=firstsalad`. It's Wave 2 of a first run, and you can't die.

## 1. Does the revolver hit harder than the music?

Fire a few shots over the main theme, then over the menu music.

**Measured here, not on a phone speaker.** In the in-game mix, the loudest 50 ms of a shot is:
- about 12 dB above the music's average;
- 5–9 dB above the music's loudest moments.

The title theme is the closest. The revolver's level was raised for this.

- **Yes:** done.
- **No:** say which music it lost to.

## 2. Can your thumb reach the burgers without covering Patty?

Play one full wave the way you'd actually hold the phone.

**Measured here.** On a 390 × 844 screen:
- Patty fills the bottom center: x 106–284, y 587–804.
- Burgers "arrive" at y ≈ 696, which is her chest.
- Road burgers end their run anywhere from x 78 to 312.

So the last part of every approach happens on top of her, and a thumb coming up from below covers her face. This is the most likely "no".

- **Yes:** done.
- **No:** the fix is one line. Burgers would arrive just above her hat, not at her chest. The runs get shorter on screen but keep the same timing. It's ready to make as soon as you confirm it on the phone.

## 3. After High Noon, did the screen feel quiet, or did a banner talk?

Get an 8-hit streak and watch the five seconds after it ends.

**By design:**
- High Noon has no banner, just the whistle, the slow-down, the letterbox and a small caption in the bar.
- Nothing non-essential talks during it or for 1.5 seconds after: no queued banners and no Alvie lines.
- Only things you cause still show, like a hit or a salad.

- **Quiet:** done.
- **A banner talked:** say which one.
