import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:parcel/daily_result.dart';
import 'package:parcel/daily_result_ui.dart';
import 'package:parcel/game.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('timer pauses, resumes, and keeps committed counts', () {
    var now = Duration.zero;
    final run = DailyRun('2026-12-05', clock: () => now);
    run.resume();
    now += const Duration(seconds: 7);
    run.recordMove();
    run.recordMove();
    run.recordHint();
    run.pause();
    now += const Duration(seconds: 30);
    expect(run.result.elapsedMilliseconds, 7000);
    expect(run.result.moves, 2);
    expect(run.result.hints, 1);
    run.resume();
    now += const Duration(seconds: 5);
    expect(run.result.elapsedMilliseconds, 12000);
    expect(run.result.formattedTime, '00:12');
  });

  test('first result survives replay and store reconstruction', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = ProgressStore(prefs);
    const first = DailyResult(
      dateKey: '2026-12-04',
      elapsedMilliseconds: 63400,
      moves: 14,
      hints: 2,
    );
    const replay = DailyResult(
      dateKey: '2026-12-04',
      elapsedMilliseconds: 25000,
      moves: 9,
      hints: 0,
    );
    expect(await store.finishDaily(first.dateKey, result: first), isTrue);
    expect(await store.finishDaily(replay.dateKey, result: replay), isFalse);
    final reopened = ProgressStore(await SharedPreferences.getInstance());
    expect(reopened.firstDailyResult(first.dateKey)?.toJson(), first.toJson());
    expect(reopened.isDailyComplete(first.dateKey), isTrue);
  });

  test('run counters survive reopening and keep their starting date', () async {
    SharedPreferences.setMockInitialValues({});
    final store = ProgressStore(await SharedPreferences.getInstance());
    final dateKey = '2026-12-04';
    final puzzle = Puzzle(levels.first);
    var now = Duration.zero;
    final run = DailyRun(dateKey, clock: () => now)..resume();
    now += const Duration(seconds: 13);
    run.recordMove();
    run.recordHint();
    run.pause();
    await store.saveDailyPuzzle(dateKey, puzzle, run: run);
    final restored = ProgressStore(
      await SharedPreferences.getInstance(),
    ).loadDailyRun(dateKey, clock: () => now);
    expect(restored.result.dateKey, dateKey);
    expect(restored.result.elapsedMilliseconds, 13000);
    expect(restored.result.moves, 1);
    expect(restored.result.hints, 1);
    restored.resume();
    now += const Duration(seconds: 2);
    restored.pause();
    await store.finishDaily(dateKey, result: restored.result);
    expect(store.firstDailyResult(dateKey)?.elapsedMilliseconds, 15000);
  });

  test('cache deletes old exports but retains an active share', () async {
    final temp = await Directory.systemTemp.createTemp('parcel-result-test-');
    try {
      final folder = Directory(
        '${temp.path}${Platform.pathSeparator}parcel_stack_shares',
      )..createSync();
      final old = File('${folder.path}${Platform.pathSeparator}old.png')
        ..writeAsBytesSync([1]);
      final active = File('${folder.path}${Platform.pathSeparator}active.png')
        ..writeAsBytesSync([2]);
      final now = DateTime(2026, 12, 5);
      old.setLastModifiedSync(now.subtract(const Duration(days: 3)));
      active.setLastModifiedSync(now.subtract(const Duration(days: 3)));
      DailyExportCache.activePaths.add(active.path);
      final exported = await DailyExportCache(
        temp,
        now: () => now,
      ).write(Uint8List.fromList([137, 80, 78, 71]), '2026-12-05');
      expect(await old.exists(), isFalse);
      expect(await active.exists(), isTrue);
      expect(await exported.exists(), isTrue);
      DailyExportCache.activePaths.remove(active.path);
    } finally {
      await temp.delete(recursive: true);
    }
  });
}
