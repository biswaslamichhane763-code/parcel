import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parcel/daily_result.dart';
import 'package:parcel/daily_result_ui.dart';
import 'package:parcel/game.dart';
import 'package:parcel/hints.dart';
import 'package:parcel/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeShare implements DailyShareService {
  Uint8List? png;
  int textCalls = 0;
  bool failImage = false;

  @override
  Future<void> shareImage(
    Uint8List bytes,
    DailyResult result,
    Rect origin,
  ) async {
    if (failImage) throw StateError('image unavailable');
    png = bytes;
  }

  @override
  Future<void> shareText(DailyResult result, Rect origin) async {
    textCalls++;
  }
}

Future<void> _tapCell(WidgetTester tester, Level level, int x, int y) async {
  final board = find.byWidgetPredicate(
    (w) => w is CustomPaint && w.painter is BoardPainter,
  );
  await tester.ensureVisible(board);
  final cell = tester.getSize(board).width / level.width;
  await tester.tapAt(
    tester.getTopLeft(board) + Offset((x + .5) * cell, (y + .5) * cell),
  );
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('invalid drop and Undo do not erase committed move count', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'haptics': false, ..._wallet});
    final store = ProgressStore(await SharedPreferences.getInstance());
    final level = levels.first;
    final bar = level.parcels.firstWhere((p) => p.shape.length == 3);
    final single = level.parcels.first;
    final hintService = HintService(
      worker: (_) async => HintResult(
        HintKind.placement,
        parcelId: single.id,
        placement: const Placement(3, 3, 0),
      ),
    );
    const dateKey = '2026-12-04';
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          store: store,
          number: 1,
          daily: DailyDelivery(dateKey, level),
          hintService: hintService,
        ),
      ),
    );
    final tile = find.byWidgetPredicate(
      (w) => w is ParcelTile && w.parcel.id == bar.id,
    );
    await tester.ensureVisible(tile);
    await tester.tap(tile);
    await tester.pump();
    await _tapCell(tester, level, 3, 3);
    expect(store.loadDailyRun(dateKey).result.moves, 0);
    await _tapCell(tester, level, 0, 0);
    await tester.pumpAndSettle();
    await _tapCell(tester, level, 0, 0);
    await _tapCell(tester, level, 0, 1);
    await tester.pumpAndSettle();
    expect(store.loadDailyRun(dateKey).result.moves, 2);
    await tester.ensureVisible(find.text('Undo'));
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(store.loadDailyRun(dateKey).result.moves, 2);
    await tester.tap(find.text('Hint'));
    await tester.pumpAndSettle();
    expect(store.loadDailyRun(dateKey).result.hints, 1);
  });

  testWidgets('completion uses the session date after midnight', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'haptics': false, ..._wallet});
    final store = ProgressStore(await SharedPreferences.getInstance());
    final level = levels.first;
    const dateKey = '2026-12-04';
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          store: store,
          number: 1,
          daily: DailyDelivery(dateKey, level),
        ),
      ),
    );
    for (final parcel in level.parcels) {
      final tile = find.byWidgetPredicate(
        (w) => w is ParcelTile && w.parcel.id == parcel.id,
      );
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pump();
      final at = level.solution[parcel.id]!;
      for (var turn = 0; turn < at.turns; turn++) {
        await tester.ensureVisible(find.text('Rotate'));
        await tester.tap(find.text('Rotate'));
        await tester.pump();
      }
      await _tapCell(tester, level, at.x, at.y);
    }
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('Share Result'), findsOneWidget);
    final first = store.firstDailyResult(dateKey);
    expect(first?.dateKey, dateKey);
    expect(first?.moves, level.parcels.length);
    expect(store.isDailyComplete(dateKey), isTrue);
    await tester.tap(find.text('Share Result'));
    await tester.pumpAndSettle();
    expect(find.text('Daily result'), findsOneWidget);
    expect(find.text(dateKey), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Daily Delivery complete!'), findsOneWidget);
  });

  testWidgets('portrait card exports PNG and falls back to text on failure', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    const result = DailyResult(
      dateKey: '2026-December-very-long-date',
      elapsedMilliseconds: 123456789,
      moves: 987654321,
      hints: 12345,
    );
    final share = _FakeShare();
    await tester.pumpWidget(
      MaterialApp(
        home: DailyResultScreen(result: result, shareService: share),
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Share Result'));
    await tester.tap(find.text('Share Result'));
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 250)),
    );
    await tester.pumpAndSettle();
    expect(share.png, isNotNull);
    expect(share.png!.take(4).toList(), [137, 80, 78, 71]);
    expect(share.textCalls, 0);
    expect(find.text('Daily result'), findsOneWidget);
    expect(find.text('Share Result'), findsOneWidget);
    share.failImage = true;
    await tester.tap(find.text('Share Result'));
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 250)),
    );
    await tester.pumpAndSettle();
    expect(share.textCalls, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home reopens the first result while Daily replay starts fresh', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'haptics': false, ..._wallet});
    final store = ProgressStore(await SharedPreferences.getInstance());
    final daily = dailyDeliveryFor(DateTime.now());
    final first = DailyResult(
      dateKey: daily.dateKey,
      elapsedMilliseconds: 38000,
      moves: 22,
      hints: 3,
    );
    await store.finishDaily(daily.dateKey, result: first);
    await tester.pumpWidget(ParcelStackApp(store: store));
    await tester.ensureVisible(find.text('View first result'));
    await tester.tap(find.text('View first result'));
    await tester.pumpAndSettle();
    final firstScreen = tester.widget<DailyResultScreen>(
      find.byType(DailyResultScreen),
    );
    expect(firstScreen.result.moves, 22);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Daily Delivery'));
    await tester.tap(find.text('Daily Delivery'));
    await tester.pumpAndSettle();
    expect(find.text('0/${daily.level.parcels.length} packed'), findsOneWidget);
    expect(store.loadDailyRun(daily.dateKey).result.moves, 0);
    expect(store.firstDailyResult(daily.dateKey)?.toJson(), first.toJson());
  });
}

/// Hint, Rotate and Undo cost tokens, so tests start with plenty.
const _wallet = {
  'garage_state_v1':
      '{"balance":10000,"claims":[],"ownedPaint":["original"],'
      '"ownedWarehouse":["original"],"equippedPaint":"original",'
      '"equippedWarehouse":"original"}',
};
