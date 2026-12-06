import 'dart:math' as math;

import 'interactive_props.dart';

// Every gameplay number in one place, so the game can be re-tuned without
// hunting through the code.

class Tuning {
  Tuning._();

  // Run basics
  static const int startingLives = 3;
  static const double waveLength =
      22; // seconds of regular play before each boss wave
  static const double bossWarning = 2.6;
  static const int bossHp = 15;
  static const int maxTargets = 9;
  static const double touchSlop = 22; // thumb forgiveness, in logical pixels

  // HIGH NOON
  static const int highNoonStreak = 8; // the best quiet: reach it often
  static const double highNoonDuration = 5;
  static const double highNoonTimeScale = 0.35;

  // Hot Sauce Hallucination (FEVER-DREAM)
  static const double feverDuration = 7;
  static const int feverMultiplier = 5;

  /// A slow drift (it was 46 px at twice the speed: nearly untappable).
  static const double feverSwirl = 26;

  /// Spawn-interval multiplier during the Fever Dream (was 0.6: 1.7x the
  /// burgers on a purple sky). It's a reward: a few more, not a flood.
  static const double feverSpawn = 0.9;

  /// Fever Dream burgers move in slow motion.
  static const double feverPace = 0.85;

  // Difficulty curve (see docs/AUDIT_REPORT.md §10)
  /// Burger speed added per wave (Wave 10 = 1.5x Wave 1).
  /// (It was 0.055: with realistic reaction times Waves 8-10 were a wall.)
  static const double speedPerWave = 0.03;

  /// Each wave after the first opens this much sparser and ramps to its
  /// full pace over [waveWarmUp] seconds: a recovery beat between waves.
  static const double warmUpStart = 1.6;
  static const double waveWarmUp = 4;

  /// How much each backdrop is dimmed behind the action, so burgers stay
  /// readable (the County Fair is the busiest painting).
  static double backdropDim(Location l) => switch (l) {
    Location.fastFoodRestaurant => 0.0,
    // The paintings themselves are quieter in the play area now
    // (tool/art/declutter_backdrops.py), so less dimming keeps them bright.
    Location.gasStation => 0.05,
    Location.countyFair => 0.06, // open grass and a dirt path now
    // The extended story: bright places, a light touch ("nothing too dark").
    Location.motel => 0.05,
    Location.grocery => 0.08,
    Location.area57 => 0.05,
    Location.factory => 0.03,
    Location.corporate => 0.08,
    Location.mothership => 0.05,
  };
  static const double feverBackdropDim = 0.12;

  /// Background story scenes wait for a lull: at most this many burgers on
  /// screen, unless the wave is already this many seconds in.
  /// Once the story has been told, the chance a shift gets the UFO
  /// abduction again (Wave 1 only): every shift, by request.
  static const double lindaUfoEncoreChance = 1.0;

  /// Wave 1 runs on for up to this long past its usual end while the
  /// story's abduction is owed or playing.
  static const double storyUfoHold = 40;

  /// Hats stay safe this long after a story punchline (the Story Director).
  static const double storyGrace = 1.5;

  /// The story's UFO waits for no more than this many burgers on the road,
  /// for up to [storyUfoQuietWait] seconds.
  static const int storyUfoQuietBurgers = 2;
  static const double storyUfoQuietWait = 6;

  // ---- "Watch this": while the story's saucer has the floor ----
  /// The view leans in this much toward the saucer (Reduced Motion: none).
  static const double storyFocusZoom = 0.035;

  /// The HUD fades by this much, so the eye goes to the joke.
  static const double storyFocusHud = 0.45;

  /// Drifting dust slows by this much (the world holds its breath).
  static const double storyFocusDust = 0.6;

  /// Once the tiny aliens are up and walking off, the next burger comes
  /// within about this many seconds (it used to wait for them to leave).
  static const double storyResumeGap = 2.4;

  /// Linda's Wave 1 line waits this long for a quiet floor, then only for
  /// the voice that's playing (she always gets her line in).
  static const double lindaLinePatience = 2.5;

  /// Her line counts as said once it has been up this long.
  static const double lindaLineSeen = 1.0;

  /// Seconds the aliens are on their feet before the line picks back up.
  static const double storyWindAfter = 0.4;

  static const int sceneQuietBurgers = 3;

  /// The latest an alien scene starts in its wave (seconds in).
  static const double sceneLatestStart = 15;
  static const double sceneQuietWait = 10;

  /// Where the broken ice cream machine lands (fraction of the screen from
  /// the left; mirrored for the right): to the side, out of the lane.
  static const double machineEdgeX = 0.22;

  /// The After-Hours Special: the last fair wave, after closing time. A new
  /// look (the fair by its own neon, glowing burgers) and nothing else.
  static const int afterHoursWave = 9;

  /// The living background: the chance a wave gets a rare sight, and how
  /// many different sights earn BACKGROUND CHECK.
  static const double sightChancePerWave = 0.35;

  /// Alvie's faces: how long the unimpressed look and the slow blink last.
  static const double alvieUnimpressedSeconds = 2.2;
  static const double alvieSlowBlinkSeconds = 1.6;

  /// How far left/right sounds pan with where they happen (0..1).
  static const double panWidth = 0.55;

  /// Most pieces of rubble on the ground at once.
  static const int rubbleMax = 40;

  /// How far (px) the painting leans toward your aim.
  static const double parallaxPx = 6;
  static const int sightsForBadge = 4;
  static const double afterHoursDim = 0.2;

  /// High Visibility: how much further the scenery sits back.
  static const double highVisibilityDim = 0.2;

  /// The light "sticker" rim on targets, by how dark the scene is.
  static double targetRim({
    required int wave,
    required bool afterHours,
    required bool night,
  }) => afterHours
      ? 0.75
      : night
      ? 0.6
      : wave >= 7
      ? 0.55
      : wave >= 4
      ? 0.35
      : 0.2;

  /// Seconds of quiet after any special event (hazard, special target,
  /// encounter, boss) before the next one may start (x Difficulty.eventGap).
  static const double eventGap = 5;

  /// Wave 7's Stampede: the second burger of a pair follows this late.
  static const double stampedeStagger = 0.6;

  // ---- The extended story (Chapters 5-10): one idea per place ----
  /// Each chapter starts a little easier than the one before ended (an
  /// intensity reset at every new place) and tightens 0.05 s a wave.
  /// Corporate gets a roomier line: its formations bring three at once.
  /// The Mothership (Chapter 10) starts roomy again: five waves, not three.
  static const chapterIntervals = [1.62, 1.6, 1.57, 1.55, 1.6, 1.66];
  static const double chapterStep = 0.05;

  /// Speed: each place starts at Wave 5 speed and climbs to Wave 7.
  static const int chapterSpeedFromWave = 5;

  /// Motel: share of lobbed burgers on pool floats, and how much slower
  /// (floatier) they fly.
  static const double floatieChance = 0.3;
  static const double floatieFlight = 1.35;

  /// A float takes two taps: the next burger waits this much longer.
  static const double floatieRest = 1.4;

  /// Grocery: share of burgers that come down the checkout lanes.
  static const double laneChance = 0.6;

  /// Area 57: share of road burgers that stop at the scanner, where on the
  /// road, and for how long (a free shot, not a trick).
  static const double scanChance = 0.55;
  static const double scanAt = 0.42;
  static const double scanHold = 0.9;

  /// Factory: the assembly line sends burgers in batches of three, evenly
  /// spaced down one lane, then a long gap (the next spawn waits this many
  /// times longer), so it's about the same burgers a minute as a flat line.
  static const int assemblyBatch = 3;
  static const double assemblyGap = 0.55;
  static const double assemblyRest = 2.2;

  /// Corporate: now and then the board arrives in formation (three at once,
  /// landing one after another), then a long gap (as above).
  static const double formationChance = 0.2;
  static const double formationRest = 2.8;

  /// The formation's landings are this share of a flight apart (about
  /// 0.9 s: time to tap one and find the next).
  static const double formationStagger = 0.35;

  /// Relish Scattergun: how far (fraction of screen width) the relish
  /// reaches for a second burger.
  static const relishRadius = 0.16;

  /// Expansion bosses: HP by chapter (Chapters 5-10), before difficulty.
  /// The Final Pickle is the biggest fight, by a little.
  static const chapterBossHp = [16, 17, 18, 19, 20, 22];

  /// The Mothership's five waves, as pace steps (interval and speed): it
  /// eases off again on Wave 28, where zero gravity starts, so the new idea
  /// never arrives at the chapter's top speed.
  static const mothershipPace = [0, 1, 0, 1, 2];

  /// Zero gravity (Waves 28-30): burgers sway side to side and bob, on a
  /// slow, steady sine (predictable: aim where they're going). Sway is a
  /// fraction of screen width at full size; the rate is radians a second.
  static const double zeroGChance = 0.6;
  static const double zeroGSway = 0.07;
  static const double zeroGRate = 1.6;
  static const double zeroGFloat = 0.025;

  /// While a place's boss is up, how often its side order is the place's
  /// idea (single burgers only: no batches or formations mid-fight).
  static const double bossIdeaChance = 0.3;

  /// Spawn rate while an alien scene plays (fraction of normal): the story
  /// gets the stage, the line doesn't stop.
  static const double sceneSpawn = 0.55;

  /// Late-game calm: from this wave a crowded screen (4+ burgers), a boss
  /// or a hazard thins the particles, caps floating text and holds Alvie's
  /// idle commentary.
  static const int busyFromWave = 6;
  static const double busyParticles = 0.55;
  static const int maxPopups = 7;
  static const int busyPopups = 4;

  /// How much the scenery's motion slows, and the painting dims, in a busy
  /// moment; and the extra dimming from Wave 7 on.
  static const double busySceneMotion = 0.5;
  static const double busyDim = 0.06;
  static const double lateWaveDim = 0.05;

  /// Opacity of a banner or speech bubble while a live target is behind it.
  static const double textOverTarget = 0.35;

  /// Spawn-interval multiplier while a hazard is in play.
  static const double hazardSpawnEase = 1.35;

  /// Seconds with no new spawn after losing a hat.
  static const double hitBreather = 1.4;

  /// Seconds between clearing a boss wave and the next wave.
  static const double afterBossRest = 2.8;

  // Background art alignment (fractions of bg_desert_sunset)
  static const double placeholderHorizonFromTop = 0.42;
  static const double placeholderRoadVanishX = 0.5;

  /// Revolver tip inside patty_shoot: x from center (+ = right), y up from her feet (0..1).
  static const double muzzleX = 0.36;
  static const double muzzleY = 0.86;

  // Clog heat meter (tap the gun to unclog)
  static const double heatCoolPerSecond = 0.20;
  static const double heatCoolDelay = 0.6;
  static const int tapsToUnclog = 4;

  /// Unclogging this fast earns the Certified Ketchup Shaker badge.
  static const double quickUnclogSeconds = 1.5;

  /// The gun can't clog before this wave: Wave 2 adds one idea, not three.
  static const int clogFromWave = 3;

  /// The vending machine's first visit (it was Wave 2).
  static const int vendingFromWave = 3;

  /// After a clog clears: seconds before new burgers arrive...
  static const double clearRecovery = 1.5;

  /// ...and seconds in which a burger reaching Patty still splats harmlessly.
  static const double clogGrace = 1.0;

  // Ranch on the lens
  static const double ranchSafeProgress = 0.5;
  static const double ranchScrubEffort = 2.2;

  // Broken ice cream machine
  static const int unplugTaps = 5;
  static const double freezeSeconds = 1.5;
  static const double machineMaxLife = 15;

  // The Angry Customer
  /// Her return on Wave 9 is one step up from Wave 5, not a wall: it was 12
  /// throws, 3-fry volleys and a hat per 5 complaints, and 72% of average
  /// players died there (docs/AUDIT_REPORT.md §11).
  static const int customerThrows = 9;

  /// Seconds between her throws (the first visit is 0.1 s slower), and
  /// the spawn-interval multiplier while she's in the lot.
  static const (double, double) customerGap = (1.55, 1.9);
  static const double customerSpawnEase = 3.5;
  static const int complaintsPerHat = 6;

  /// Seconds she winds up (arm back, a "!") before each throw.
  static const double customerWindUp = 0.45;

  /// Her first visit (Wave 5) was the wall in the bot runs (5 of 7 average
  /// players died there): fewer throws, more patience per hat.
  static const int customerFirstThrows = 8;
  static const int complaintsPerHatFirst = 6;
  static const int customerBaseGold = 20;
  static const int customerCalmBonusGold = 30;

  // Drive-thru speaker gamble
  static const int supersizeGold = 3;
  static const double supersizePace = 1.05;

  /// Spawn-interval multiplier while supersized (0.78 = ~1.3x the burgers).
  /// Tuned with the human-like bot: 0.5 + 1.35x pace made YES nearly fatal,
  /// and with the realistic-player bot 0.78 + 1.1x still was (docs/DIFFICULTY.md).
  static const double supersizeSpawn = 0.88;
  static const int revengeSalads = 4;

  // Chaos guardrails
  static const double hazardCooldown =
      6; // seconds between clog / ranch splat / ice cream machine
  static const double saladGap =
      60; // min px between a salad and any burger at spawn

  // Achievements
  static const int noSaladsBadgeScore = 300;

  // 5-star polish pack
  static const int lowBatteryPercent = 15;
  static const double lowBatteryGold = 1.5;
  static const int alviePetsForSecret = 10;
  static const int alvieSecretGold = 10;
  static const int ratePromptAfterRuns = 4;
  static const int lettuceWigSalads = 5;
  static const int paperCrownWaves = 3;

  // Burger mechanics
  /// Pickle Taunt: how long a classic burger taunts at the top of its arc (s).
  static const double tauntWindow = 0.9;

  /// Upward speed (px/s) below which a rising burger starts its taunt.
  static const double tauntApexSpeed = 60;

  /// Burgers drift in slow motion while taunting (1 = normal speed).
  static const double tauntHang = 0.0; // a full stop: the pause has to read
  static const int pettyCritMultiplier = 2;
  static const int pettyCritGold = 3;

  /// Slider Stampede box: first wave, base spawn chance, sliders inside.
  static const int sliderBoxFromWave = 6;
  static const double sliderBoxChance = 0.035;

  /// Mini sliders hang by the box for this long, then launch one at a time.
  static const double sliderHang = 0.7;
  static const double sliderStagger = 0.4;
  static const int slidersPerBox = 3;

  /// The 99¢ Special: spawn chance (Wave 2+) and bonus Greasy Gold.
  static const double ninetyNineChance = 0.05;
  static const int ninetyNineGold = 4;

  // Weapon identities (each works at normal human tapping speed).
  /// Mustard Repeater: a kill splashes mustard; burgers within this share
  /// of the screen width move at [mustardSpeed] for [mustardTime] seconds.
  static const double mustardRadius = 0.35;
  static const double mustardSpeed = 0.3;
  static const double mustardTime = 3.0;

  /// Ketchup Cannon: seconds a Double Bacon stays slowed (at [mustardSpeed])
  /// after the cannon rips its foil.
  static const double ketchupStagger = 2.0;

  /// Golden Spatula: a kill bats the patty into the burgers within this
  /// share of the screen width.
  static const double spatulaRadius = 0.38;

  /// How many nearby burgers a Golden Spatula kill knocks down with it.
  static const int spatulaBowl = 1;

  // Rough-patch assist (beginners stuck on Waves 4-6)
  /// Runs in a row ending before [roughPatchClearWave] before the assist starts.
  static const int roughPatchAfter = 3;

  /// Further rough runs until it reaches full strength.
  static const int roughPatchRamp = 3;

  /// Reaching this wave switches the assist off again.
  static const int roughPatchClearWave = 7;

  /// At full strength: Waves 1-6 spawn this much slower and their burgers
  /// walk this much slower. Wave 7 onward is untouched.
  static const double roughPatchSpawn = 0.3;
  static const double roughPatchSpeed = 0.12;

  /// Every Greasy Gold amount earned in a run is multiplied by this. The
  /// weapon shop is the only place gold is spent: at 0.2 the simulated
  /// average player unlocks the Golden Spatula in a little over two hours
  /// of play (docs/AUDIT_REPORT.md §9) instead of twenty minutes.
  static const double goldRate = 0.2;

  /// Cap on every gold multiplier combined (sustainable economy).
  static const double maxGoldMultiplier = 5;

  // Alvie
  static const double alvieLineCooldown = 6; // seconds between his lines
  static const double alvieLineDuration = 2.6;

  /// Speech-bubble text. 12 was hard to read on a phone, and the bubbles are
  /// the captions for players who can't hear the voices.
  static const double bubbleFontSize = 15;
  static const double bubbleMaxWidth = 190;

  /// How long a spoken line's bubble stays up: never shorter than
  /// [alvieLineDuration], and long enough to read (about 15 characters a
  /// second, plus a beat to find it).
  static double lineSeconds(String line) =>
      math.max(alvieLineDuration, 1.2 + line.length / 15);
  static const double alvieSpareHatChance = 0.5; // once per run, at 1 hat

  // Interactive props
  static const double barrelBlastRadius = 0.22; // of screen width
  static const double oshaBlastScale = 1.4;

  // Secret endings
  static const int healthyEndingSalads =
      3; // salads in ONE run -> "Healthy Choices"
  static const int alvieEndingPets =
      10; // pets during the run that clears Wave 10 -> "Alvie Takes Over"

  /// Where hats sit on Patty: the top of her cowboy hat, as fractions of her sprite.
  static const double hatCenterX = 0.5; // 0 = left edge, 1 = right edge
  static const double hatTopY = 0.07; // 0 = top of sprite

  /// Alvie's eyes inside sidekick_alvie (for the secret sunglasses), as fractions of the sprite.
  static const double alvieLeftEyeX = 0.30;
  static const double alvieRightEyeX = 0.45;
  static const double alvieEyesY = 0.16;

  /// A full-screen flash (red hurt vignette, white boss-kill flash) rises
  /// at most once in this many seconds: never more than 3 flashes a second.
  static const double minScreenFlashGap = 0.34;

  /// Where Alvie's tail and ears hinge, in sidekick_alvie pixels (438 x 534;
  /// the layers are cut by tool/art/alvie_layers.py).
  static const alvieTailPivot = (252.0, 366.0);
  static const alvieEarLeftPivot = (122.0, 104.0);
  static const alvieEarRightPivot = (218.0, 76.0);

  /// Where Alvie's secret-ending crown sits on his hat, as fractions of his sprite.
  static const double alvieCrownX = 0.33;
  static const double alvieCrownY = 0.05;

  /// Spawn rate while the UFO takes Linda and the tiny aliens walk off
  /// (fraction of normal): quiet enough to notice the joke.
  static const lindaShowSpawn = 0.25;

  /// Seconds into sfx_ufo_suck where its gulp lands (when Linda goes in).
  static const ufoSuckGulpAt = 1.48;

  /// Seconds a "Meanwhile..." postcard stays up between places.
  static const double postcardTime = 3.2;

  /// A chapter's opening postcard (the extended story): long enough to
  /// read its caption. Tap to put it down early.
  static const double storyCardTime = 4.4;

  /// A story beat waits for a quiet moment: at most this many targets on
  /// screen (a few more once the wave is half done, so it always plays).
  static const int storyBeatQuiet = 2;
  static const int storyBeatLate = 4;
}
