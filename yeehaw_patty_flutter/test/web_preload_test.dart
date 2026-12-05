// The web build downloads everything before the menu appears, so the
// later chapters' music must not be fetched for a first night at the stand.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yeehaw_patty/game/sound_manager.dart';

void main() {
  test('only the first shift\'s loops are prefetched on the web', () {
    const shift = SoundManager.firstShiftMusic;
    expect(shift, contains(SoundManager.musicFile));
    expect(shift, contains(SoundManager.bossMusic));
    expect(shift, contains(SoundManager.feverMusicFile));
    expect(shift, isNot(contains(SoundManager.menuMusic)));
    for (final chapter in [
      'bgm_motel',
      'bgm_area57',
      'bgm_grocery',
      'bgm_corporate',
      'bgm_mothership',
      'bgm_factory',
    ]) {
      expect(shift, isNot(contains(chapter)), reason: chapter);
    }
  });

  test('every prefetched loop exists', () {
    for (final name in SoundManager.firstShiftMusic) {
      final found = Directory('assets/audio')
          .listSync()
          .any((f) => f.uri.pathSegments.last.startsWith('$name.'));
      expect(found, isTrue, reason: name);
    }
  });
}
