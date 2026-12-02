import 'package:flutter_test/flutter_test.dart';
import 'package:yeehaw_patty/game/yeehaw_game.dart';

void main() {
  String line(
    DeathCause cause, {
    bool blind = false,
    bool greedy = false,
    String? thrown,
    bool first = false,
  }) => YeehawGame.fatalLine(
    cause: cause,
    wave: 4,
    blind: blind,
    greedy: greedy,
    thrown: thrown,
    firstShift: first,
    time: DateTime(2026, 1, 1, 21, 5),
  );

  test('the death is one sentence-ish line, never a stat dump', () {
    for (final cause in DeathCause.values) {
      for (final blind in [false, true]) {
        for (final greedy in [false, true]) {
          final l = line(cause, blind: blind, greedy: greedy);
          expect(l, isNotEmpty);
          // If it needs a comma and a moral, it's too long.
          expect(l.length, lessThan(40), reason: l);
          expect(l.contains(','), isFalse, reason: l);
          expect(l.contains('\n'), isFalse);
        }
      }
    }
  });

  test('it is written from how she actually died', () {
    expect(line(DeathCause.salad), contains('salad'));
    expect(
      line(DeathCause.salad, first: true),
      'There was one salad. She shot it.',
    );
    expect(
      line(DeathCause.classic, blind: true).toLowerCase(),
      contains('ranch'),
    );
    expect(line(DeathCause.doubleBacon, greedy: true), contains('Supersize'));
    expect(line(DeathCause.customer, thrown: 'thrown_fries'), contains('fry'));
    expect(line(DeathCause.boss), contains("Manager's Special"));
    expect(line(DeathCause.slider), contains('sliders'));
    expect(line(DeathCause.shotCustomer), contains('customer'));
  });

  test('the customer is the second salad: it beats greed and ranch too', () {
    expect(
      line(DeathCause.shotCustomer, blind: true, greedy: true),
      contains('customer'),
    );
  });

  test('the salad rule always wins', () {
    // Even blind and greedy, shooting a salad is what killed her.
    expect(
      line(DeathCause.salad, blind: true, greedy: true),
      contains('salad'),
    );
  });
}
