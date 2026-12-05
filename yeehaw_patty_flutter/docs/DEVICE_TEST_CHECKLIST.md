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
- [ ] **Tap to unclog:** four quick taps clear a clog; a fast clear earns Certified Ketchup Shaker.
- [ ] **Haptics:** you can feel them, and they aren't annoying.

## Performance on real phones

The browser numbers in `AUDIT_REPORT.md` and `ENHANCEMENT_PASS.md` come from software rendering in a container. They show whether a change costs frames. They can't tell whether a phone holds 60 fps. This pass answers that.

**Phones.** Use at least one of each tier you have:

| Tier | Example | Expected |
|---|---|---|
| Low-end Android | 3–4 GB RAM, 2019–2021 budget chip (Galaxy A10–A20 class) | 50 fps or more; the game may drop to `Q1` |
| Mid-range | Pixel 6a, iPhone 11 class | 58–60 fps, stays at `Q2` |
| High-end / 120 Hz | iPhone 13 Pro or later, recent flagships | steady; motion looks the same as at 60 |

**Build** with the frame meter. It isn't in store builds; the release workflow's guard job checks that.

```bash
flutter run --profile --dart-define=YP_PERF=true
```

Use `--profile`, not `--release`, if you want Flutter DevTools as well (memory, raster thread). The meter on its own works in either.

The meter sits at the bottom left: `FPS  avg ms  worst ms  obj targets/debris/popups  Q<tier>`.
- Green: the worst frame in the last half-second was under 20 ms.
- Yellow: 20–33 ms.
- Red: over 33 ms, which is a visible hitch.
- `Q2` is full effects. The game steps down to `Q1` / `Q0` by itself after two 2-second windows under 45 fps, and back up after five at 57 or more.

**Scenes.** Play each for a minute. The heavy ones can also be opened directly with `--dart-define=YP_DEMO=<scene>`.

| Scene | Why it's heavy | `YP_DEMO=` |
|---|---|---|
| Wave 5, gas station | ambience, traffic, neon | `wave5` |
| After Hours (fair at night) | light wash, glow items, many light pools | `after_hours` |
| Wave 9, busy (bot plays) | most targets, debris, rapid fire | `play9` |
| Fever Dream | full-screen border, particles | `fever` |
| UFO over the fair | beam, aliens, Linda | `ufo` |
| Ice cream machine (QA only, not in play) | particle spray | `machine` |

**Pass if:**
- [ ] the average stays within 2 fps of the display's rate on mid-range and up (58+ at 60 Hz);
- [ ] red "worst" readings are rare, about once a minute at most, and never during a boss;
- [ ] a low-end phone settles at `Q1` or better and stays at 45 fps or more;
- [ ] **10-minute soak:** play straight through. FPS at minute 10 is within 10% of minute 1 (no thermal throttling spiral), and the phone isn't too hot to hold;
- [ ] **Memory** (DevTools → Memory, profile build): no steady climb across three full runs; it should go back down after each death screen;
- [ ] **Battery:** roughly 10% or less over 20 minutes at medium brightness on a mid-range phone.

**Write down:**
- the phone, OS and refresh rate;
- the average and worst readings and the Q tier for each scene;
- anything that hitched, and when.

Send the numbers back, and any scene that misses gets profiled.

## Photosensitivity spot check (optional)

`docs/PHOTOSENSITIVITY.md` measured every scene in a browser. To check a real screen:
1. Screen-record a Fever Dream and an After Hours wave with heavy fire.
2. Extract the frames: `ffmpeg -i rec.mp4 -vf fps=60 f_%05d.jpg`.
3. Rename them to `<ms>.jpg`.
4. Run `python3 tool/qa/flash_check.py <dir>`. It should print PASS.
