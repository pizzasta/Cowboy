# Production enhancement pass

What changed, how it was made, what it costs, and what was left out. Nothing
here changes difficulty, adds hazards or alters the odds: every new effect is
cosmetic, uses its own random stream where it needs one, and is skipped or
softened by Reduced Motion, Reduced Flashing and the low-power tier.

## Tools

All free, all used only to *make* files. The app gains no new runtime
dependency.

| Tool | Status here | Used for |
|---|---|---|
| FFmpeg 6.1 | installed | encoding ambience beds and voice clips, loudness normalisation |
| SoX 14.4 | installed (apt) | synthesizing the ambience beds; spectrogram checks |
| ImageMagick 6.9 | installed | cloud sprites, contact sheets for visual review |
| Pillow (Python) | installed | eyelid frames (`tool/art/eye_lids.py`) |
| optipng | installed (apt) | tried lossless PNG recompression (see Performance) |
| Playwright + Chromium | preinstalled | screenshots of every new scene, frame-rate A/B runs |
| Dart DevTools 2.61 | bundled with Flutter | available; the in-game `YP_PERF` overlay was used instead because this container has no browser UI |
| Blender 5.3 (`bpy`) | installed (pip) | not needed: the game is 2D painted art, and nothing in this pass called for a 3D render |
| LibreSprite | **not available** (no package for this environment) | replaced by Pillow + ImageMagick scripts, which are also reproducible |

## What changed

### Living locations (`lib/game/ambience.dart`)
- **Drive-thru:** drifting clouds, a windmill turning in an uneven breeze,
  vultures circling, cars and tumbleweeds passing on the horizon road.
- **Gas station:** the neon sign breathes, a dust devil now and then, traffic
  that disappears behind the station.
- **County fair:** balloons rising, Ferris-wheel bulbs chasing round the rim
  (steady with Reduced Flashing); after hours, the rides wash the midway in
  soft colour.
- **Depth:** the painting leans up to 6 px toward your aim and the sky half as
  much (still under Reduced Motion).
- **Rare sights for repeat players:** from wave 2, in a calm moment, about one
  wave in three may send a joke across the horizon: Bigfoot with a soda, a
  very large tumbleweed, the pickle delivery, a cowboy on a lawnmower, an Alvie
  balloon, a Linda balloon. Ones you haven't seen come first. Spotting four
  earns the **Background Check** badge, and Alvie has four new voiced remarks.
  Never in Wave 1, a boss wave or the final wave.

### Lighting (`lib/game/lighting.dart`)
- Each shot briefly warms the ground at the muzzle and where it lands: a big
  red bloom for the cannon, quick yellow flicks for the repeater, warm gold for
  the spatula.
- The UFO beam pools where it touches the ground; glowing burgers and salads
  tint the road after hours.
- Light is drawn on the painting, **under** the targets, so target contrast
  never drops. The total is capped so rapid fire can't stack into a flash, and
  Reduced Flashing makes it dimmer and fade in.

### Faces
- New frames painted from the original art with `tool/art/eye_lids.py`: Alvie
  blinking, Alvie **unimpressed** (half-lidded), Patty blinking, Linda blinking.
  The game already supported blink frames; now they exist.
- Alvie shuts his eyes while he dozes, gives you the flat look when you miss,
  shoot a salad or a customer, or lose a hat, and a cat's slow blink when
  petted or on a streak.

### Destruction and weapon feel
- Broken props leave rubble at their base for about 12 s: splinters, rusty
  metal, cactus chunks, and glass with a slow glint.
- Each weapon marks what it hits: holes (six-shooter), a fat ketchup splat
  (cannon), mustard drips (repeater), sparks and a ting (spatula).

### Audio
- Location ambience beds: desert wind, neon hum, a distant fair crowd,
  after-hours crickets. They crossfade with the location, sit under the SFX
  slider, and pause with the app.
- Prop hits and target splats pan toward where they happen (gently).
- Voices are untouched; the only voice change is eight new clips for the
  sighting lines, made with `make_voices.py --only-missing`, which re-renders
  nothing that already exists. Music still ducks under every line and voices
  still never overlap.

### Presentation
- **Weapon unlock reveal:** the new weapon swings in over slowly turning rays,
  with its name and tagline.
- **Loading screen** in the game's own lettering, with rotating tips.
- Both are in the small-screen (320×568 to tablet) and large-text overflow
  tests.

## Asset licenses

Everything added in this pass was made here, from scratch or from the game's
own art, and can be used commercially without attribution:

| Asset | Made from |
|---|---|
| `amb_cloud_1..3.png` | ImageMagick noise and blur |
| `amb_desert/gas/fair/night.mp3` | SoX noise and tones (`tool/audio/make_ambience.sh`) |
| `sidekick_alvie_blink.png`, `sidekick_alvie_unimpressed.png`, `patty_idle_blink.png`, `encounter_linda_blink.png` | the game's own sprites (`tool/art/eye_lids.py`) |
| windmill, vultures, cars, balloons, sights, light, rubble | drawn in code |
| 8 new `vo_alvie_*` clips | Piper + LibriTTS-R (CC BY 4.0, credited in Settings; see `VOICE_CREDITS.md`) |

## Performance and QA

**Frame rate.** This container has no GPU, so Flutter's web renderer draws
in software, and the frame rate tracks pixel count (360×640 runs at about
35–40 fps, 768×1024 at about 14). Those numbers say nothing about a phone. What they can
show is whether this pass costs frames, so the same scenes were run against a
build from just before it, three times each, at 360×640:

| Scene | CPU | Before | After |
|---|---|---|---|
| Wave 5 (gas station) | normal | 38.2 fps | 37.6 fps |
| Wave 5 (gas station) | 4× slower (low-end) | 19.8 | 18.2 |
| After hours (fair at night) | normal | 41.1 | 38.6 |
| After hours (fair at night) | 4× slower (low-end) | 19.4 | 20.4 |

(Medians; run-to-run spread is 2–7 fps.) At full speed the pass costs a few
percent. On a struggling device the game's adaptive quality tier now also
sheds the new extras (clouds, balloons, vultures, dust devil, the fair's light
wash, all ground light and rubble), so the low-end cost is within noise. No
errors in any run. The true 60 fps check has to happen on devices: build with
`--dart-define=YP_PERF=true` for the on-screen frame meter and follow
`DEVICE_TEST_CHECKLIST.md`.

**Memory.** New textures total about 0.6 MB on disk (three small clouds and
four face frames the size of existing sprites). The ambience beds are about
120 KB each and are not preloaded; voices still load on first use.

**Textures.** Lossless recompression (optipng -o2) of all PNGs saved only
1.4%, so it was not committed. Further savings would need lossy quantization,
which risks visible banding on the painted art. That call is left to the artist.

**Regression tests.** `flutter analyze` clean; 213 tests pass (new: ambience,
lighting, face-frame sizes, ambience beds, reveal and loading screen in the
overflow suite).

**Balance (open).** No new code touches spawning, damage, timing or the
gameplay random stream (scenery uses its own). Even so, the balance simulation
(no seed) came out slightly lower after the pass in two batches. Average waves
reached went 8.06 → 7.99 over 300 runs and 7.97 → 7.80 over 600; average gold
went 89.8 → 85.1 and 86.6 → 83.7. That is about 1.5–2 standard errors, so it is
not settled. Later, during the declutter pass, a further 600 runs reached
wave 8.00 ± 0.07, back at the baseline. That makes noise the likeliest
explanation (see `DECLUTTER_PASS.md`).

**Browser checks.** Playwright screenshots of every location by day, after
hours, the wreck demos, and each rare sight crossing; no console errors apart
from Chrome's harmless "vibrate before first tap" notice.

## Not done, and why

- ~~Alvie's ears and tail moving independently~~ and ~~Linda walk-cycle
  frames~~: both done later, see "Character animation" below.
- **New achievements beyond Background Check.** Existing badges and rewards
  were left alone so progression and balance stay as they were.

## Playtest previews

On the web playtest, `?encounter=` opens each new scene directly:

- `sight_desert`, `sight_gas`, `sight_fair`: a calm wave with a rare sight
  crossing a few seconds in (`&n=2` for the second sight of that location).
- `wreck_gas`, `wreck_fair`: every prop broken in turn (rubble, marks).
- `after_hours`: the night fair's light, glow and crickets.

## Character animation (follow-up)

**Linda walks.** `tool/art/linda_walk.py` cuts her legs and tail out of
her own sprite as separate layers drawn *behind* her body, so the hip
seams are hidden. Each step swings one leg from the hip and bends it to
lift the hoof, and the tail sways with the step. That gives four walk
frames each for her everyday and sunglasses poses
(`encounter_linda[_sunglasses]_walk_1..4`). The game already picked frames
by distance walked (`CowGait`), so her hooves never skate, and it keeps the
bob, roll and head nod on top. She still floats in a Fever Dream, and her
antenna pose (arms crossed, back from the saucer) still glides. Above the
legs, every frame is the original painting, pixel for pixel (tested).

**Alvie's tail and ears.** `tool/art/alvie_layers.py` splits him into a
body (with the tail and ears painted out by OpenCV inpainting, for each of
his three faces), a tail, two ears and the hat brim. The game draws the
body, swings the tail from where it leaves him, flicks each ear from its
base and puts the brim back on top, so an ear stays tucked under the hat.
At rest the layers rebuild the original sprite (tested). `CatTailEars`
(`motion.dart`) drives them:

- **Tail:** a lazy drift when calm, barely anything asleep, a wider swish
  in a Fever Dream or when pleased, a sharp lash when he's unimpressed, a
  nervous flick during a boss.
- **Ears:** each twitches on its own at irregular gaps (more often when
  he's edgy, rarely asleep). Both flick at the same moments that already
  startle him, and they sit slightly back during a boss.
- **Reduced Motion:** all of it is scaled down, and it looks the same at
  30 and 120 FPS.

If either set of layers is missing, the game draws the single sprite as
before. Together the new frames and layers add 2.8 MB of PNGs.
