import 'package:material_ui/material_ui.dart' hide Badge;

import '../game/game_data.dart';
import '../game/sound_manager.dart';
import '../game/yeehaw_game.dart';
import 'theme.dart';

/// The Greasy Gold Weapon Shop.
class WeaponShopOverlay extends StatefulWidget {
  const WeaponShopOverlay({super.key, required this.game});
  final YeehawGame game;

  @override
  State<WeaponShopOverlay> createState() => _WeaponShopOverlayState();
}

class _WeaponShopOverlayState extends State<WeaponShopOverlay> {
  Weapon? _broke;

  void _buy(Weapon weapon) {
    final data = widget.game.data;
    final wasLocked = !data.isUnlocked(weapon);
    if (data.purchase(weapon)) {
      setState(() => _broke = null);
      widget.game.haptics.success();
      if (wasLocked) {
        widget.game.sound.play(Sfx.alvieMeow); // Alvie approves of the purchase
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
    return OverlayScaffold(
      dim: 0.8,
      child: WoodPanel(
        title: 'WEAPON SHOP',
        child: ListenableBuilder(
          listenable: data,
          builder: (context, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ArtImage('gold_sacks', height: 60),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const ArtImage('icon_greasy_gold', width: 24, height: 24),
                  const SizedBox(width: 6),
                  Text(
                    '${data.greasyGold} GREASY GOLD',
                    style: YP.title(18, color: YP.gold),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (final weapon in Weapon.values) _row(data, weapon),
              Text(
                'All sales final. Like your life choices.',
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
    } else {
      action = _pill(
        '${weapon.cost}\nGOLD',
        data.canAfford(weapon) ? const Color(0xFFB8861E) : Colors.black38,
        () => _buy(weapon),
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
            width: 60,
            height: 60,
            child: weapon.iconAsset != null
                ? ArtImage(weapon.iconAsset!)
                : Center(
                    child: Text(
                      weapon.emoji,
                      style: const TextStyle(fontSize: 36),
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
                Text(weapon.tagline, style: YP.body(11, color: YP.ink)),
                const SizedBox(height: 4),
                Row(
                  children: [
                    _rating('RATE', weapon.fireRating),
                    const SizedBox(width: 10),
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
      children: [
        Text(title, style: YP.body(9, color: YP.ink)),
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
