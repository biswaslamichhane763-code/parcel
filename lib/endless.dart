import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'game.dart';
import 'garage.dart';

class EndlessPiece {
  const EndlessPiece(this.id, this.type, this.turns);
  final int id;
  final String type;
  final int turns;
  Parcel get parcel => Parcel('E$id', shapes[type]!);
  EndlessPiece rotated() => EndlessPiece(id, type, (turns + 1) % 4);
  Map<String, Object> toJson() => {'id': id, 'type': type, 'turns': turns};
  factory EndlessPiece.fromJson(Map<String, dynamic> json) {
    final type = json['type'] as String;
    final turns = json['turns'] as int;
    if (!shapes.containsKey(type) || turns < 0 || turns > 3) {
      throw const FormatException('Invalid endless parcel');
    }
    return EndlessPiece(json['id'] as int, type, turns);
  }
}

class EndlessMove {
  const EndlessMove(this.pieceId, this.placement);
  final int pieceId;
  final Placement placement;
}

class EndlessSnapshot {
  EndlessSnapshot(
    this.board,
    this.tray,
    this.score,
    this.rngState,
    this.nextId,
    this.gameOver,
  );
  final Map<Cell, int> board;
  final List<EndlessPiece> tray;
  final int score;
  final int rngState;
  final int nextId;
  final bool gameOver;

  Map<String, Object> toJson() => {
    'board': [
      for (final entry in board.entries)
        [entry.key.x, entry.key.y, entry.value],
    ],
    'tray': [for (final piece in tray) piece.toJson()],
    'score': score,
    'rng': rngState,
    'nextId': nextId,
    'gameOver': gameOver,
  };

  factory EndlessSnapshot.fromJson(Map<String, dynamic> json) =>
      EndlessSnapshot(
        {
          for (final row in json['board'] as List)
            Cell((row as List)[0] as int, row[1] as int): row[2] as int,
        },
        [
          for (final data in json['tray'] as List)
            EndlessPiece.fromJson(data as Map<String, dynamic>),
        ],
        json['score'] as int,
        json['rng'] as int,
        json['nextId'] as int,
        json['gameOver'] as bool,
      );
}

class EndlessGame {
  EndlessGame({
    required int seed,
    this.width = 5,
    this.height = 5,
    Map<Cell, int>? board,
    List<EndlessPiece>? tray,
    this.score = 0,
    int? rngState,
    this.nextId = 1,
    this.gameOver = false,
    List<EndlessSnapshot>? history,
  }) : rngState = rngState ?? (seed & 0xffffffff) {
    this.board.addAll(board ?? {});
    if (tray == null) {
      _refill();
    } else {
      this.tray.addAll(tray);
    }
    this.history.addAll(history ?? []);
    if (!gameOver) gameOver = firstMove() == null;
  }

  final int width;
  final int height;
  final Map<Cell, int> board = {};
  final List<EndlessPiece> tray = [];
  final List<EndlessSnapshot> history = [];
  int score;
  int rngState;
  int nextId;
  bool gameOver;
  bool get canUndo => history.isNotEmpty;

  EndlessSnapshot _snapshot() =>
      EndlessSnapshot({...board}, [...tray], score, rngState, nextId, gameOver);

  int _random(int bound) {
    rngState = (rngState * 1664525 + 1013904223) & 0xffffffff;
    return rngState % bound;
  }

  void _refill() {
    final pool = score < 400
        ? ['single', 'single', 'single', 'bar2', 'bar2', 'square']
        : score < 1200
        ? ['single', 'bar2', 'bar2', 'square', 'bar3', 'ell']
        : ['bar2', 'square', 'bar3', 'ell', 'ell4', 'tee', 'bar4'];
    for (var i = 0; i < 3; i++) {
      tray.add(EndlessPiece(nextId++, pool[_random(pool.length)], 0));
    }
  }

  EndlessPiece? piece(int id) {
    for (final item in tray) {
      if (item.id == id) return item;
    }
    return null;
  }

  void rotate(int id) {
    final index = tray.indexWhere((p) => p.id == id);
    if (index >= 0 && !gameOver) tray[index] = tray[index].rotated();
  }

  bool canPlace(int id, Placement at) {
    final item = piece(id);
    if (item == null || at.turns < 0 || at.turns > 3) return false;
    return fitsCells(
      width,
      height,
      board.keys.toSet(),
      item.parcel.cellsAt(at.turns),
      at,
    );
  }

  EndlessMove? firstMove() {
    for (final item in tray) {
      for (var turn = 0; turn < 4; turn++) {
        for (var y = 0; y < height; y++) {
          for (var x = 0; x < width; x++) {
            final at = Placement(x, y, turn);
            if (canPlace(item.id, at)) return EndlessMove(item.id, at);
          }
        }
      }
    }
    return null;
  }

  bool place(int id, Placement at) {
    if (gameOver || !canPlace(id, at)) return false;
    final item = piece(id)!;
    history.add(_snapshot());
    final cells = item.parcel.cellsAt(at.turns);
    for (final c in cells) {
      board[c + Cell(at.x, at.y)] = id;
    }
    score += cells.length * 10;
    final fullRows = <int>[
      for (var y = 0; y < height; y++)
        if (List.generate(width, (x) => Cell(x, y)).every(board.containsKey)) y,
    ];
    final fullColumns = <int>[
      for (var x = 0; x < width; x++)
        if (List.generate(height, (y) => Cell(x, y)).every(board.containsKey))
          x,
    ];
    final lines = fullRows.length + fullColumns.length;
    if (lines > 0) {
      final cleared = <Cell>{
        for (final y in fullRows)
          for (var x = 0; x < width; x++) Cell(x, y),
        for (final x in fullColumns)
          for (var y = 0; y < height; y++) Cell(x, y),
      };
      for (final c in cleared) {
        board.remove(c);
      }
      score += lines * 50 + (lines >= 2 ? 25 : 0);
    }
    tray.removeWhere((p) => p.id == id);
    if (tray.isEmpty) _refill();
    gameOver = firstMove() == null;
    return true;
  }

  bool undo() {
    if (history.isEmpty) return false;
    final previous = history.removeLast();
    board
      ..clear()
      ..addAll(previous.board);
    tray
      ..clear()
      ..addAll(previous.tray);
    score = previous.score;
    rngState = previous.rngState;
    nextId = previous.nextId;
    gameOver = previous.gameOver;
    return true;
  }

  Map<String, Object> toJson() => {
    'version': 1,
    'width': width,
    'height': height,
    ..._snapshot().toJson(),
    'history': [for (final state in history) state.toJson()],
  };

  factory EndlessGame.fromJson(Map<String, dynamic> json) {
    if (json['version'] != 1) {
      throw const FormatException('Unknown run version');
    }
    final width = json['width'] as int;
    final height = json['height'] as int;
    if (width < 3 || width > 7 || height < 3 || height > 7) {
      throw const FormatException('Invalid board size');
    }
    final current = EndlessSnapshot.fromJson(json);
    final history = [
      for (final data in json['history'] as List)
        EndlessSnapshot.fromJson(data as Map<String, dynamic>),
    ];
    for (final state in [current, ...history]) {
      if (state.board.keys.any(
            (c) => c.x < 0 || c.y < 0 || c.x >= width || c.y >= height,
          ) ||
          state.tray.length > 3 ||
          state.score < 0 ||
          state.nextId < 1 ||
          state.tray.map((p) => p.id).toSet().length != state.tray.length) {
        throw const FormatException('Invalid endless run');
      }
    }
    return EndlessGame(
      seed: current.rngState,
      width: width,
      height: height,
      board: current.board,
      tray: current.tray,
      score: current.score,
      rngState: current.rngState,
      nextId: current.nextId,
      gameOver: current.gameOver,
      history: history,
    );
  }
}

class EndlessStore {
  const EndlessStore(this.preferences);
  final SharedPreferences preferences;
  GarageStore get garage => GarageStore.forPreferences(preferences);
  int get best => preferences.getInt('endless_best') ?? 0;

  EndlessGame? load() {
    final raw = preferences.getString('endless_run');
    if (raw == null) return null;
    try {
      return EndlessGame.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<int> save(EndlessGame game) async {
    return saveEncoded(jsonEncode(game.toJson()), game.score);
  }

  Future<int> saveEncoded(String snapshot, int score) async {
    final earned = await garage.awardEndless(score);
    if (score > best) await preferences.setInt('endless_best', score);
    await preferences.setString('endless_run', snapshot);
    return earned;
  }
}
