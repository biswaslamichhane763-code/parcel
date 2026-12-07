import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parcel/fragile.dart';
import 'package:parcel/game.dart';
import 'package:parcel/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('existing Level 15 save unlocks Fragile Freight', (tester) async {
    SharedPreferences.setMockInitialValues({
      'completed': ['15'],
      'unlocked': 16,
    });
    final store = ProgressStore(await SharedPreferences.getInstance());
    await tester.pumpWidget(MaterialApp(home: LevelSelectScreen(store: store)));
    await tester.tap(find.text('Fragile'));
    await tester.pumpAndSettle();
    expect(
      find.text('Keep heavy cargo away from fragile boxes.'),
      findsOneWidget,
    );
    final first = find.descendant(
      of: find.byType(GridView).first,
      matching: find.text('1'),
    );
    await tester.ensureVisible(first);
    await tester.tap(first);
    await tester.pumpAndSettle();
    expect(find.text('Fragile 1'), findsOneWidget);
    expect(find.textContaining('Corners are safe'), findsOneWidget);
  });

  testWidgets('unsafe drop rolls back; unfinished safe layout resumes', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'completed': ['15'],
      'unlocked': 16,
      'haptics': false,
    });
    final prefs = await SharedPreferences.getInstance();
    final store = ProgressStore(prefs);
    final level = fragileLevels.first;
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(store: store, number: 1, fragile: level),
      ),
    );

    Future<void> place(String id, int x, int y) async {
      final tile = find
          .byWidgetPredicate((w) => w is ParcelTile && w.parcel.id == id)
          .first;
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pump();
      final board = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is BoardPainter,
      );
      await tester.ensureVisible(board);
      final topLeft = tester.getTopLeft(board);
      final cell = tester.getSize(board).width / level.width;
      await tester.tapAt(topLeft + Offset((x + .5) * cell, (y + .5) * cell));
      await tester.pump();
    }

    await place(level.parcels[0].id, 0, 0);
    expect(find.text('1/3 packed'), findsOneWidget);
    await place(level.parcels[1].id, 1, 0);
    expect(
      find.text('Keep heavy cargo away from fragile boxes.'),
      findsWidgets,
    );
    expect(find.text('1/3 packed'), findsOneWidget);
    expect(
      store.loadFragileLayout(level).containsKey(level.parcels[1].id),
      isFalse,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          store: ProgressStore(prefs),
          number: 1,
          fragile: level,
        ),
      ),
    );
    expect(find.text('1/3 packed'), findsOneWidget);
    expect(store.loadFragileLayout(level), contains(level.parcels[0].id));
    await tester.pump(const Duration(milliseconds: 400));
  });
}
