import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:parcel/endless.dart';
import 'package:parcel/game.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('row and column clear together, counting intersection once', () {
    final board = <Cell, int>{
      const Cell(0, 1): 4,
      const Cell(2, 1): 4,
      const Cell(1, 0): 5,
      const Cell(1, 2): 5,
    };
    final game = EndlessGame(
      seed: 1,
      width: 3,
      height: 3,
      board: board,
      tray: const [EndlessPiece(1, 'single', 0), EndlessPiece(2, 'single', 0)],
    );
    expect(game.place(1, const Placement(1, 1, 0)), isTrue);
    expect(game.board, isEmpty);
    expect(game.score, 135);
  });

  test('clearing a line leaves split parcel cells fixed', () {
    final game = EndlessGame(
      seed: 2,
      width: 4,
      height: 4,
      board: {
        const Cell(1, 0): 77,
        const Cell(1, 1): 77,
        const Cell(1, 2): 77,
        const Cell(0, 1): 8,
        const Cell(2, 1): 8,
      },
      tray: const [EndlessPiece(1, 'single', 0), EndlessPiece(2, 'single', 0)],
    );
    expect(game.place(1, const Placement(3, 1, 0)), isTrue);
    expect(game.board[const Cell(1, 0)], 77);
    expect(game.board[const Cell(1, 2)], 77);
    expect(game.board.containsKey(const Cell(1, 1)), isFalse);
    expect(game.score, 60);
  });

  test('available move checks rotation before declaring game over', () {
    final board = <Cell, int>{
      for (var y = 0; y < 3; y++)
        for (var x = 0; x < 3; x++)
          if (!(x == 1 && (y == 0 || y == 1))) Cell(x, y): 99,
    };
    final game = EndlessGame(
      seed: 3,
      width: 3,
      height: 3,
      board: board,
      tray: const [EndlessPiece(1, 'bar2', 0)],
    );
    expect(game.canPlace(1, const Placement(1, 0, 0)), isFalse);
    expect(game.firstMove()?.placement.turns, 1);
    expect(game.gameOver, isFalse);
  });

  test('game over allows undo of the committed move', () {
    final empty = {
      const Cell(0, 0),
      const Cell(1, 0),
      const Cell(0, 1),
      const Cell(2, 2),
      const Cell(3, 3),
    };
    final board = <Cell, int>{
      for (var y = 0; y < 4; y++)
        for (var x = 0; x < 4; x++)
          if (!empty.contains(Cell(x, y))) Cell(x, y): 9,
    };
    final game = EndlessGame(
      seed: 4,
      width: 4,
      height: 4,
      board: board,
      tray: const [EndlessPiece(1, 'single', 0), EndlessPiece(2, 'square', 0)],
    );
    expect(game.place(1, const Placement(0, 0, 0)), isTrue);
    expect(game.gameOver, isTrue);
    expect(game.undo(), isTrue);
    expect(game.gameOver, isFalse);
    expect(game.tray.map((p) => p.id), [1, 2]);
    expect(game.score, 0);
  });

  test('undo and resume reproduce board, tray, score, and future parcels', () {
    final game = EndlessGame(seed: 12345);
    for (var i = 0; i < 2; i++) {
      final move = game.firstMove()!;
      expect(game.place(move.pieceId, move.placement), isTrue);
      expect(game.tray, hasLength(2 - i));
    }
    final beforeThird = jsonEncode(game.toJson());
    final third = game.firstMove()!;
    expect(game.place(third.pieceId, third.placement), isTrue);
    final afterRefill = jsonEncode(game.toJson());
    expect(game.tray, hasLength(3));
    expect(game.undo(), isTrue);
    expect(jsonEncode(game.toJson()), beforeThird);
    expect(game.place(third.pieceId, third.placement), isTrue);
    expect(jsonEncode(game.toJson()), afterRefill);
    final restored = EndlessGame.fromJson(
      jsonDecode(afterRefill) as Map<String, dynamic>,
    );
    expect(jsonEncode(restored.toJson()), afterRefill);
    expect(restored.firstMove()?.pieceId, game.firstMove()?.pieceId);
  });

  test('generator starts small and unlocks irregular shapes with score', () {
    final early = EndlessGame(seed: 77);
    expect(
      early.tray.every((p) => {'single', 'bar2', 'square'}.contains(p.type)),
      isTrue,
    );
    final late = EndlessGame(seed: 77, score: 1200);
    expect(
      late.tray.every(
        (p) => {
          'bar2',
          'square',
          'bar3',
          'ell',
          'ell4',
          'tee',
          'bar4',
        }.contains(p.type),
      ),
      isTrue,
    );
    expect(late.rngState, early.rngState);
  });

  test('endless save and best stay separate from campaign and daily', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final progress = ProgressStore(prefs);
    await progress.finish(levels.first);
    final daily = dailyDeliveryFor(DateTime(2026, 12, 3));
    await progress.finishDaily(daily.dateKey);
    final store = EndlessStore(prefs);
    final game = EndlessGame(seed: 7);
    final move = game.firstMove()!;
    game.place(move.pieceId, move.placement);
    await store.save(game);
    expect(jsonEncode(store.load()!.toJson()), jsonEncode(game.toJson()));
    expect(store.best, game.score);
    expect(progress.unlocked, 2);
    expect(progress.isDailyComplete(daily.dateKey), isTrue);
  });
}
