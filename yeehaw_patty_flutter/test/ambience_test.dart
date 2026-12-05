// Living backgrounds: scenery that moves and the occasional rare sight.
// None of it is a target, a hazard or a change to the game's odds.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:yeehaw_patty/game/alvie_dialogue.dart';
import 'package:yeehaw_patty/game/ambience.dart';
import 'package:yeehaw_patty/game/banter.dart';
import 'package:yeehaw_patty/game/interactive_props.dart';
import 'package:yeehaw_patty/game/tuning.dart';
import 'package:yeehaw_patty/game/voice_director.dart';

void main() {
  const bg = Rect.fromLTWH(0, 0, 400, 860);

  void paint(Ambience a, {bool reducedFlashing = false}) {
    final rec = PictureRecorder();
    final c = Canvas(rec);
    a.renderSky(c, bg, (_) => null);
    a.renderScene(c, bg);
    a.renderLights(c, bg, reducedFlashing: reducedFlashing);
    rec.endRecording().dispose();
  }

  test('every location (and after hours) animates and paints', () {
    for (final where in Location.values) {
      for (final late in [false, true]) {
        final a = Ambience(rng: math.Random(1))..enter(where, afterHours: late);
        for (var i = 0; i < 600; i++) {
          a.update(1 / 30);
          if (i % 50 == 0) paint(a, reducedFlashing: i % 100 == 0);
        }
      }
    }
  });

  test('each original location has rare sights, and each is reported once', () {
    // (The extended story's places tell their story with chapter scenes.)
    for (final where in Location.classic) {
      expect(Sight.values.where((s) => s.location == where), isNotEmpty);
    }
    final seen = <Sight>[];
    final a = Ambience(rng: math.Random(3))
      ..onSightSeen = seen.add
      ..enter(Location.gasStation, afterHours: false);
    final sent = a.sendSight();
    expect(sent, isNotNull);
    expect(a.sendSight(), isNull, reason: 'one sight at a time');
    for (var i = 0; i < 60 * 60 && a.sight != null; i++) {
      a.update(1 / 60);
    }
    expect(seen, [sent]);
    expect(a.sight, isNull, reason: 'it leaves the screen');
  });

  test('a sight you have not spotted yet comes first', () {
    for (var seed = 0; seed < 20; seed++) {
      final a = Ambience(rng: math.Random(seed))
        ..enter(Location.countyFair, afterHours: false);
      expect(a.sendSight(seen: {Sight.catBalloon}), Sight.cowBalloon);
    }
  });

  test('sights are rare, gentle and never in wave 1', () {
    expect(Tuning.sightChancePerWave, lessThan(0.5));
    expect(Tuning.sightsForBadge, lessThanOrEqualTo(Sight.values.length));
    expect(Tuning.parallaxPx, lessThanOrEqualTo(8));
  });

  test("Alvie's sighting remarks are voiced", () {
    for (final line in AlvieDialogue.lines[AlvieMoment.sighting]!) {
      expect(VoiceDirector.takesFor(Speaker.alvie, line), hasLength(2));
    }
  });
  test('the face frames match their character sprite exactly in size', () {
    // Width and height from the WebP header (lossy, lossless or extended).
    (int, int) dims(String name) {
      final b = File('assets/images/$name.webp').readAsBytesSync();
      final kind = String.fromCharCodes(b.sublist(12, 16));
      int u24(int o) => b[o] | (b[o + 1] << 8) | (b[o + 2] << 16);
      switch (kind) {
        case 'VP8X':
          return (u24(24) + 1, u24(27) + 1);
        case 'VP8L':
          final bits = b[21] | (b[22] << 8) | (b[23] << 16) | (b[24] << 24);
          return ((bits & 0x3FFF) + 1, ((bits >> 14) & 0x3FFF) + 1);
        default: // 'VP8 '
          return (
            (b[26] | (b[27] << 8)) & 0x3FFF,
            (b[28] | (b[29] << 8)) & 0x3FFF,
          );
      }
    }

    expect(dims('patty_idle'), (538, 653), reason: 'header read correctly');
    for (final (base, frames) in [
      (
        'sidekick_alvie',
        ['sidekick_alvie_blink', 'sidekick_alvie_unimpressed'],
      ),
      ('patty_idle', ['patty_idle_blink']),
      ('encounter_linda', ['encounter_linda_blink']),
    ]) {
      for (final f in frames) {
        expect(dims(f), dims(base), reason: f);
      }
    }
  });

  test('every location has a quiet, small, looping ambience bed', () {
    for (final n in ['desert', 'gas', 'fair', 'night']) {
      final f = File('assets/audio/amb_$n.mp3');
      expect(f.existsSync(), isTrue, reason: n);
      expect(f.lengthSync(), lessThan(200 * 1024), reason: n);
    }
  });
}
