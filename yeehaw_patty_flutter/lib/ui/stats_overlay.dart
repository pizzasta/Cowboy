import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../game/game_data.dart';
import '../game/yeehaw_game.dart';
import 'theme.dart';

/// The crooked, greasy "Employee of the Month" corkboard of absurd lifetime stats.
class StatsOverlay extends StatelessWidget {
  const StatsOverlay({super.key, required this.game});
  final YeehawGame game;

  @override
  Widget build(BuildContext context) {
    final data = game.data;
    String n(int v) => v.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
    final rows = [
      for (final s in Stat.values) (s.label.toUpperCase(), n(data.stat(s))),
      ('HIGHEST WAVE', n(data.highestWave)),
      ('HIGH SCORE', n(data.highScore)),
      ('CAREER RANK', data.employeeRank),
    ];
    return OverlayScaffold(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Transform.rotate(
            angle: -0.025, // hung crooked, obviously
            child: Container(
              width: 340,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: YP.wood,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: YP.woodDark, width: 6),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black87,
                    blurRadius: 20,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: CustomPaint(
                painter: _CorkPainter(),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
                  child: Column(
                    children: [
                      // Ribbon banner
                      Transform.rotate(
                        angle: 0.02,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [YP.parchment, YP.parchmentDark],
                            ),
                            border: Border.all(color: YP.woodDark, width: 2),
                          ),
                          child: Text(
                            'EMPLOYEE OF THE MONTH',
                            style: YP
                                .title(19, color: YP.ink)
                                .copyWith(shadows: []),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      // Polaroid
                      Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.topCenter,
                        children: [
                          Transform.rotate(
                            angle: 0.05,
                            child: Container(
                              decoration: const BoxDecoration(
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black54,
                                    blurRadius: 8,
                                    offset: Offset(2, 4),
                                  ),
                                ],
                              ),
                              child: const ArtImage(
                                'alvie_polaroid',
                                width: 150,
                              ),
                            ),
                          ),
                          const Positioned(
                            top: -6,
                            child: _Pin(color: Color(0xFFD9261A)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Pinned stat sheet
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Transform.rotate(
                            angle: -0.015,
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.fromLTRB(
                                14,
                                12,
                                14,
                                14,
                              ),
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Color(0xFFF4E8CC),
                                    Color(0xFFE3D2AA),
                                  ],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black45,
                                    blurRadius: 6,
                                    offset: Offset(1, 3),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Center(
                                    child: Text(
                                      'LIFETIME STATISTICS',
                                      style: YP
                                          .title(17, color: YP.ink)
                                          .copyWith(
                                            shadows: [],
                                            decoration:
                                                TextDecoration.underline,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  for (final (label, value) in rows)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 3,
                                      ),
                                      child: Row(
                                        children: [
                                          Text(
                                            '★ ',
                                            style: YP.body(14, color: YP.ink),
                                          ),
                                          Expanded(
                                            child: Text(
                                              '$label:',
                                              style: YP.body(13, color: YP.ink),
                                            ),
                                          ),
                                          Text(
                                            value,
                                            style: YP
                                                .title(15, color: YP.ink)
                                                .copyWith(shadows: []),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const Positioned(
                            top: -6,
                            left: 8,
                            child: _Pin(color: Color(0xFF2A6FD9)),
                          ),
                          // Grease stamp
                          Positioned(
                            right: 4,
                            bottom: -4,
                            child: Transform.rotate(
                              angle: -0.3,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: const Color(0x995A6A9A),
                                    width: 2.5,
                                  ),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  'GREASE',
                                  style: YP
                                      .title(14, color: const Color(0x995A6A9A))
                                      .copyWith(shadows: []),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              data.lastEmployeeReview,
              textAlign: TextAlign.center,
              style: YP.title(14),
            ),
          ),
          // The Handbook opens after the first shift.
          if (game.data.firstShiftDone)
            WoodButton(
              'EMPLOYEE HANDBOOK',
              onTap: () => showDialog<void>(
                context: context,
                builder: (_) => _EmployeeHandbook(game: game),
              ),
            ),
          const SizedBox(height: 22),
          WoodButton(
            'CLOSE',
            onTap: () => game.closeOverlay(YeehawGame.ovStats),
          ),
        ],
      ),
    );
  }
}

class _Pin extends StatelessWidget {
  const _Pin({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [Colors.white70, color],
          center: const Alignment(-0.4, -0.4),
        ),
        boxShadow: const [
          BoxShadow(color: Colors.black54, blurRadius: 3, offset: Offset(1, 2)),
        ],
      ),
    );
  }
}

/// Speckled cork texture.
class _CorkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFB98A56),
    );
    final rng = math.Random(7);
    final dark = Paint()..color = const Color(0x55603A1A);
    final light = Paint()..color = const Color(0x40F2D2A0);
    for (var i = 0; i < 900; i++) {
      final p = Offset(
        rng.nextDouble() * size.width,
        rng.nextDouble() * size.height,
      );
      canvas.drawCircle(
        p,
        rng.nextDouble() * 2.2 + 0.4,
        rng.nextBool() ? dark : light,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Read-only collection book backed by the existing offline save.
class _EmployeeHandbook extends StatelessWidget {
  const _EmployeeHandbook({required this.game});
  final YeehawGame game;

  static const entries = <(String, String, String, String)>[
    ('Enemies', 'target.classic', 'Classic Burger', 'The usual suspect.'),
    (
      'Enemies',
      'target.doubleBacon',
      'Double Bacon',
      'Foil is not a defense strategy.',
    ),
    ('Enemies', 'target.sliderBox', 'Slider Box', 'Three problems in one box.'),
    ('Enemies', 'target.miniSlider', 'Mini Slider', 'Small but irritating.'),
    (
      'Enemies',
      'target.ninetyNine',
      '99¢ Special',
      'You get what you pay for.',
    ),
    (
      'Enemies',
      'target.curlyFry',
      'Golden Curly Fry',
      'Fast, crispy, worth it.',
    ),
    ('Enemies', 'target.salad', 'Salad', 'Not the enemy. Allegedly.'),
    (
      'Enemies',
      'target.ghostPepper',
      'Ghost Pepper',
      'Questionable workplace stimulant.',
    ),
    (
      'Rare encounters',
      'event.linda',
      'Moo Mind Your Business',
      'You met Linda from Accounting.',
    ),
    (
      'Rare encounters',
      'event.linda.sunglasses',
      'Witness Protection',
      'No comment.',
    ),
    (
      'Rare encounters',
      'event.linda.fever',
      'Udderly Suspicious',
      'Gravity is optional.',
    ),
    (
      'Rare encounters',
      'event.linda.ten_taps',
      'Beef With the Supplier',
      'Ten taps. Still no answers.',
    ),
    (
      'Rare encounters',
      'event.ufo',
      'First Contact',
      'One burger reported missing.',
    ),
    (
      'Rare encounters',
      'event.burger_funeral',
      'Burger Funeral',
      'Please respect the family.',
    ),
    (
      'Rare encounters',
      'event.golden_bun',
      'Golden Bun',
      'Accounting is concerned.',
    ),
    (
      'Rare encounters',
      'event.golden_bun_caught',
      'Golden Bun Captured',
      'Bonus successfully collected.',
    ),
    (
      'Rare encounters',
      'event.vending',
      'Mechanical Failure',
      'Earn tokens. Tap three times.',
    ),
    ('Secret bosses', 'boss.secret.1', 'Burger Cartel', 'Bodyguards first.'),
    (
      'Secret bosses',
      'boss.secret.1.defeated',
      'Cartel Defeated',
      'Protection racket closed.',
    ),
    (
      'Secret bosses',
      'boss.secret.2',
      'Drive-Thru Demon',
      'Keep your receipt.',
    ),
    (
      'Secret bosses',
      'boss.secret.2.defeated',
      'Demon Defeated',
      'Order canceled.',
    ),
    (
      'Secret bosses',
      'boss.secret.3',
      'FDA Violation',
      'Failed every inspection.',
    ),
    (
      'Secret bosses',
      'boss.secret.3.defeated',
      'Violation Defeated',
      'Case closed.',
    ),
    (
      'Rare encounters',
      'event.walkout',
      'Employee Walkout',
      'Mandatory burger break.',
    ),
    (
      'Rare encounters',
      'event.snitch',
      'Burger Snitch',
      'Management has secrets.',
    ),
    (
      'Rare encounters',
      'event.witness',
      'Witness Protection Burger',
      'Definitely not a burger.',
    ),
    (
      'Rare encounters',
      'event.witness_found',
      'Cover Blown',
      'The mustache fooled nobody.',
    ),
    (
      'Rare encounters',
      'event.alvie_tip',
      'Alvie’s Tip Jar',
      'Do not get used to it.',
    ),
    (
      'Classified documents',
      'document.snitch',
      'Classified Testimony',
      'Management ordered the extra pickles.',
    ),
    (
      'Awards',
      'award.employee_month',
      'Employee of the Month',
      'Perfect order. No complaints.',
    ),
    ('Property damage', 'scenery.cactus', 'Cactus', 'It had a family.'),
    (
      'Property damage',
      'scenery.sign',
      'Road Sign',
      'Directions no longer available.',
    ),
    (
      'Property damage',
      'scenery.window',
      'Window',
      'Maintenance has been notified.',
    ),
    (
      'Property damage',
      'scenery.tumbleweed',
      'Resting Tumbleweed',
      'It was napping.',
    ),
    (
      'Property damage',
      'scenery.barrel',
      'Sauce Barrel',
      'Cleanup on every aisle.',
    ),
    (
      'Property damage',
      'scenery.vehicle',
      'Abandoned Pickup',
      'Delivery canceled.',
    ),
    (
      'Roadside collectibles',
      'collectible.luckySpur',
      'Lucky Spur',
      'Found at the Drive-Thru.',
    ),
    (
      'Roadside collectibles',
      'collectible.goldenSpork',
      'Golden Spork',
      'Found at the Drive-Thru.',
    ),
    (
      'Roadside collectibles',
      'collectible.gasCoupon',
      '1987 Gas Coupon',
      'Found at the Gas Station.',
    ),
    (
      'Roadside collectibles',
      'collectible.fuzzyDice',
      'Fuzzy Dice',
      'Found at the Gas Station.',
    ),
    (
      'Roadside collectibles',
      'collectible.blueRibbon',
      'Blue Ribbon (Pickle Category)',
      'Found at the County Fair.',
    ),
    (
      'Roadside collectibles',
      'collectible.cornDogStick',
      'Commemorative Corn Dog Stick',
      'Found at the County Fair.',
    ),
    (
      'Classified documents',
      'document.supplier_memo',
      'Unauthorized Extra Pickles Order',
      'Linda: stop putting extra pickles on Order 001.',
    ),
    (
      'Classified documents',
      'document.linda.ranch',
      'Missing Ranch Investigation',
      '400 gallons unaccounted for.',
    ),
    (
      'Classified documents',
      'document.linda.supplier',
      'Confidential Burger Supplier Agreement',
      'Patties may become sentient "at their own risk."',
    ),
    (
      'Classified documents',
      'document.linda.experiments',
      'Unapproved Patty Experiments',
      'Batch 8 developed legs.',
    ),
    (
      'Classified documents',
      'document.linda.complaint',
      'Employee Complaint Form',
      'Complainant: Alvie. No raise.',
    ),
    (
      'Classified documents',
      'document.linda.discrepancy',
      'Accounting Discrepancy Report',
      'Pickle budget exceeded by 9,000%.',
    ),
    (
      'Awards',
      'award.creative_accounting',
      'Creative Accounting',
      'Linda dropped a folder. Oops.',
    ),
    (
      'Classified documents',
      'document.boss_1',
      'Protection Invoice',
      'Cartel paid in expired coupons.',
    ),
    (
      'Classified documents',
      'document.boss_2',
      'Drive-Thru Incident Report',
      'The intercom answered itself.',
    ),
    (
      'Classified documents',
      'document.boss_3',
      'Inspection Report',
      'Experimental patties were never approved.',
    ),
    (
      'Classified documents',
      'vending.expired_coupon',
      'Expired Coupon',
      'Evidence of suspicious accounting.',
    ),
    (
      'Classified documents',
      'vending.mystery_receipt',
      'Mystery Receipt',
      'Supplier name redacted.',
    ),
    ('Endings', 'ending.justice', 'Justice Was Served', 'The original order.'),
    (
      'Endings',
      'ending.healthy',
      'Healthy Choices',
      'A controversial career change.',
    ),
    ('Endings', 'ending.alvie', 'Alvie Takes Over', 'New management.'),
    ('Endings', 'ending.flawless', 'Flawless Order', 'Not a single complaint.'),
    (
      'Endings',
      'ending.corporate',
      'Linda Was Corporate',
      'You are all getting written up.',
    ),
    (
      'Endings',
      'ending.mothership',
      'The Final Pickle',
      'Yeehaw Patty will return.',
    ),
    (
      'Shift records',
      'shift.blackFriday',
      'Black Friday',
      'Double spawn rate.',
    ),
    (
      'Shift records',
      'shift.understaffed',
      'Understaffed',
      'One hat. Good luck.',
    ),
    (
      'Shift records',
      'shift.budgetCuts',
      'Budget Cuts',
      'Starter weapon only.',
    ),
    ('Shift records', 'shift.extraGreasy', 'Extra Greasy', 'Faster enemies.'),
    (
      'Shift records',
      'shift.noRefunds',
      'No Refunds',
      'No healing of any kind.',
    ),
    (
      'Shift records',
      'shift.employeeAppreciation',
      'Employee Appreciation Day',
      'Double gold.',
    ),
    (
      'Shift records',
      'shift.oshaNightmare',
      'OSHA Nightmare',
      'Safety briefing canceled.',
    ),
    (
      'Rare encounters',
      'event.ufo.variant',
      'Take Me to Your Manager',
      'That burger did NOT cooperate.',
    ),
    (
      'Rare encounters',
      'event.ufo.fever',
      'Unidentified Frying Object',
      'An upside-down UFO in a fever dream.',
    ),
    (
      'Rare encounters',
      'event.ufo.linda',
      'Udder Space',
      'They tried to take Linda. She was not impressed.',
    ),
    (
      'Awards',
      'award.percussive_maintenance',
      'Percussive Maintenance',
      'The vending machine paid out.',
    ),
    (
      'Awards',
      'award.questionable_purchase',
      'Questionable Purchase',
      'An expired coupon.',
    ),
    (
      'Awards',
      'award.jackpot_justice',
      'Jackpot Justice',
      'The rare vending jackpot.',
    ),
    (
      'Awards',
      'award.loyal_customer',
      'Loyal Customer',
      'Used the vending machine 10 times.',
    ),
    (
      'Awards',
      'award.property_damage',
      'Property Damage',
      'Destroyed your first object.',
    ),
    (
      'Awards',
      'award.insurance_nightmare',
      'Insurance Nightmare',
      'Destroyed 25 objects.',
    ),
    (
      'Awards',
      'award.financial_liability',
      'Financial Liability',
      'Destroyed 100 objects.',
    ),
    (
      'Awards',
      'award.not_my_truck',
      'Not My Truck',
      'Destroyed the abandoned pickup.',
    ),
    (
      'Awards',
      'award.extra_ketchup',
      'Extra Ketchup',
      '3 burgers with 1 barrel.',
    ),
    (
      'Awards',
      'award.fairground_menace',
      'Fairground Menace',
      'Destroyed 5 things at the County Fair.',
    ),
    ('Awards', 'award.road_trip', 'Road Trip', 'Visited all three locations.'),
    (
      'Awards',
      'award.chapter_motel',
      'Checked Out',
      'Cleared Chapter 5: the Motel.',
    ),
    (
      'Awards',
      'award.chapter_grocery',
      'Price Check',
      'Cleared Chapter 6: the Grocery Store.',
    ),
    (
      'Awards',
      'award.chapter_area57',
      'Need to Know',
      'Cleared Chapter 7: Area 57.',
    ),
    (
      'Awards',
      'award.chapter_factory',
      'Quality Control',
      'Cleared Chapter 8: the Burger Factory.',
    ),
    (
      'Awards',
      'award.chapter_corporate',
      'Hostile Takeover',
      'Cleared Chapter 9: Corporate.',
    ),
    (
      'Awards',
      'award.linda_whole_time',
      'It Was Linda the Whole Time',
      'She signs the paychecks. She denied the raises.',
    ),
    (
      'Awards',
      'award.chapter_mothership',
      'Contained',
      'Cleared Chapter 10: the Mothership. Story complete. (For now.)',
    ),
    (
      'Awards',
      'award.no_lifeguard',
      'No Lifeguard on Duty',
      'A secret at the Motel.',
    ),
    (
      'Awards',
      'award.tampering',
      'Tampering With Evidence',
      'A secret at Area 57.',
    ),
    (
      'Awards',
      'award.restructuring',
      'Restructuring',
      'A secret at Corporate.',
    ),
    (
      'Awards',
      'award.unpaid_internship',
      'Unpaid Internship',
      'A secret at Corporate.',
    ),
    (
      'Locations',
      'location.fastFoodRestaurant',
      'The Drive-Thru',
      'Where it all started.',
    ),
    (
      'Locations',
      'location.gasStation',
      'The Abandoned Gas Station',
      'Last gas for 400 miles.',
    ),
    (
      'Locations',
      'location.countyFair',
      'The County Fair',
      'Funnel cake. Ferris wheel. Fury.',
    ),
    (
      'Locations',
      'location.motel',
      'The Roadside Motel',
      'I\'ve seen better accommodations behind a dumpster.',
    ),
    (
      'Locations',
      'location.grocery',
      'The Grocery Store',
      'Attention shoppers. Management has given up.',
    ),
    (
      'Locations',
      'location.area57',
      'Area 57',
      'Absolutely nothing suspicious.',
    ),
    (
      'Locations',
      'location.factory',
      'The Burger Factory',
      'Where the burgers come from. Hairnets required.',
    ),
    (
      'Locations',
      'location.corporate',
      'Corporate Headquarters',
      'Corporate wants a word.',
    ),
    (
      'Locations',
      'location.mothership',
      'Area 58: The Mothership',
      'The building was a spaceship the whole time.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final found = game.data.save.handbookDiscoveries.toSet()
      ..addAll(game.data.save.unlockedEndings.map((e) => 'ending.$e'));
    final count = entries.where((e) => found.contains(e.$2)).length;
    final groups = entries.map((e) => e.$1).toSet();
    return Dialog(
      backgroundColor: YP.parchment,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('EMPLOYEE HANDBOOK', style: YP.title(23, color: YP.ink)),
            Text(
              '$count / ${entries.length} discovered • ${(count * 100 / entries.length).round()}%',
              style: YP.body(14, color: YP.ink),
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(value: count / entries.length),
            const SizedBox(height: 8),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final group in groups) ...[
                    Padding(
                      padding: const EdgeInsets.only(top: 12, bottom: 6),
                      child: Text(
                        group.toUpperCase(),
                        style: YP.title(16, color: YP.ink),
                      ),
                    ),
                    for (final e in entries.where((e) => e.$1 == group))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          found.contains(e.$2)
                              ? '✓ ${e.$3}\n    ${e.$4}'
                              : '▧ CLASSIFIED — undiscovered',
                          style: YP.body(13, color: YP.ink),
                        ),
                      ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            WoodButton('CLOSE', onTap: () => Navigator.of(context).pop()),
          ],
        ),
      ),
    );
  }
}
