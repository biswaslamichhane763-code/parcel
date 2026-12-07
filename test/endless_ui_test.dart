import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parcel/endless.dart';
import 'package:parcel/endless_ui.dart';
import 'package:parcel/game.dart';
import 'package:parcel/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Endless tray scrolls sideways without losing its parcels', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    SharedPreferences.setMockInitialValues({'haptics': false, ..._wallet});
    final prefs = await SharedPreferences.getInstance();
    final game = EndlessGame(seed: 9);
    await tester.pumpWidget(
      MaterialApp(
        home: EndlessGameScreen(store: EndlessStore(prefs), game: game),
      ),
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
    expect(game.tray, hasLength(3));
  });

  testWidgets('start, save, reopen, resume, and confirm New Run', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'haptics': false, ..._wallet});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ParcelStackApp(store: ProgressStore(prefs)));
    expect(find.text('Endless Cargo'), findsOneWidget);
    expect(find.text('Best 0'), findsOneWidget);
    await tester.ensureVisible(find.text('Endless Cargo'));
    await tester.tap(find.text('Endless Cargo'));
    await tester.pumpAndSettle();
    final screen = tester.widget<EndlessGameScreen>(
      find.byType(EndlessGameScreen),
    );
    final game = screen.game;
    final move = game.firstMove()!;
    final tile = find.byWidgetPredicate(
      (w) => w is ParcelTile && w.parcel.id == 'E${move.pieceId}',
    );
    await tester.ensureVisible(tile);
    await tester.tap(tile);
    await tester.pump();
    final board = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is EndlessBoardPainter,
    );
    await tester.ensureVisible(board);
    final topLeft = tester.getTopLeft(board);
    final cell = tester.getSize(board).width / game.width;
    await tester.tapAt(
      topLeft +
          Offset(
            (move.placement.x + .5) * cell,
            (move.placement.y + .5) * cell,
          ),
    );
    await tester.pumpAndSettle();
    expect(game.score, greaterThan(0));
    final saved = jsonEncode(game.toJson());
    await tester.tap(find.byTooltip('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Run in progress. Tap to resume'), findsOneWidget);
    expect(find.byTooltip('New run'), findsOneWidget);
    expect(find.text('Best ${game.score}'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      ParcelStackApp(
        store: ProgressStore(await SharedPreferences.getInstance()),
      ),
    );
    await tester.ensureVisible(find.text('Endless Cargo'));
    await tester.tap(find.text('Endless Cargo'));
    await tester.pumpAndSettle();
    final resumed = tester.widget<EndlessGameScreen>(
      find.byType(EndlessGameScreen),
    );
    expect(jsonEncode(resumed.game.toJson()), saved);
    await tester.tap(find.byTooltip('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('New run'));
    await tester.pumpAndSettle();
    expect(find.text('Start a new run?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(jsonEncode(EndlessStore(prefs).load()!.toJson()), saved);
    await tester.tap(find.byTooltip('New run'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New Run').last);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<EndlessGameScreen>(find.byType(EndlessGameScreen))
          .game
          .score,
      0,
    );
    expect(EndlessStore(prefs).best, game.score);
  });

  testWidgets('Endless hint rotates a parcel into a legal ghost', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'haptics': false, ..._wallet});
    final prefs = await SharedPreferences.getInstance();
    final boardCells = <Cell, int>{
      for (var y = 0; y < 3; y++)
        for (var x = 0; x < 3; x++)
          if (!(x == 1 && (y == 0 || y == 1))) Cell(x, y): 9,
    };
    final game = EndlessGame(
      seed: 42,
      width: 3,
      height: 3,
      board: boardCells,
      tray: const [EndlessPiece(1, 'bar2', 0)],
    );
    final store = EndlessStore(prefs);
    await store.save(game);
    await tester.pumpWidget(
      MaterialApp(
        home: EndlessGameScreen(store: store, game: game),
      ),
    );
    await tester.ensureVisible(find.text('Hint'));
    await tester.tap(find.text('Hint'));
    await tester.pump();
    final board = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is EndlessBoardPainter,
    );
    final painter =
        tester.widget<CustomPaint>(board).painter as EndlessBoardPainter;
    expect(painter.hint, isNotNull);
    expect(painter.hint!.placement.turns, 1);
    expect(game.piece(1)!.turns, 1);
    expect(
      game.canPlace(painter.hint!.pieceId, painter.hint!.placement),
      isTrue,
    );
    await tester.ensureVisible(board);
    final topLeft = tester.getTopLeft(board);
    final size = tester.getSize(board).width / game.width;
    final at = painter.hint!.placement;
    await tester.tapAt(
      topLeft + Offset((at.x + .5) * size, (at.y + .5) * size),
    );
    await tester.pumpAndSettle();
    expect(game.score, greaterThan(0));
  });

  testWidgets('game-over dialog offers Undo to restore the run', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'haptics': false, ..._wallet});
    final prefs = await SharedPreferences.getInstance();
    final empty = {
      const Cell(0, 0),
      const Cell(1, 0),
      const Cell(0, 1),
      const Cell(2, 2),
      const Cell(3, 3),
    };
    final boardCells = <Cell, int>{
      for (var y = 0; y < 4; y++)
        for (var x = 0; x < 4; x++)
          if (!empty.contains(Cell(x, y))) Cell(x, y): 9,
    };
    final game = EndlessGame(
      seed: 4,
      width: 4,
      height: 4,
      board: boardCells,
      tray: const [EndlessPiece(1, 'single', 0), EndlessPiece(2, 'square', 0)],
    );
    final store = EndlessStore(prefs);
    await store.save(game);
    await tester.pumpWidget(
      MaterialApp(
        home: EndlessGameScreen(store: store, game: game),
      ),
    );
    final tile = find.byWidgetPredicate(
      (w) => w is ParcelTile && w.parcel.id == 'E1',
    );
    await tester.ensureVisible(tile);
    await tester.tap(tile);
    await tester.pump();
    final board = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is EndlessBoardPainter,
    );
    await tester.ensureVisible(board);
    final topLeft = tester.getTopLeft(board);
    final size = tester.getSize(board).width / 4;
    await tester.tapAt(topLeft + Offset(size * .5, size * .5));
    await tester.pumpAndSettle();
    expect(find.text('Cargo bay full!'), findsOneWidget);
    expect(find.text('Undo').last, findsOneWidget);
    await tester.tap(find.text('Undo').last);
    await tester.pumpAndSettle();
    expect(game.gameOver, isFalse);
    expect(game.score, 0);
    expect(store.load()!.board, boardCells);
  });
}

/// Hint, Rotate and Undo cost tokens, so tests start with plenty.
const _wallet = {
  'garage_state_v1':
      '{"balance":10000,"claims":[],"ownedPaint":["original"],'
      '"ownedWarehouse":["original"],"equippedPaint":"original",'
      '"equippedWarehouse":"original"}',
};
