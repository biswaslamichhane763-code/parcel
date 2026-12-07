import 'package:flutter_test/flutter_test.dart';
import 'package:parcel/endless.dart';
import 'package:parcel/game.dart';
import 'package:parcel/garage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'first completions reward once and preserve separate progress',
    () async {
      SharedPreferences.setMockInitialValues({'unlocked': 11});
      final prefs = await SharedPreferences.getInstance();
      final progress = ProgressStore(prefs);
      expect(await progress.finish(levels.first), 20);
      expect(await progress.finish(levels.first), 0);
      expect(await progress.finishSpecial(1), 30);
      expect(await progress.finishSpecial(1), 0);
      expect(await progress.finishDailyWithReward('2026-12-05'), 25);
      expect(await progress.finishDailyWithReward('2026-12-05'), 0);
      expect(progress.garage.state.balance, 75);
      expect(progress.completed, contains(1));
      expect(progress.specialCompleted, contains(1));
      expect(progress.isDailyComplete('2026-12-05'), isTrue);
    },
  );

  test('rewarded ads pay out up to the daily cap', () async {
    SharedPreferences.setMockInitialValues({});
    final garage = GarageStore.forPreferences(
      await SharedPreferences.getInstance(),
    );
    final day = DateTime(2026, 12, 7);
    for (var i = 0; i < GarageStore.adsPerDay; i++) {
      expect(await garage.awardRewardedAd(day), GarageStore.adReward);
    }
    expect(garage.adsLeftToday(day), 0);
    expect(await garage.awardRewardedAd(day), 0);
    expect(garage.adsLeftToday(DateTime(2026, 12, 8)), GarageStore.adsPerDay);
    expect(garage.state.balance, GarageStore.adReward * GarageStore.adsPerDay);
  });

  test('legacy progress migrates once without changing saves', () async {
    SharedPreferences.setMockInitialValues({
      'completed': ['1', '2'],
      'special_completed': ['1'],
      'daily_completed': ['2026-12-04'],
      'endless_best': 1000,
      'unlocked': 11,
    });
    final prefs = await SharedPreferences.getInstance();
    final garage = GarageStore.forPreferences(prefs);
    await garage.ensureMigrated();
    expect(garage.state.balance, 175);
    expect(garage.state.claims.length, 6);
    await garage.ensureMigrated();
    expect(garage.state.balance, 175);
    expect(ProgressStore(prefs).completed, {1, 2});
    expect(EndlessStore(prefs).best, 1000);
  });

  test(
    'one move claims every new endless milestone, undo cannot repeat it',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final garage = GarageStore.forPreferences(prefs);
      expect(await garage.awardEndless(2600), 120);
      expect(await garage.awardEndless(0), 0);
      expect(await garage.awardEndless(2600), 0);
      expect(await garage.awardEndless(5000), 40);
      expect(garage.state.balance, 160);
    },
  );

  test(
    'insufficient funds, duplicate buy, equip and restart restore',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final garage = GarageStore.forPreferences(prefs);
      expect(
        await garage.buy(truckPaints[1], paint: true),
        GaragePurchaseResult.insufficientFunds,
      );
      for (var i = 0; i < 5; i++) {
        await garage.awardDaily(
          '2026-12-${(i + 1).toString().padLeft(2, '0')}',
        );
      }
      final purchases = await Future.wait([
        garage.buy(truckPaints[1], paint: true),
        garage.buy(truckPaints[1], paint: true),
      ]);
      expect(purchases, contains(GaragePurchaseResult.bought));
      expect(purchases, contains(GaragePurchaseResult.busy));
      expect(garage.state.balance, 25);
      expect(garage.state.equippedPaint, 'midnight');
      await garage.equip(truckPaints.first, paint: true);
      expect(garage.state.equippedPaint, 'original');
      await garage.equip(truckPaints[1], paint: true);
      final saved = prefs.getString(GarageStore.storageKey)!;
      SharedPreferences.setMockInitialValues({GarageStore.storageKey: saved});
      final reopened = GarageStore.forPreferences(
        await SharedPreferences.getInstance(),
      );
      expect(reopened.state.equippedPaint, 'midnight');
      expect(reopened.state.ownedPaint, contains('midnight'));
      expect(reopened.state.balance, 25);
    },
  );
}
