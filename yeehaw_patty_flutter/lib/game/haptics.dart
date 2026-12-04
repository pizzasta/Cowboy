import 'package:flutter/services.dart';

import 'game_data.dart';

/// Thin wrapper over Flutter's HapticFeedback that respects the
/// "Phone Jiggle" setting.
class Haptics {
  Haptics._();
  static final Haptics instance = Haptics._();

  GameData? data;
  bool get _on => data?.haptics ?? true;
  final Stopwatch _clock = Stopwatch()..start();
  int _lastShot = -1000;
  int _lastImpact = -1000;

  bool _allowImpact(int gap) {
    if (!_on) return false;
    final now = _clock.elapsedMilliseconds;
    if (now - _lastImpact < gap) return false;
    _lastImpact = now;
    return true;
  }

  void shot(Weapon weapon) {
    if (!_on) return;
    final now = _clock.elapsedMilliseconds;
    if (now - _lastShot < 85) return;
    _lastShot = now;
    switch (weapon) {
      case Weapon.ketchupCannon:
        HapticFeedback.mediumImpact();
      case Weapon.mustardRepeater:
        HapticFeedback.selectionClick();
      case Weapon.rustySixShooter:
        HapticFeedback.lightImpact();
      case Weapon.goldenSpatula:
        HapticFeedback.mediumImpact();
      case Weapon.relishScattergun:
        HapticFeedback.mediumImpact();
      case Weapon.secretSauceSprayer:
        HapticFeedback.selectionClick();
    }
  }

  void splat() {
    if (_allowImpact(65)) HapticFeedback.mediumImpact();
  }

  void bossHit() {
    if (_allowImpact(90)) HapticFeedback.heavyImpact();
  }

  /// Wet thud while shaking a clogged bottle.
  void wetThud() {
    if (_on) HapticFeedback.heavyImpact();
  }

  void warning() {
    if (_allowImpact(180)) HapticFeedback.vibrate();
  }

  void success() {
    if (_on) HapticFeedback.mediumImpact();
  }

  void tap() {
    if (_on) HapticFeedback.selectionClick();
  }
}
