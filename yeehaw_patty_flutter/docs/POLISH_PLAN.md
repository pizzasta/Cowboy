# Polish plan: from the full-game review

> **Note (December 2026):** this is a historical record. Since it was written, shake-to-unclog became tap-to-unclog (No-Shake Mode is gone) and the ice cream machine left normal play.

The review found four gaps. This is how each one is handled. Items that need a real person (recording voices, holding a phone) are set up so the remaining work takes minutes.

## 1. Voice lines (biggest gap for TikTok)

**Problem:** the four voice lines are silent. Machine voices would sound flat, and real voices are what make clips shareable.

**Plan:**
- [x] A recording kit (`docs/VOICE_RECORDING.md`): every line with delivery directions and one-take tips for a phone.
- [x] `tool/audio/process_voice.py` turns raw phone recordings into game-ready files: it trims silence, removes rumble, levels the volume and adds a light character effect (Patty: bright and punchy; Karen: a slightly harsh "mid-rant" edge). One command, any format.
- [x] More voice moments, so one recording session covers the moments people clip: a boss-kill line, game over, a salad groan and Linda's "That is classified." Each one is optional and silent until its file exists.

## 2. Real-phone testing

**Problem:** shake-to-unclog, haptics and frame rate can only be judged on a device.

**Plan:**
- [x] `docs/DEVICE_TEST_CHECKLIST.md`: a 15-minute pass on one iPhone and one Android phone, with exactly what to try and what "good" looks like.
- [x] A performance overlay (FPS and worst frame time) for test builds: `flutter run --dart-define=YP_PERF=true`. Never shown in store builds.

## 3. Difficulty (is it fair?)

**Problem:** the earlier soak bot was invincible and perfectly accurate, so it can't judge difficulty.

**Plan:**
- [x] A human-like bot (`YP_DEMO=humanbot`) with realistic reaction time (≈0.3 s), 85% accuracy, the occasional greedy salad tap, a 1.5 s shake delay, no invincibility and no cheats.
- [x] Run it many times, record where it dies, and compare with the intended curve: most players should reach Waves 3–5 on a first run, and Wave 10 should take practice.
- [x] Adjust the tuning only where the data shows a spike.

## 4. TikTok-native sharing

**Problem:** the best moment (the boss kill-cam) isn't easy to share.

**Plan:**
- [x] **Kill-cam snapshot:** the frame at the boss kill is captured automatically as a branded image (YEEHAW PATTY tag, wave and score), with a **SHARE KILL-CAM** button on the death receipt and the victory screen. It uses the existing share sheet: no new permissions.
- [ ] **Video replay (phase 2, not built):** real screen recording needs native ReplayKit (iOS) and MediaProjection (Android) code plus a recording-permission prompt. Recommended after launch, once the game is proven. Players can already use the phone's built-in screen recorder.

## 5. Final audits

- [x] Performance: frame times during heavy chaos in the soak run.
- [x] Code health: analyzer, dead code left over from the merge, test coverage.
- [x] Assets: every image and sound is used, sizes are sensible, nothing missing.
- [x] Accessibility: Reduced Flashing coverage, No-Shake Mode, tap targets, text size.
- [x] Store compliance: permissions, privacy policy accuracy, age rating, no gambling-like mechanics with real money.
- [x] Saves: new keys migrate cleanly; Reset All Progress covers new data.

Results are in `docs/AUDIT_REPORT.md`.
