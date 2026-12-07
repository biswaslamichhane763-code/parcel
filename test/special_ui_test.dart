import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parcel/game.dart';
import 'package:parcel/main.dart';
import 'package:parcel/special.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('existing players see Special Deliveries unlocked', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'haptics': false,
      'unlocked': 11,
      'completed': ['10'],
    });
    final store = ProgressStore(await SharedPreferences.getInstance());
    await tester.pumpWidget(MaterialApp(home: LevelSelectScreen(store: store)));
    await tester.tap(find.text('Special'));
    await tester.pumpAndSettle();
    expect(find.text('SPECIAL DELIVERIES'), findsOneWidget);
    final first = find.descendant(
      of: find.byType(GridView).first,
      matching: find.text('1'),
    );
    await tester.ensureVisible(first);
    await tester.tap(first);
    await tester.pumpAndSettle();
    expect(find.text('Special 1'), findsOneWidget);
    expect(find.text('Check Delivery'), findsOneWidget);
    expect(find.textContaining('LOADING DOOR'), findsOneWidget);
    expect(find.textContaining('Stop 1 unloads first'), findsOneWidget);
  });

  testWidgets('failed route stays editable and survives reopening', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'haptics': false, 'unlocked': 11});
    final store = ProgressStore(await SharedPreferences.getInstance());
    final route = specialLevels.first;
    final ids = route.level.parcels.map((p) => p.id).toList();
    final blocked = {
      ids[0]: const Placement(3, 0, 0),
      ids[1]: const Placement(0, 0, 0),
      ids[2]: const Placement(0, 2, 0),
      ids[3]: const Placement(4, 2, 0),
    };
    expect(isLayoutValid(route.level, blocked), isTrue);
    await store.saveSpecialPuzzle(Puzzle(route.level, blocked));
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(store: store, number: 1, special: route),
      ),
    );
    expect(find.text('4/4 packed'), findsOneWidget);
    await tester.ensureVisible(find.text('Check Delivery'));
    await tester.tap(find.text('Check Delivery'));
    await tester.pumpAndSettle();
    expect(find.text('The Stop 2 crate blocks Stop 1.'), findsWidgets);
    final board = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is BoardPainter,
    );
    expect(
      (tester.widget<CustomPaint>(board).painter as BoardPainter).failure,
      isNotNull,
    );
    expect(store.specialCompleted, isEmpty);
    expect(store.loadSpecialLayout(route.level), hasLength(4));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(store: store, number: 1, special: route),
      ),
    );
    expect(find.text('4/4 packed'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);
    final reopenedBoard = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is BoardPainter,
    );
    await tester.ensureVisible(reopenedBoard);
    final origin = tester.getTopLeft(reopenedBoard);
    final cell = tester.getSize(reopenedBoard).width / route.level.width;
    await tester.tapAt(origin + Offset(cell * 3.5, cell * .5));
    await tester.pump();
    await tester.tapAt(origin + Offset(cell * .5, cell * 1.5));
    await tester.pumpAndSettle();
    final edited =
        tester.widget<CustomPaint>(reopenedBoard).painter as BoardPainter;
    expect(edited.placements[ids[0]]!.x, 0);
    expect(edited.placements[ids[0]]!.y, 1);
    expect(edited.failure, isNull);
  });

  testWidgets('checking a valid route saves completion before animation', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'haptics': false,
      'unlocked': 11,
      'completed': ['10'],
    });
    final store = ProgressStore(await SharedPreferences.getInstance());
    final route = specialLevels.first;
    final layout = Puzzle(route.level, route.level.solution);
    await store.saveSpecialPuzzle(layout);
    // A full layout is treated as a replay only once its completion is saved.
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(store: store, number: 1, special: route),
      ),
    );
    expect(find.text('4/4 packed'), findsOneWidget);
    await tester.ensureVisible(find.text('Check Delivery'));
    await tester.tap(find.text('Check Delivery'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(store.specialCompleted, contains(1));
    expect(store.specialUnlocked, 2);
    expect(store.unlocked, 11);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();
    expect(find.text('Special Delivery complete!'), findsOneWidget);
    await tester.tap(find.text('Next Delivery'));
    await tester.pumpAndSettle();
    expect(find.text('Special 2'), findsOneWidget);
  });
}
