import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:yeehaw_patty/game/employee_career.dart';
import 'package:yeehaw_patty/game/game_data.dart';
import 'package:yeehaw_patty/game/save_manager.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<GameData> fresh({int gold = 0}) async {
    SharedPreferences.setMockInitialValues({SaveManager.kGold: gold});
    final data = await GameData.forTest();
    addTearDown(data.dispose);
    return data;
  }

  test('career ranks keep their thresholds', () {
    expect(EmployeeCareer.rank(0), 'TRAINEE');
    expect(EmployeeCareer.rank(99), 'TRAINEE');
    expect(EmployeeCareer.rank(100), 'FRY COOK');
    expect(EmployeeCareer.rank(2499), 'ASSISTANT MANAGER');
    expect(EmployeeCareer.rank(10000), 'LEGENDARY OUTLAW');
    expect(EmployeeCareer.nextRank(120), (500, 'SHIFT LEAD'));
    expect(EmployeeCareer.nextRank(10000), isNull);
  });

  test('receipt points at an affordable weapon first', () async {
    final data = await fresh(gold: Weapon.ketchupCannon.cost);
    expect(data.nextGoal(), 'THE KETCHUP CANNON: AFFORDABLE NOW');
  });

  test('receipt names the closest goal with an exact count', () async {
    final data = await fresh();
    data.bump(Stat.burgersBlasted, 90);
    // 90/100 burgers beats 0/50 gold and 0/5 waves.
    expect(data.nextGoal(), endsWith('IN 10 BURGERS'));
  });

  test('every goal line fits the receipt', () async {
    final data = await fresh();
    for (final burgers in [0, 60, 300, 800, 2000, 9000]) {
      data.bump(Stat.burgersBlasted, burgers);
      final line = 'NEXT: ${data.nextGoal()}';
      expect(line.length, lessThanOrEqualTo(64), reason: line);
    }
  });
}
