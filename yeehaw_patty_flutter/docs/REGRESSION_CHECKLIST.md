# Regression checklist

Run this before every playtest deploy, every merge to `main`, and every store build. It is the standing list; bug-specific notes belong in the commit that fixes the bug.

Each row has an **automated** guard (run on every push by `flutter test` in CI) and, where a machine can't judge it, a **manual** check. A row passes only when both pass. A green CI run alone does not mean the game works on a phone.

## 0. Am I testing the right build?

| Check | How |
|---|---|
| The build stamp matches the commit you meant to test | Settings → bottom line: `v<version> · <commit> · <built>`. On the playtest menu, the line at the top (from `build_info.json`). |
| The playtest URL is the one documented URL | `WEB_PLAYTEST.md` → "Which build am I playing?" Only that URL is guaranteed current. Old per-deployment URLs stay frozen forever. |
| Voices are in the build | `build_info.json` → `voiceClips` is about 338. Zero means a stale or broken build. |
| Hard reload | iOS Safari: close the tab and reopen it. The HTML is served no-cache, and there is no offline service worker. |

## 1. Core loop, Waves 1–13

| Check | Automated | Manual |
|---|---|---|
| A full campaign reaches the ending, bosses included | `qa_stress_test.dart` (full campaign at 60 FPS, Night Shift at 30/60/120 FPS) | Play Waves 1–4 with the starter revolver, by touch only. |
| Difficulty curve: Wave 2 is only slightly harder than Wave 1 | `difficulty_curve_test.dart`; `test/balance/balance_sim.dart` (compare hats lost per wave against the last run) | A first-time player clears Wave 2 without losing more than one hat. |
| One new idea at a time: no clog before Wave 3, no vending machine before Wave 3 | `wave2_fairness_test.dart` | |
| No unavoidable hat loss: nothing spawns while clogged or 1.5 s after; hits while clogged splat harmlessly | `wave2_fairness_test.dart` | Clog the ketchup cannon in Wave 3+, and count the hats while you clear it. |
| The starter weapon is enough for early waves | `weapon_balance_test.dart`; balance sim with `SIM_WEAPON` unset | |
| All endings reachable | `progression_test.dart`, `story_test.dart` | |
| Casual, Classic and Outlaw: saved, kept through a progress reset, locked in when a shift starts; Casual is fewer, slower and bigger; Outlaw is never faster; a hat back after each boss win on Casual and Classic | `difficulty_test.dart` | Settings → Difficulty, then start a shift on each. |
| Realistic-player balance (0.45–0.75 s to notice, thumb travel, 12% misses, starter weapon, no assist): Casual clears Wave 10 in about 90% of runs, Classic about 40%, Outlaw rarely | `SIM_SKILL=human SIM_DIFFICULTY=<level> flutter test test/balance/balance_sim.dart`; see `DIFFICULTY.md` | A first-time player on Casual reaches the ending. |
| Late waves: never two special events at once (hazard, special, boss, story scene), a breather after each, the crowd capped | `difficulty_test.dart` | Waves 7–13: count what's happening at once. |
| Banners and speech bubbles fade to see-through over a live target | `difficulty_test.dart` | |
| A tutorial burger that reaches Patty starts the step over (no crash) | `ufo_first_shift_test.dart` | Let the first tutorial burger walk all the way in. |

## 2. Touch

| Check | Automated | Manual |
|---|---|---|
| A tap on a target always shoots, even over Linda, Alvie or the vending machine; a tap on empty space still talks to them or pets Alvie | `wave2_fairness_test.dart`, `gameplay_audit_test.dart` | Tap a burger that's in front of Linda, and one beside Alvie. |
| Second tap in the cooldown is ignored, not queued twice; two thumbs work | `gameplay_audit_test.dart` | |
| With ranch on the lens, a swipe only scrubs and never fires; a quick still tap still shoots. (With no ranch there's no swipe gesture: a touch fires on touch-down, by design.) | `wave2_fairness_test.dart` | Wipe ranch with a slow swipe across a burger. |

## 3. Nothing behind the HUD

| Check | Automated | Manual |
|---|---|---|
| No live target's sprite goes above the HUD panel, or above the intercom panel while it's up, on 320×568, 390×844 (notch), 430×932 (island) and 768×1024 | `hud_zone_test.dart` (fails if the clamp is removed) | Set phone text size to the largest; play a story wave start. |
| Intercom height follows text size | `hud_zone_test.dart` | |

## 4. Story and rare events

| Check | Automated | Manual |
|---|---|---|
| Linda's story: the UFO comes in the player's first Wave 1 (the very first shift, every difficulty), in a quiet moment, and Wave 1 waits for the whole abduction and parade. If the shift ends first, the next one owes it. Afterwards a rare Wave 1 encore (about 1 shift in 6) | `ufo_first_shift_test.dart` (normal start, realistic-player bot), `story_test.dart`, `linda_story_test.dart`, `ufo_linda_demo_test.dart` | **Fresh browser profile** (or Settings → reset progress): first Wave 1 shows Linda, her line, the beam, the tiny aliens in single file, the last one trips. |
| Gas station, fair and ending scenes come once each, the first shift included once the aliens have landed | `story_test.dart`, `difficulty_test.dart` (on Casual), `ufo_first_shift_test.dart` | |
| Rare sights stay rare | `story_test.dart`, `tiny_aliens_test.dart` | |
| Extended story: each new place opens with its postcard, has a short conversation every wave and Alvie's line, one voice at a time | `expansion_story_test.dart`, `chapters_test.dart` | `?encounter=chapter_5` … `chapter_10` |
| Checkpoints: reaching a chapter saves it; the road map replays any reached chapter; old saves keep their progress | `chapters_test.dart`, `save_manager_test.dart`, `save_safety_regression_test.dart` | Quit mid-chapter, reopen, CHAPTERS. |
| The twist (Wave 25): the desk pan with captions, the liftoff, the smallest alien trips and makes it, "It Was Linda the Whole Time", then FOLLOW THAT BUILDING opens Chapter 10 | `linda_twist_test.dart` | `?encounter=twist` |
| Chapter 10 is invisible until reached: not on the road map, not in the shop, CLASSIFIED in the Handbook, not in the secret menu | `linda_twist_test.dart` | Fresh profile: open CHAPTERS, SHOP → outfits, HANDBOOK. |
| Zero gravity (Wave 28) and the Final Pickle breaking the big tank (Wave 30) | `linda_twist_test.dart` | `?encounter=wave_28`, `?encounter=boss_10` |
| The finale: containment reveal, YEEHAW PATTY WILL RETURN, credits, the blinking cheeseburger, credits again; tap skips | `linda_twist_test.dart` | `?encounter=finale` |

## 5. Voices and audio

| Check | Automated | Manual (physical device) |
|---|---|---|
| Lines never overlap; music and effects duck under dialogue | `story_test.dart` (`_Ears`), `voice_test.dart`, `audio_settings_test.dart` | |
| Alvie keeps his voice; every line has a caption | `voice_test.dart` | |
| Pronunciation: respellings in `tool/audio/make_voices.py` (`PHONETIC`) change only what the voice reads, never the caption; "livestock" and "filing" are checked by their first vowel | `python3 tool/audio/make_voices.py --redo <clip>` reports the recognizer score and the vowel check | Listen to "livestock" (rhymes with "five") and "filin'". |
| Voices play on the web after the first tap | | **iPhone Safari**, silent switch both ways; Android Chrome. Settings → Test voice. |
| Voice volume 0 mutes only voices | `audio_settings_test.dart` | |
| Native builds play voices offline | | Airplane mode, then a full Wave 1 on Android and iOS. |
| Fully playable muted (captions, visual cues) | | Play Waves 1–3 with sound off. |

## 6. Visuals, motion and flashing

| Check | Automated | Manual |
|---|---|---|
| No more than 3 flashes a second over 6% of the screen | `lighting_test.dart`; `tool/qa/record_scene.js` + `flash_check.py` on the scenes in `PHOTOSENSITIVITY.md` | Re-run after any change to effects, light or full-screen colour. |
| Reduced Flashing, Reduced Motion and High Visibility still apply | `motion_test.dart`, `presentation_motion_test.dart`, `declutter_test.dart` | Toggle each in Settings mid-wave. |
| Machines and props never cover the lane | `declutter_test.dart` | |
| Linda walks (no glide); Alvie's ears and tail move independently | `character_animation_test.dart`, `linda_test.dart` | |

## 7. Saves, unlocks, small screens, performance

| Check | Automated | Manual |
|---|---|---|
| Saves survive restart; unlocks are kept; corrupt saves recover | `save_manager_test.dart`, `save_safety_regression_test.dart`, `progress_regression_test.dart` | Kill the app mid-wave and reopen it. |
| Small screens: every menu fits, nothing clipped at large text | `small_screen_ui_test.dart` | iPhone SE-size device, largest text. |
| Steady frame rate on a low-end phone | | `DEVICE_TEST_CHECKLIST.md` → "Performance on real phones". |

## 8. Builds and release

| Check | How |
|---|---|
| Android debug and release, iOS (no codesign) and web build in CI | `game-validation.yml`, `release-builds.yml`. A failure is a failure: a network error (429) is retried by `tool/ci/with_retry.sh` with backoff, but never skipped or marked passing. |
| Store builds carry no dart-defines (no playtest shortcuts) | The guard job in `release-builds.yml` |
| `web-playtest` never merges into `main` | The "Keep web-playtest out of main" workflow |
| Legal, privacy and accessibility pages are reachable | `web/legal.html`; the in-app Settings links |
| No ads, no in-app purchases, no tracking | Review `pubspec.yaml` on every dependency change. Today the only store-facing package is `in_app_review`, the rating prompt. |
| Nothing goes to an app store without the owner's approval | — |
