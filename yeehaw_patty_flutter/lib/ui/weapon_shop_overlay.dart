import 'package:material_ui/material_ui.dart' hide Badge;

import '../game/chapters.dart';
import '../game/game_data.dart';
import '../game/motion.dart';
import '../game/sound_manager.dart';
import '../game/yeehaw_game.dart';
import 'theme.dart';
import 'unlock_reveal.dart';

/// The Greasy Gold Weapon Shop.
class WeaponShopOverlay extends StatefulWidget {
  const WeaponShopOverlay({super.key, required this.game});
  final YeehawGame game;

  @override
  State<WeaponShopOverlay> createState() => _WeaponShopOverlayState();
}

class _WeaponShopOverlayState extends State<WeaponShopOverlay> {
  Weapon? _broke;

  /// The weapon just bought, shown off before you go back to the shop.
  Weapon? _reveal;
  Duration get _motionDuration =>
      MotionPrefs.reduced || MediaQuery.of(context).disableAnimations
      ? Duration.zero
      : const Duration(milliseconds: 180);
  _Tab _tab = _Tab.weapons;
  bool get _hatsTab => _tab != _Tab.weapons; // either cosmetics tab

  /// Chapter 10's rewards stay off the shelf until it's been reached.
  bool _secretsOpen(GameData data) =>
      data.chapterReached.index >= Chapter.mothership.index;

  void _buy(Weapon weapon) {
    final data = widget.game.data;
    final wasLocked = !data.isUnlocked(weapon);
    if (data.purchase(weapon)) {
      setState(() => _broke = null);
      widget.game.haptics.success();
      if (wasLocked) {
        widget.game.sound.play(Sfx.alvieMeow); // Alvie approves of the purchase
        widget.game.onPurchase(weapon);
        setState(() => _reveal = weapon);
      }
      widget.game.sound.play(
        weapon == Weapon.goldenSpatula ? Sfx.spatulaClang : Sfx.revolver,
        rate: weapon.soundRate,
      );
    } else {
      setState(() => _broke = weapon);
      widget.game.haptics.warning();
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.game.data;
    final reveal = _reveal;
    return Stack(
      children: [
        _shop(data),
        if (reveal != null)
          Positioned.fill(
            child: WeaponReveal(
              weapon: reveal,
              onClose: () => setState(() => _reveal = null),
            ),
          ),
      ],
    );
  }

  Widget _shop(GameData data) {
    return OverlayScaffold(
      dim: 0.8,
      child: WoodPanel(
        title: _hatsTab ? 'HATS & OUTFITS' : 'WEAPON SHOP',
        child: ListenableBuilder(
          listenable: data,
          builder: (context, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _tabs(),
              const SizedBox(height: 12),
              if (!_hatsTab) const ArtImage('gold_sacks', height: 60),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const ArtImage('icon_greasy_gold', width: 24, height: 24),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Semantics(
                      label: '${data.greasyGold} Greasy Gold',
                      child: ExcludeSemantics(
                        child: TweenAnimationBuilder<double>(
                          tween: Tween<double>(end: data.greasyGold.toDouble()),
                          duration: _motionDuration == Duration.zero
                              ? Duration.zero
                              : const Duration(milliseconds: 320),
                          curve: Curves.easeOutCubic,
                          builder: (context, value, _) => Text(
                            '${value.round()} GREASY GOLD',
                            textAlign: TextAlign.center,
                            style: YP.title(18, color: YP.gold),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              ValueListenableBuilder<String?>(
                valueListenable: widget.game.alvieSays,
                builder: (context, line, _) => line == null
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          '"$line" — Alvie',
                          textAlign: TextAlign.center,
                          style: YP.body(13, color: YP.parchment),
                        ),
                      ),
              ),
              const SizedBox(height: 12),
              if (_hatsTab) ...[
                Text(
                  '(100% FREE! Earned by doing dumb things.)',
                  style: YP.body(12, color: YP.gold),
                ),
                const SizedBox(height: 10),
                if (_tab == _Tab.hats) ...[
                  _hatRow(data, null),
                  for (final hat in Hat.values) _hatRow(data, hat),
                ] else ...[
                  for (final outfit in Outfit.values)
                    if (!outfit.secret || _secretsOpen(data))
                      _outfitRow(data, outfit),
                  const SizedBox(height: 6),
                  Text(
                    'FOR THE TINY ALIENS',
                    style: YP.title(15, color: YP.gold),
                  ),
                  const SizedBox(height: 6),
                  for (final a in AlienAccessory.values)
                    if (a.earnedBy != Chapter.mothership || _secretsOpen(data))
                      _accessoryRow(data, a),
                ],
              ] else
                for (final weapon in Weapon.values) _row(data, weapon),
              Text(
                _hatsTab
                    ? 'Zero pay-to-win. Maximum dignity loss.'
                    : 'All sales final. Like your life choices.',
                style: YP.body(12, color: YP.parchment.withValues(alpha: 0.7)),
              ),
              const SizedBox(height: 12),
              WoodButton(
                'CLOSE',
                onTap: () => widget.game.closeOverlay(YeehawGame.ovShop),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(GameData data, Weapon weapon) {
    final unlocked = data.isUnlocked(weapon);
    final equipped = data.equipped == weapon;
    final Widget action;
    if (equipped) {
      action = Text('EQUIPPED', style: YP.title(12, color: YP.gold));
    } else if (unlocked) {
      action = _pill('EQUIP', YP.woodLight, () {
        data.equip(weapon);
        widget.game.haptics.tap();
      });
    } else if (weapon.earnedBy != null) {
      // Story weapons are earned, never sold.
      action = Semantics(
        label: 'Locked. Clear Chapter ${weapon.earnedBy!.number} to earn it.',
        child: ExcludeSemantics(
          child: Text(
            'CLEAR\nCH. ${weapon.earnedBy!.number}',
            textAlign: TextAlign.center,
            style: YP.title(12, color: YP.ink).copyWith(shadows: []),
          ),
        ),
      );
    } else {
      action = _pill(
        '${weapon.cost}\nGOLD',
        data.canAfford(weapon) ? const Color(0xFFB8861E) : Colors.black38,
        () => _buy(weapon),
      );
    }
    return AnimatedContainer(
      duration: _motionDuration,
      curve: Curves.easeOutCubic,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [YP.parchment, YP.parchmentDark],
        ),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: equipped ? YP.gold : YP.woodDark,
          width: equipped ? 3 : 2,
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 60,
            height: 60,
            child: AnimatedScale(
              scale: equipped && _motionDuration != Duration.zero ? 1.06 : 1.0,
              duration: _motionDuration,
              curve: Curves.easeOutCubic,
              child: weapon.iconAsset != null
                  ? ArtImage(weapon.iconAsset!)
                  : Center(
                      child: Text(
                        weapon.emoji,
                        style: const TextStyle(fontSize: 36),
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  weapon.title.toUpperCase(),
                  style: YP.title(14, color: YP.ink).copyWith(shadows: []),
                ),
                const SizedBox(height: 2),
                Text(weapon.tagline, style: YP.body(12.5, color: YP.ink)),
                const SizedBox(height: 4),
                // Wraps onto two lines on narrow phones instead of overflowing.
                Wrap(
                  spacing: 10,
                  runSpacing: 2,
                  children: [
                    _rating('RATE', weapon.fireRating),
                    _rating('MESS', weapon.messRating),
                  ],
                ),
                if (_broke == weapon)
                  Text(
                    'Insufficient grease.',
                    style: YP.body(12, color: YP.blood),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          AnimatedSwitcher(
            duration: _motionDuration,
            child: KeyedSubtree(
              key: ValueKey((weapon, equipped, unlocked)),
              child: action,
            ),
            // Only the current action may receive taps during a crossfade.
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.center,
              children: [
                for (final old in previous)
                  IgnorePointer(child: ExcludeSemantics(child: old)),
                ?current,
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabs() {
    Widget tab(String label, bool selected, VoidCallback onTap) => Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: _motionDuration,
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? YP.gold : Colors.black26,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: YP.woodDark, width: 2),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: YP
                .title(15, color: selected ? YP.ink : YP.parchment)
                .copyWith(shadows: selected ? [] : null),
          ),
        ),
      ),
    );
    return Row(
      children: [
        tab(
          'WEAPONS',
          _tab == _Tab.weapons,
          () => setState(() => _tab = _Tab.weapons),
        ),
        const SizedBox(width: 6),
        tab('HATS', _tab == _Tab.hats, () => setState(() => _tab = _Tab.hats)),
        const SizedBox(width: 6),
        tab(
          'OUTFITS',
          _tab == _Tab.outfits,
          () => setState(() => _tab = _Tab.outfits),
        ),
      ],
    );
  }

  /// [hat] == null is Patty's classic cowboy hat (always available).
  Widget _hatRow(GameData data, Hat? hat) {
    final unlocked = hat == null || data.unlockedHats.contains(hat);
    final equipped = data.equippedHat == hat;
    final Widget action;
    if (equipped) {
      action = Text(
        'EQUIPPED',
        style: YP
            .title(12, color: const Color(0xFF3E7A1E))
            .copyWith(shadows: []),
      );
    } else if (unlocked) {
      action = _pill('EQUIP', YP.woodLight, () {
        data.equipHat(hat);
        widget.game.haptics.tap();
      });
    } else {
      action = const Icon(Icons.lock, color: Color(0xFF6B6B6B), size: 30);
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [YP.parchment, YP.parchmentDark],
        ),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: equipped ? YP.gold : YP.woodDark,
          width: equipped ? 3 : 2,
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            height: 64,
            child: hat == null
                ? const ArtImage('title_patty', fit: BoxFit.cover)
                : Opacity(
                    opacity: unlocked ? 1 : 0.55,
                    child: ArtImage(hat.icon),
                  ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (hat?.title ?? 'Classic Cowboy Hat').toUpperCase(),
                  style: YP.title(14, color: YP.ink).copyWith(shadows: []),
                ),
                const SizedBox(height: 2),
                Text(
                  hat?.requirement ??
                      'The original. Smells like gunpowder and fries.',
                  style: YP.body(12.5, color: YP.ink),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              action,
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: YP.woodDark,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('0 GOLD', style: YP.title(11, color: YP.gold)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _outfitRow(GameData data, Outfit outfit) {
    final unlocked = data.unlockedOutfits.contains(outfit);
    final equipped = data.equippedOutfit == outfit;
    final Widget action;
    if (equipped) {
      action = Text(
        'EQUIPPED',
        style: YP
            .title(12, color: const Color(0xFF3E7A1E))
            .copyWith(shadows: []),
      );
    } else if (unlocked) {
      action = _pill('EQUIP', YP.woodLight, () {
        data.equipOutfit(outfit);
        widget.game.haptics.tap();
      });
    } else {
      action = const Icon(Icons.lock, color: Color(0xFF6B6B6B), size: 30);
    }
    Widget portrait = const ArtImage('title_patty', fit: BoxFit.cover);
    if (outfit.tint != null) {
      portrait = ColorFiltered(
        colorFilter: ColorFilter.mode(outfit.tint!, BlendMode.modulate),
        child: portrait,
      );
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [YP.parchment, YP.parchmentDark],
        ),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: equipped ? YP.gold : YP.woodDark,
          width: equipped ? 3 : 2,
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            height: 64,
            child: Opacity(opacity: unlocked ? 1 : 0.55, child: portrait),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  outfit.title.toUpperCase(),
                  style: YP.title(14, color: YP.ink).copyWith(shadows: []),
                ),
                const SizedBox(height: 2),
                Text(outfit.requirement, style: YP.body(12.5, color: YP.ink)),
              ],
            ),
          ),
          const SizedBox(width: 6),
          action,
        ],
      ),
    );
  }

  Widget _accessoryRow(GameData data, AlienAccessory a) {
    final earned = data.accessoryEarned(a);
    final worn = data.alienAccessory == a;
    final Widget action;
    if (worn) {
      action = Text(
        'WEARING',
        style: YP
            .title(12, color: const Color(0xFF3E7A1E))
            .copyWith(shadows: []),
      );
    } else if (earned) {
      action = _pill('EQUIP', YP.woodLight, () {
        data.equipAccessory(a);
        widget.game.haptics.tap();
        setState(() {});
      });
    } else {
      action = const Icon(Icons.lock, color: Color(0xFF6B6B6B), size: 30);
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [YP.parchment, YP.parchmentDark],
        ),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: worn ? YP.gold : YP.woodDark,
          width: worn ? 3 : 2,
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            height: 48,
            child: Opacity(
              opacity: earned ? 1 : 0.5,
              child: const ArtImage('alien_think', fit: BoxFit.contain),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a.title.toUpperCase(),
                  style: YP.title(13, color: YP.ink).copyWith(shadows: []),
                ),
                Text(a.requirement, style: YP.body(12.5, color: YP.ink)),
              ],
            ),
          ),
          const SizedBox(width: 6),
          action,
        ],
      ),
    );
  }

  Widget _pill(String label, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: YP.ink, width: 1.5),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: YP.title(12, color: Colors.white),
        ),
      ),
    );
  }

  Widget _rating(String title, int value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            title,
            softWrap: false,
            overflow: TextOverflow.fade,
            style: YP.body(10.5, color: YP.ink),
          ),
        ),
        const SizedBox(width: 3),
        for (var i = 0; i < 5; i++)
          Container(
            width: 6,
            height: 6,
            margin: const EdgeInsets.only(right: 2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < value ? YP.blood : YP.ink.withValues(alpha: 0.2),
            ),
          ),
      ],
    );
  }
}

enum _Tab { weapons, hats, outfits }
