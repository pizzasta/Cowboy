// Linda walks on her own legs; Alvie's tail and ears move on their own.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:yeehaw_patty/game/motion.dart';
import 'package:yeehaw_patty/game/tuning.dart';

Future<ui.Image> _load(String name) async {
  final codec = await ui.instantiateImageCodec(
    File('assets/images/$name.webp').readAsBytesSync(),
  );
  return (await codec.getNextFrame()).image;
}

/// Premultiplied RGBA bytes.
Future<Uint8List> _rgba(ui.Image img) async =>
    (await img.toByteData())!.buffer.asUint8List();

/// Largest per-channel difference inside rows [y0, y1).
int _maxDiff(Uint8List a, Uint8List b, int w, int y0, int y1) {
  var worst = 0;
  for (var i = y0 * w * 4; i < y1 * w * 4; i++) {
    worst = math.max(worst, (a[i] - b[i]).abs());
  }
  return worst;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Linda walks', () {
    for (final pose in ['encounter_linda', 'encounter_linda_sunglasses']) {
      final prefix = pose == 'encounter_linda'
          ? 'encounter_linda_walk'
          : 'encounter_linda_sunglasses_walk';
      testWidgets('$pose: four walk frames, legs move, the rest stays put', (
        tester,
      ) async {
        await tester.runAsync(() async {
          final still = await _load(pose);
          final base = await _rgba(still);
          final frames = <Uint8List>[];
          for (var i = 1; i <= 4; i++) {
            final f = await _load('${prefix}_$i');
            expect(f.width, still.width, reason: '${prefix}_$i');
            expect(f.height, still.height, reason: '${prefix}_$i');
            frames.add(await _rgba(f));
          }
          final w = still.width, h = still.height;
          for (var i = 0; i < 4; i++) {
            // Head, arms and belly are the painting, untouched.
            expect(
              _maxDiff(frames[i], base, w, 0, 360),
              0,
              reason: 'frame ${i + 1} above the legs',
            );
            // Every frame is a different step.
            expect(
              _maxDiff(frames[i], frames[(i + 1) % 4], w, 360, h),
              greaterThan(40),
              reason: 'frames ${i + 1} and ${(i + 1) % 4 + 1} differ',
            );
          }
        });
      });
    }

    test('her steps follow distance walked, through all four frames', () {
      final seen = <int>{};
      for (var d = 0.0; d < CowGait.stride; d += 1) {
        seen.add(CowGait.frame(d));
      }
      expect(seen, {0, 1, 2, 3});
      // Same place in the stride, same frame, however fast she got there.
      expect(CowGait.frame(10), CowGait.frame(10 + CowGait.stride * 3));
    });
  });

  group("Alvie's tail and ears", () {
    testWidgets('at rest the layers rebuild Alvie exactly as painted', (
      tester,
    ) async {
      await tester.runAsync(() async {
        for (final face in ['', '_blink', '_unimpressed']) {
          final orig = await _load('sidekick_alvie$face');
          final w = orig.width, h = orig.height;
          final want = await _rgba(orig);
          final out = Uint8List.fromList(
            await _rgba(await _load('sidekick_alvie_body$face')),
          );
          for (final part in ['tail', 'ear_left', 'ear_right', 'brim']) {
            final layer = await _load('sidekick_alvie_$part');
            expect(layer.width, w, reason: part);
            expect(layer.height, h, reason: part);
            final src = await _rgba(layer);
            // Premultiplied "over".
            for (var i = 0; i < out.length; i += 4) {
              final keep = 255 - src[i + 3];
              for (var c = 0; c < 4; c++) {
                out[i + c] = (src[i + c] + out[i + c] * keep / 255)
                    .round()
                    .clamp(0, 255);
              }
            }
          }
          var off = 0;
          for (var i = 0; i < out.length; i += 4) {
            var d = 0;
            for (var c = 0; c < 4; c++) {
              d = math.max(d, (out[i + c] - want[i + c]).abs());
            }
            if (d > 32) off++;
          }
          // A handful of edge pixels at most, out of ~234,000.
          expect(off, lessThan(30), reason: 'sidekick_alvie$face');
        }
      });
    });

    test('the hinges sit inside the sprite', () {
      for (final (x, y) in [
        Tuning.alvieTailPivot,
        Tuning.alvieEarLeftPivot,
        Tuning.alvieEarRightPivot,
      ]) {
        expect(x, inInclusiveRange(0, 438));
        expect(y, inInclusiveRange(0, 534));
      }
    });

    (double, int, double) run(CatMood mood, {int seed = 1, double fps = 60}) {
      final rng = math.Random(seed);
      final cat = CatTailEars(rng.nextDouble)..mood = mood;
      var maxTail = 0.0, crossings = 0, maxEar = 0.0;
      var last = cat.tail;
      for (var t = 0.0; t < 20; t += 1 / fps) {
        cat.update(1 / fps);
        final now = cat.tail;
        if (now.sign != last.sign && now != 0) crossings++;
        last = now;
        maxTail = math.max(maxTail, now.abs());
        maxEar = math.max(
          maxEar,
          math.max(cat.leftEar.abs(), cat.rightEar.abs()),
        );
      }
      return (maxTail, crossings, maxEar);
    }

    test('the tail sways gently, and faster when he is annoyed', () {
      final (calm, calmSwings, _) = run(CatMood.calm);
      final (asleep, _, _) = run(CatMood.asleep);
      final (annoyed, lashes, _) = run(CatMood.annoyed);
      expect(calm, greaterThan(0.02));
      expect(calm, lessThanOrEqualTo(CatTailEars.maxTail));
      expect(asleep, lessThan(calm));
      expect(annoyed, lessThanOrEqualTo(CatTailEars.maxTail));
      expect(lashes, greaterThan(calmSwings * 2));
    });

    test('each ear twitches now and then, on its own', () {
      final rng = math.Random(4);
      final cat = CatTailEars(rng.nextDouble);
      var bothAtOnce = 0, leftOnly = 0, rightOnly = 0;
      for (var t = 0.0; t < 60; t += 1 / 60) {
        cat.update(1 / 60);
        final l = cat.leftEar.abs() > 0.05, r = cat.rightEar.abs() > 0.05;
        if (l && r) bothAtOnce++;
        if (l && !r) leftOnly++;
        if (r && !l) rightOnly++;
      }
      expect(leftOnly, greaterThan(0));
      expect(rightOnly, greaterThan(0));
      expect(bothAtOnce, lessThan(leftOnly + rightOnly));
      final (_, _, ear) = run(CatMood.calm);
      expect(ear, lessThanOrEqualTo(CatTailEars.maxEar));
    });

    test('a loud noise flicks both ears', () {
      final cat = CatTailEars(() => 0.5)..update(0.01);
      cat.startle();
      var peak = 0.0;
      for (var i = 0; i < 20; i++) {
        cat.update(1 / 60);
        peak = math.max(peak, math.min(cat.leftEar.abs(), cat.rightEar.abs()));
      }
      expect(peak, greaterThan(0.08));
    });

    test('Reduced Motion tones the tail and ears down', () {
      final (tail, _, ear) = run(CatMood.annoyed);
      MotionPrefs.reduced = true;
      addTearDown(() => MotionPrefs.reduced = false);
      final (tailR, _, earR) = run(CatMood.annoyed);
      expect(tailR, lessThan(tail * 0.5));
      expect(earR, lessThan(ear * 0.5));
    });

    test('the same at 30 and 120 FPS', () {
      final (a, swingsA, _) = run(CatMood.calm, fps: 30);
      final (b, swingsB, _) = run(CatMood.calm, fps: 120);
      expect((a - b).abs(), lessThan(0.01));
      expect((swingsA - swingsB).abs(), lessThanOrEqualTo(1));
    });
  });
}
