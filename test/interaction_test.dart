import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parcel/game.dart';
import 'package:parcel/hints.dart';
import 'package:parcel/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Rotate visibly changes a tray parcel and a placed parcel', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'haptics': false, ..._wallet});
    final store = ProgressStore(await SharedPreferences.getInstance());
    await tester.pumpWidget(
      MaterialApp(home: GameScreen(store: store, number: 1)),
    );
    final bar = levels.first.parcels.firstWhere((p) => p.shape.length == 2);
    final tile = find.byWidgetPredicate(
      (w) => w is ParcelTile && w.parcel.id == bar.id,
    );
    await tester.ensureVisible(tile);
    await tester.tap(tile);
    await tester.pump();
    expect(find.textContaining('• 0°'), findsOneWidget);
    await tester.ensureVisible(find.text('Rotate'));
    await tester.tap(find.text('Rotate'));
    await tester.pump();
    expect(find.textContaining('• 90°'), findsOneWidget);
    expect(tester.widget<ParcelTile>(tile).turns, 1);
    await tester.tap(tile);
    await tester.pump();
    expect(find.textContaining('• 180°'), findsOneWidget);

    final board = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is BoardPainter,
    );
    await tester.ensureVisible(board);
    final cell = tester.getSize(board).width / levels.first.width;
    await tester.tapAt(tester.getTopLeft(board) + Offset(cell * .5, cell * .5));
    await tester.pumpAndSettle();
    expect(
      (tester.widget<CustomPaint>(board).painter as BoardPainter)
          .placements[bar.id]!
          .turns,
      2,
    );

    await tester.ensureVisible(board);
    await tester.tapAt(tester.getTopLeft(board) + Offset(cell * .5, cell * .5));
    await tester.pump();
    expect(find.textContaining('• 180°'), findsOneWidget);
    await tester.ensureVisible(find.text('Rotate'));
    await tester.tap(find.text('Rotate'));
    await tester.pumpAndSettle();
    expect(
      (tester.widget<CustomPaint>(board).painter as BoardPainter)
          .placements[bar.id]!
          .turns,
      3,
    );
  });

  testWidgets('blocking hint shows a destination and can be followed', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'haptics': false, ..._wallet});
    final store = ProgressStore(await SharedPreferences.getInstance());
    final single = levels.first.parcels.first;
    final target = const Placement(3, 3, 0);
    final service = HintService(
      worker: (_) async => HintResult(
        HintKind.removeParcel,
        parcelId: single.id,
        placement: target,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(store: store, number: 1, hintService: service),
      ),
    );
    final tile = find.byWidgetPredicate(
      (w) => w is ParcelTile && w.parcel.id == single.id,
    );
    await tester.tap(tile);
    final board = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is BoardPainter,
    );
    await tester.ensureVisible(board);
    final origin = tester.getTopLeft(board);
    final cell = tester.getSize(board).width / levels.first.width;
    await tester.tapAt(origin + Offset(cell * .5, cell * .5));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Hint'));
    await tester.tap(find.text('Hint'));
    await tester.pumpAndSettle();
    expect(
      find.text('Move the red parcel to the gold outline.'),
      findsOneWidget,
    );
    final painter = tester.widget<CustomPaint>(board).painter as BoardPainter;
    expect(painter.hint?.placement?.x, 3);
    await tester.ensureVisible(board);
    final movedOrigin = tester.getTopLeft(board);
    await tester.tapAt(movedOrigin + Offset(cell * 3.5, cell * 3.5));
    await tester.pumpAndSettle();
    expect(
      (tester.widget<CustomPaint>(board).painter as BoardPainter)
          .placements[single.id]!
          .x,
      3,
    );
  });

  testWidgets('side controls move the campaign parcel tray', (tester) async {
    tester.view.physicalSize = const Size(400, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    SharedPreferences.setMockInitialValues({'haptics': false, ..._wallet});
    final store = ProgressStore(await SharedPreferences.getInstance());
    await tester.pumpWidget(
      MaterialApp(home: GameScreen(store: store, number: 8)),
    );
    final tray = find.byWidgetPredicate(
      (w) => w is ListView && w.scrollDirection == Axis.horizontal,
    );
    final controller = tester.widget<ListView>(tray).controller!;
    expect(controller.position.maxScrollExtent, greaterThan(0));
    await tester.ensureVisible(find.byTooltip('Scroll tray right'));
    await tester.tap(find.byTooltip('Scroll tray right'));
    await tester.pumpAndSettle();
    expect(controller.offset, greaterThan(0));
    await tester.tap(find.byTooltip('Scroll tray left'));
    await tester.pumpAndSettle();
    expect(controller.offset, 0);
    final firstParcel = find.byType(ParcelTile).first;
    await tester.drag(firstParcel, const Offset(-180, 0));
    await tester.pumpAndSettle();
    expect(controller.offset, greaterThan(0));
  });
}

/// Hint, Rotate and Undo cost tokens, so tests start with plenty.
const _wallet = {
  'garage_state_v1':
      '{"balance":10000,"claims":[],"ownedPaint":["original"],'
      '"ownedWarehouse":["original"],"equippedPaint":"original",'
      '"equippedWarehouse":"original"}',
};
