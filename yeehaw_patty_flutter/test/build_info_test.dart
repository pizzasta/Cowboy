// The build stamp shown in Settings.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yeehaw_patty/build_info.dart';

void main() {
  test('the version in Settings matches pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final version = RegExp(
      r'^version:\s*(\S+)',
      multiLine: true,
    ).firstMatch(pubspec)!.group(1);
    expect(BuildInfo.version, version);
  });

  test('without defines the label is just the version', () {
    expect(BuildInfo.label, 'v${BuildInfo.version}');
  });
}
