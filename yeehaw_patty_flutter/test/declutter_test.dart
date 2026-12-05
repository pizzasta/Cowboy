// Readability: the play area stays calmer than the scenery around it.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:yeehaw_patty/game/interactive_props.dart';
import 'package:yeehaw_patty/game/tuning.dart';

Future<ui.Image> _load(String path) async {
  final codec = await ui.instantiateImageCodec(File(path).readAsBytesSync());
  return (await codec.getNextFrame()).image;
}

/// Mean saturation and luminance spread of a region (fractions of the image).
Future<(double, double)> _stats(ui.Image img, Rect r) async {
  final data = (await img.toByteData())!;
  final w = img.width, h = img.height;
  var sat = 0.0, n = 0;
  final lums = <double>[];
  for (var y = (r.top * h).floor(); y < (r.bottom * h).floor(); y += 3) {
    for (var x = (r.left * w).floor(); x < (r.right * w).floor(); x += 3) {
      final i = (y * w + x) * 4;
      final c = [data.getUint8(i), data.getUint8(i + 1), data.getUint8(i + 2)];
      final mx = c.reduce(math.max), mn = c.reduce(math.min);
      sat += mx == 0 ? 0 : (mx - mn) / mx;
      lums.add(0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]);
      n++;
    }
  }
  final mean = lums.reduce((a, b) => a + b) / lums.length;
  final sd = math.sqrt(
    lums.map((l) => (l - mean) * (l - mean)).reduce((a, b) => a + b) /
        lums.length,
  );
  return (sat / n, sd);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final name in [
    'bg_county_fair',
    'bg_gas_station',
    'bg_fair_night',
    'bg_desert_sunset',
    'bg_fever',
  ]) {
    testWidgets('$name: quieter where you aim, untouched at the edges', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final src = await _load('tool/art/src/backdrops/$name.jpg');
        final game = await _load('assets/images/$name.webp');
        expect(game.width, src.width);
        expect(game.height, src.height);
        const play = Rect.fromLTRB(0.3, 0.5, 0.7, 0.8);
        final (s0, c0) = await _stats(src, play);
        final (s1, c1) = await _stats(game, play);
        expect(s1, lessThan(s0), reason: 'saturation in the play area');
        expect(c1, lessThan(c0), reason: 'contrast in the play area');
        // Not darker overall: calmer, not gloomier.
        const edge = Rect.fromLTRB(0.0, 0.5, 0.06, 0.8);
        final (e0, _) = await _stats(src, edge);
        final (e1, _) = await _stats(game, edge);
        expect((e1 - e0).abs(), lessThan(0.03), reason: 'edges keep detail');
      });
    });
  }

  test('decoration stays off the middle at the gas station and fair', () {
    for (final l in [Location.gasStation, Location.countyFair]) {
      for (final s in PropField.layouts[l]!) {
        if (s.kind == PropKind.barrel || s.kind == PropKind.cactus) {
          expect(
            s.fx < 0.25 || s.fx > 0.75,
            isTrue,
            reason: '${l.name} ${s.kind.name} at ${s.fx}',
          );
        }
      }
    }
  });

  test('the broken ice cream machine lands to the side, not in the lane', () {
    expect(Tuning.machineEdgeX, lessThanOrEqualTo(0.25));
  });

  test('scenery sits back less than before: calmer art, not a darker one', () {
    for (final l in Location.values) {
      expect(Tuning.backdropDim(l), lessThanOrEqualTo(0.15));
    }
    expect(Tuning.afterHoursDim, lessThanOrEqualTo(0.2));
  });
}
