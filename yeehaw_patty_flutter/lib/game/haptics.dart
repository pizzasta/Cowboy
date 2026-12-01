import 'package:flutter/services.dart';

import 'game_data.dart';

/// Thin wrapper over Flutter's HapticFeedback that respects the
/// "Phone Jiggle" setting.
class Haptics {
  Haptics._();
  static final Haptics instance = Haptics._();

  GameData? data;
  bool get _on => data?.haptics ?? true;

  void shot(Weapon weapon) {
    if (!_on) return;
    switch (weapon) {
      case Weapon.ketchupCannon:
        HapticFeedback.heavyImpact();
      case Weapon.mustardRepeater:
        HapticFeedback.selectionClick();
      case Weapon.rustySixShooter:
      case Weapon.goldenSpatula:
        HapticFeedback.mediumImpact();
    }
  }

  void splat() {
    if (_on) HapticFeedback.mediumImpact();
  }

  void bossHit() {
    if (_on) HapticFeedback.heavyImpact();
  }

  /// Wet thud while shaking a clogged bottle.
  void wetThud() {
    if (_on) HapticFeedback.heavyImpact();
  }

  void warning() {
    if (_on) HapticFeedback.vibrate();
  }

  void success() {
    if (_on) HapticFeedback.mediumImpact();
  }

  void tap() {
    if (_on) HapticFeedback.selectionClick();
  }
}
