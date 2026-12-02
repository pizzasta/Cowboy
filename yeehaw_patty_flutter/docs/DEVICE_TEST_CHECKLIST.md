# Real-phone test (about 15 minutes per phone)

Do this on **one iPhone and one Android phone**, ideally including an older or cheaper one: that's where frame drops show up.

## Install a test build with the performance overlay

```bash
cd yeehaw_patty_flutter
flutter run --release --dart-define=YP_PERF=true
```

A bar at the bottom shows FPS, the average and worst frame time, and object counts. Green is smooth (worst ≤ 20 ms), yellow is acceptable, and red (> 33 ms) is a visible hitch. Store builds never show this bar.

## The checklist

Tick each one. If something feels off, note the wave and what was on screen.

**Feel**
- [ ] Taps register instantly, including fast double-taps. No missed shots.
- [ ] Haptics: a light tap on shots, a thud on hits, a strong buzz on the kill-cam. Not annoying.
- [ ] **Shake to unclog:** 5 firm shakes clear it. It shouldn't trigger while just walking around holding the phone.
- [ ] No-Shake Mode (Settings): 4 taps clear it instead.
- [ ] Ranch on the lens: wiping with your thumb clears it smoothly, and wiping never fires a shot.

**Look**
- [ ] Nothing is hidden behind the notch, the Dynamic Island or the home bar (score, hats, pause button, buttons).
- [ ] Text is readable at arm's length: banners, Alvie's bubbles, the receipt.
- [ ] The kill-cam zoom (finish a boss) looks smooth, not stuttery.

**Sound**
- [ ] Music plays and changes: menu → main theme → boss → back.
- [ ] Sound effects aren't too loud against the music on phone speakers. Try headphones too.
- [ ] The phone's silent switch / volume behaves as expected.

**Interruptions**
- [ ] Switch apps mid-wave and come back: the game is paused, the music is paused, nothing was lost.
- [ ] Receive a call or notification mid-wave: same result.
- [ ] Lock the screen and unlock it: same result.

**Performance (watch the overlay)**
- [ ] Wave 7+ with ranch, ice cream and a boss on screen stays green or yellow.
- [ ] Fever Dream stays green or yellow.
- [ ] After 10 minutes the phone isn't uncomfortably hot, and FPS hasn't dropped.

**Sharing**
- [ ] Death receipt → SHARE RECEIPT opens the share sheet with the image.
- [ ] After a boss kill: SHARE KILL-CAM shares the snapshot.
- [ ] The image looks right in Messages / TikTok / Instagram.

**Money and saves**
- [ ] Buy a weapon, close the app fully, reopen: still owned, gold correct.
- [ ] Settings → Reset All Progress asks twice and really resets.

## Faster tests

Jump straight to any scene with demo mode, e.g. `--dart-define=YP_DEMO=wave8` or `YP_DEMO=linda` (the full list is in the README).
