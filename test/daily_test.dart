import 'package:flutter_test/flutter_test.dart';
import 'package:parcel/game.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('daily pool has thirty valid winning layouts', () {
    expect(dailyPool, hasLength(30));
    for (final level in dailyPool) {
      expect(level.solution.length, level.parcels.length);
      expect(
        isLayoutValid(level, level.solution),
        isTrue,
        reason: 'Daily puzzle ${level.number} is invalid',
      );
    }
  });

  test('same local date is stable and consecutive days rotate', () {
    final morning = dailyDeliveryFor(DateTime(2026, 12, 3, 8));
    final evening = dailyDeliveryFor(DateTime(2026, 12, 3, 23));
    final tomorrow = dailyDeliveryFor(DateTime(2026, 12, 4, 0, 1));
    expect(morning.dateKey, '2026-12-03');
    expect(evening.dateKey, morning.dateKey);
    expect(evening.level.number, morning.level.number);
    expect(tomorrow.level.number, isNot(morning.level.number));
    for (var day = 0; day < 60; day++) {
      final a = dailyDeliveryFor(DateTime(2026, 1, 1 + day));
      final b = dailyDeliveryFor(DateTime(2026, 1, 2 + day));
      expect(a.level.number, isNot(b.level.number));
    }
  });

  test('daily saves restore separately; rollover starts a new board', () async {
    SharedPreferences.setMockInitialValues({});
    final store = ProgressStore(await SharedPreferences.getInstance());
    final today = dailyDeliveryFor(DateTime(2026, 12, 3));
    final tomorrow = dailyDeliveryFor(DateTime(2026, 12, 4));
    final campaign = Puzzle(levels.first);
    campaign.place(campaign.level.parcels.first.id, const Placement(0, 0, 0));
    await store.savePuzzle(campaign);
    final daily = Puzzle(today.level);
    final parcel = daily.level.parcels.first;
    daily.place(parcel.id, today.level.solution[parcel.id]!);
    await store.saveDailyPuzzle(today.dateKey, daily);
    expect(store.dailySessionDate, today.dateKey);
    expect(store.loadDailyLayout(today.dateKey, today.level), hasLength(1));
    expect(store.loadDailyLayout(tomorrow.dateKey, tomorrow.level), isEmpty);
    expect(store.loadLayout(levels.first), hasLength(1));
    expect(store.activeLevel, 1);
  });

  test(
    'after-midnight finish credits session date once and keeps campaign',
    () async {
      SharedPreferences.setMockInitialValues({});
      final store = ProgressStore(await SharedPreferences.getInstance());
      await store.finish(levels.first);
      final session = dailyDeliveryFor(DateTime(2026, 12, 3, 23, 59));
      final afterMidnight = dailyDeliveryFor(DateTime(2026, 12, 4, 0, 1));
      expect(await store.finishDaily(session.dateKey), isTrue);
      expect(await store.finishDaily(session.dateKey), isFalse);
      expect(store.isDailyComplete(session.dateKey), isTrue);
      expect(store.isDailyComplete(afterMidnight.dateKey), isFalse);
      expect(store.unlocked, 2);
      expect(store.completed, contains(1));
    },
  );
}
