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

**What changed.** Burgers used to finish their run on Patty's chest, so a thumb coming up from below covered her face.

- **Above her hat: ruled out.** The desert's horizon sits right at her hat line (y 585 vs 587 on a 390 × 844 screen), so arriving above the hat would erase the road.
- **Beside her: done.** Burgers now finish their run beside her, 26–36% of the screen width off center. Mini sliders land at her sides too. The arrival height and timing are unchanged, so reaction time is the same.

- **Yes:** done.
- **No:** say where your thumb was when it happened.

## 3. After High Noon, did the screen feel quiet, or did a banner talk?

Get an 8-hit streak and watch the five seconds after it ends.

**By design:**
- High Noon has no banner, just the whistle, the slow-down, the letterbox and a small caption in the bar.
- Nothing non-essential talks during it or for 1.5 seconds after: no queued banners and no Alvie lines.
- Only things you cause still show, like a hit or a salad.

- **Quiet:** done.
- **A banner talked:** say which one.

## Before submitting to the stores (separate from the three questions)

These can't be checked in a browser, so tick them on the phone once:
- [ ] **Notch / Dynamic Island / punch-hole:** the HUD, the pause button and the menu clear it.
- [ ] **Small phone (iPhone SE size):** the death receipt's buttons all fit.
- [ ] **Backgrounding:** send the app home mid-run, then return. The run pauses, and the music comes back on the right track.
- [ ] **Shake to unclog:** it works, and No-Shake Mode taps work too.
- [ ] **Haptics:** you can feel them, and they aren't annoying.
