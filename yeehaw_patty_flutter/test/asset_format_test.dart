// Game art ships as WebP (about a third of the PNG/JPEG size, same look),
// which keeps the web playtest's first load and the app download small.
// The art scripts in tool/art still write PNG/JPEG: run
// `python3 tool/art/to_webp.py` after them.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every image in assets/images is WebP', () {
    final others = Directory('assets/images')
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last)
        .where((n) => !n.endsWith('.webp'))
        .toList();
    expect(others, isEmpty, reason: 'run tool/art/to_webp.py');
  });

  test('the art stays light enough for a phone on mobile data', () {
    final total = Directory('assets/images')
        .listSync()
        .whereType<File>()
        .fold<int>(0, (s, f) => s + f.lengthSync());
    expect(total, lessThan(18 * 1000 * 1000));
  });
}
