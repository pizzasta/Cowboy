// What a release needs on the legal and accessibility side: the seizure
// warning on screen, the font and voice licenses shipped, and the web
// start card that lets the menu theme play.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yeehaw_patty/ui/loading_screen.dart';
import 'package:yeehaw_patty/ui/tap_to_start.dart';

void main() {
  testWidgets('the loading screen shows the photosensitivity warning', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: LoadingScreen()));
    expect(find.textContaining('PHOTOSENSITIVITY WARNING'), findsOneWidget);
    expect(LoadingScreen.photosensitivityWarning, contains('Reduced'));
  });

  test('every bundled font and the voice model ship with a license', () {
    for (final f in [
      'OFL_rye.txt',
      'OFL_courierprime.txt',
      'APACHE_specialelite.txt',
      'CC-BY-4.0_libritts_r.txt',
    ]) {
      final file = File('assets/licenses/$f');
      expect(file.existsSync(), isTrue, reason: f);
      expect(file.lengthSync(), greaterThan(300), reason: f);
    }
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('- assets/licenses/'),
    );
    final fonts = Directory('assets/fonts').listSync().length;
    expect(fonts, 3, reason: 'a new font needs its license added');
  });

  testWidgets('the start card is one tap, labelled for screen readers', (
    tester,
  ) async {
    var started = 0;
    await tester.pumpWidget(
      MaterialApp(home: TapToStart(onStart: () => started++)),
    );
    expect(find.bySemanticsLabel(RegExp('Tap to start')), findsOneWidget);
    await tester.tap(find.text('TAP TO SADDLE UP'));
    expect(started, 1);
  });

  test(
    'the hosted privacy policy matches the store copy and has a contact',
    () {
      final store = File('store/privacy-policy.html').readAsStringSync();
      expect(File('web/privacy-policy.html').readAsStringSync(), store);
      expect(store, contains('mailto:'));
      expect(store.toLowerCase(), isNot(contains('accelerometer')));
    },
  );

  test('the Google Play icon is 512 x 512', () {
    final b = File('store/app_icon_512.png').readAsBytesSync();
    int be(int o) =>
        (b[o] << 24) | (b[o + 1] << 16) | (b[o + 2] << 8) | b[o + 3];
    expect([be(16), be(20)], [512, 512]);
    expect(b.length, lessThan(1024 * 1024));
  });
}
