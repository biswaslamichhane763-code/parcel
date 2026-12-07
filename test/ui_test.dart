import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parcel/game.dart';
import 'package:parcel/hints.dart';
import 'package:parcel/home_fx.dart';
import 'package:parcel/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('home opens the first level and settings saves haptics', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = ProgressStore(await SharedPreferences.getInstance());
    await tester.pumpWidget(ParcelStackApp(store: store));
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Haptics'), findsOneWidget);
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    expect(store.haptics, isFalse);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PlayButton));
    await tester.pumpAndSettle();
    expect(find.text('Level 1'), findsOneWidget);
  });

  testWidgets('first two levels can be packed through the touch UI', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'haptics': false, ..._wallet});
    final store = ProgressStore(await SharedPreferences.getInstance());
    await tester.pumpWidget(ParcelStackApp(store: store));
    await tester.tap(find.byType(PlayButton));
    await tester.pumpAndSettle();
    for (var n = 1; n <= 2; n++) {
      final level = levels[n - 1];
      for (var i = 0; i < level.parcels.length; i++) {
        final parcel = level.parcels[i];
        final tile = find
            .byWidgetPredicate(
              (w) => w is ParcelTile && w.parcel.id == parcel.id,
            )
            .first;
        await tester.ensureVisible(tile);
        await tester.tap(tile);
        await tester.pump();
        final at = level.solution[parcel.id]!;
        for (var turn = 0; turn < at.turns; turn++) {
          await tester.ensureVisible(find.text('Rotate'));
          await tester.tap(find.text('Rotate'));
          await tester.pump();
        }
        final board = find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is BoardPainter,
        );
        await tester.ensureVisible(board);
        final topLeft = tester.getTopLeft(board);
        final cell = tester.getSize(board).width / level.width;
        await tester.tapAt(
          topLeft + Offset((at.x + .5) * cell, (at.y + .5) * cell),
        );
        await tester.pump();
        expect(
          find.text('${i + 1}/${level.parcels.length} packed'),
          findsOneWidget,
          reason: 'Level $n parcel ${parcel.id} did not land',
        );
      }
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.text('Delivery complete!'), findsOneWidget);
      if (n == 1) {
        await tester.tap(find.text('Next Level'));
        await tester.pumpAndSettle();
        expect(find.text('Level 2'), findsOneWidget);
      }
    }
    expect(store.unlocked, 3);
  });

  testWidgets('reopening Play restores an unfinished board', (tester) async {
    SharedPreferences.setMockInitialValues({'haptics': false, ..._wallet});
    final store = ProgressStore(await SharedPreferences.getInstance());
    await tester.pumpWidget(ParcelStackApp(store: store));
    await tester.tap(find.byType(PlayButton));
    await tester.pumpAndSettle();
    final level = levels.first;
    final parcel = level.parcels.first;
    final at = level.solution[parcel.id]!;
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is ParcelTile && w.parcel.id == parcel.id,
      ),
    );
    await tester.pump();
    for (var turn = 0; turn < at.turns; turn++) {
      await tester.ensureVisible(find.text('Rotate'));
      await tester.tap(find.text('Rotate'));
      await tester.pump();
    }
    final board = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is BoardPainter,
    );
    await tester.ensureVisible(board);
    final topLeft = tester.getTopLeft(board);
    final cell = tester.getSize(board).width / level.width;
    await tester.tapAt(
      topLeft + Offset((at.x + .5) * cell, (at.y + .5) * cell),
    );
    await tester.pumpAndSettle();
    expect(find.text('1/4 packed'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      ParcelStackApp(
        store: ProgressStore(await SharedPreferences.getInstance()),
      ),
    );
    await tester.tap(find.byType(PlayButton));
    await tester.pumpAndSettle();
    expect(find.text('1/4 packed'), findsOneWidget);
  });

  testWidgets('daily completion badges home and replay stays a single credit', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'haptics': false, ..._wallet});
    final store = ProgressStore(await SharedPreferences.getInstance());
    await store.finish(levels.first);
    final daily = dailyDeliveryFor(DateTime.now());
    await tester.pumpWidget(ParcelStackApp(store: store));
    await tester.tap(find.text('Daily Delivery'));
    await tester.pumpAndSettle();
    expect(find.text('Daily • ${daily.dateKey}'), findsOneWidget);
    expect(find.text('Hint'), findsOneWidget);
    for (var i = 0; i < daily.level.parcels.length; i++) {
      final parcel = daily.level.parcels[i];
      final tile = find
          .byWidgetPredicate((w) => w is ParcelTile && w.parcel.id == parcel.id)
          .first;
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pump();
      final at = daily.level.solution[parcel.id]!;
      for (var turn = 0; turn < at.turns; turn++) {
        await tester.ensureVisible(find.text('Rotate'));
        await tester.tap(find.text('Rotate'));
        await tester.pump();
      }
      final selectedTile = tester.widget<ParcelTile>(
        find
            .byWidgetPredicate(
              (w) => w is ParcelTile && w.parcel.id == parcel.id,
            )
            .first,
      );
      expect(
        selectedTile.selected,
        isTrue,
        reason: '${parcel.id} not selected',
      );
      expect(selectedTile.turns, at.turns, reason: '${parcel.id} not rotated');
      final board = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is BoardPainter,
      );
      await tester.ensureVisible(board);
      await tester.pumpAndSettle();
      final topLeft = tester.getTopLeft(board);
      final size = tester.getSize(board).width / daily.level.width;
      await tester.tapAt(
        topLeft + Offset((at.x + .5) * size, (at.y + .5) * size),
      );
      await tester.pump();
      final painted = tester.widget<CustomPaint>(board).painter as BoardPainter;
      final actual = painted.placements[parcel.id];
      expect(actual?.x, at.x, reason: '${parcel.id} x coordinate changed');
      expect(actual?.y, at.y, reason: '${parcel.id} y coordinate changed');
      expect(actual?.turns, at.turns, reason: '${parcel.id} rotation changed');
      expect(
        find.text('${i + 1}/${daily.level.parcels.length} packed'),
        findsOneWidget,
        reason:
            'Daily parcel ${parcel.id} did not land; '
            'target=(${at.x},${at.y},${at.turns}), '
            'selected=${painted.selected}, placed=${painted.placements.map((k, v) => MapEntry(k, v.toJson()))}',
      );
    }
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('Daily Delivery complete!'), findsOneWidget);
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('✓ DONE'), findsOneWidget);
    expect(store.unlocked, 2);
    await tester.tap(find.text('Daily Delivery'));
    await tester.pumpAndSettle();
    expect(find.text('0/${daily.level.parcels.length} packed'), findsOneWidget);
    expect(await store.finishDaily(daily.dateKey), isFalse);
    // Back opens the pause menu; leave through Main Menu.
    await tester.tap(find.byTooltip('Pause'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Main Menu'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      ParcelStackApp(
        store: ProgressStore(await SharedPreferences.getInstance()),
      ),
    );
    expect(find.text('✓ DONE'), findsOneWidget);
    expect(store.unlocked, 2);
  });

  testWidgets('hint shows a ghost and leaves placement to the player', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'haptics': false, ..._wallet});
    final store = ProgressStore(await SharedPreferences.getInstance());
    final level = levels.first;
    final parcel = level.parcels.first;
    final at = level.solution[parcel.id]!;
    final service = HintService(
      worker: (_) async =>
          HintResult(HintKind.placement, parcelId: parcel.id, placement: at),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(store: store, number: 1, hintService: service),
      ),
    );
    await tester.ensureVisible(find.text('Hint'));
    await tester.tap(find.text('Hint'));
    await tester.pumpAndSettle();
    expect(find.textContaining('gold outline'), findsOneWidget);
    final board = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is BoardPainter,
    );
    final painter = tester.widget<CustomPaint>(board).painter as BoardPainter;
    expect(painter.hint?.placement?.x, at.x);
    expect(painter.placements, isEmpty);
    await tester.ensureVisible(board);
    final topLeft = tester.getTopLeft(board);
    final size = tester.getSize(board).width / level.width;
    await tester.tapAt(
      topLeft + Offset((at.x + .5) * size, (at.y + .5) * size),
    );
    await tester.pumpAndSettle();
    expect(find.text('1/4 packed'), findsOneWidget);
  });
}

/// Hint, Rotate and Undo cost tokens, so tests start with plenty.
const _wallet = {
  'garage_state_v1':
      '{"balance":10000,"claims":[],"ownedPaint":["original"],'
      '"ownedWarehouse":["original"],"equippedPaint":"original",'
      '"equippedWarehouse":"original"}',
};
