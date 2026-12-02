# Final audit report

Final pass after the environment, artwork and rare-encounter integration. Each section covers what was checked, what was found and what changed.

## 1. Performance

**Checked:**
- the soak demo (`YP_DEMO=soak`, invincible, every wave back to back);
- the human-like bot runs;
- the `YP_PERF=true` overlay (FPS and worst frame time).

**Findings:**
- Particle and stain lists are capped (debris 200, ketchup stains 30), so heavy chaos can't grow memory or draw cost without limit.
- Props, the UFO and the vending machine are each one sprite plus a few primitives. The UFO beam is a single gradient.
- The kill-cam snapshot is captured once per boss kill, off the hot path (380 ms after the kill). It is cleared at the start of each run.
- Only one rare event is active at a time, so their costs never stack.

**Limit:** the browser runs here use software rendering (SwiftShader), so their frame times don't reflect a phone. A real-device pass is in `docs/DEVICE_TEST_CHECKLIST.md`, with the `YP_PERF` overlay.

## 2. Code health

- `flutter analyze`: no issues.
- `flutter test`: 52 tests pass, and were stable across repeated runs.
- **Removed:**
  - leftovers from the merge: `Tuning.horizonFromTop` and `Tuning.roadVanishX` (each location now has its own horizon);
  - an unused image, `powerup_chili.png`.
- Audio is disabled in tests (`SoundManager.enabled = false`), which removed a flaky plugin error.

## 3. Assets

- **Sizes:** images 22 MB, audio 7.6 MB.
- **Image coverage:** a test checks that every image the code names is registered.
- **Sound coverage:** a test checks that every sound has a real file. Voice lines (`vo_*`) are optional: they stay silent until recorded.
- **Optional art:** the outfit sprites and `thrown_bolt` fall back to tints or code-drawn stand-ins, with no placeholders shipped.
- **Installed this pass:**
  - `bg_gas_station.jpg`, `bg_county_fair.jpg`;
  - `prop_vehicle`, `prop_sign`, `prop_booth`, `prop_barrel` (+ `prop_barrel_burst`);
  - `encounter_ufo`, `encounter_vending`;
  - five new generated sounds (metal hit, wood break, tractor beam, vending rattle, spark).

## 4. Accessibility

- **Reduced Flashing** now also covers:
  - the FEVER-DREAM border flicker;
  - the tutorial text pulse;
  - the vending machine's light flicker;
  - the UFO's blinking lights;
  - prop hit flashes;
  - the kill-cam white flash (softened to a faint fade).
- **Screen Shake** scales the kill-cam zoom as well as the shakes; set to zero, there is no zoom punch.
- **Haptics** respects its setting for prop breaks, barrel blasts and vending taps.
- **Taps that never cost the player:** tapping Linda or the vending machine never fires a shot, never counts as a miss and never breaks a combo. A shot that hits only scenery is not counted as a miss either.
- **Text:** location banners and messages use the existing banner system (high-contrast outline), and they queue rather than overlap.

## 5. Store compliance

- **No real-money mechanics:**
  - vending tokens are earned only (one per 20 burgers);
  - there are no in-app purchases, no ads and nothing paid;
  - the "random prize" uses earned tokens only, so it isn't a loot box under App Store or Google Play rules.
- **Permissions:** nothing new.
  - The kill-cam share uses the system share sheet (share_plus) with a temporary file, so no photo-library permission is needed.
  - The existing `NSPhotoLibraryAddUsageDescription` stays, for saving the receipt.
  - Android declares no extra permissions.
- **Privacy:** the privacy policy is still accurate. Everything is stored on the device, with no accounts, analytics or network calls.
- **Age rating:** unchanged. The violence is cartoon, against food. The UFO, Alvie and Linda are never hurt.

## 6. Saves

New keys:
- `yp.vendingUses`;
- `yp.fairPropsDestroyed`;
- the `yp.stat.propsDestroyed` stat;
- new Handbook discoveries (`location.*`, award entries) in the existing discoveries list.

All use the `yp.` prefix, so **Reset All Progress** wipes them, and settings are kept. Missing keys read as zero or empty, so older saves load without a migration step.

## 7. Difficulty data (human-like bot)

The bot plays like a person:
- 0.25–0.45 s reaction time and 15% misses;
- it aims at what's on screen;
- no invincibility.

| Pass | Where runs ended | Fix |
|---|---|---|
| Before tuning | 25 of 37 deaths at Wave 4 (Supersize spawns ×2 and pace ×1.35; Slider Stampede) | Supersize spawns ×0.7 and pace ×1.15; sliders hang longer and are staggered |
| Second pass | A spike at Wave 5 from Angry Customer debris | Smaller volleys (2, or 3 from Wave 9) and slower throws |
| Final (21 runs) | Wave 4: 3, Wave 5: 10, Wave 6: 8; no single wall | none needed |

**Result:** the curve matches the target. A careless first run ends around Waves 4–6, and Wave 10 takes practice. The 15%-miss bot never clears Wave 10, which is intended: the final waves reward precision.
