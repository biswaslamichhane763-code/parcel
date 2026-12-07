import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:parcel/game.dart';
import 'package:parcel/hints.dart';

void main() {
  test('hint solves an alternate arrangement, not the stored example', () {
    final a = Parcel('a', shapes['bar2']!);
    final b = Parcel('b', shapes['bar2']!);
    final level = Level(
      1,
      3,
      2,
      {},
      [a, b],
      {'a': const Placement(0, 0, 0), 'b': const Placement(0, 1, 0)},
    );
    final puzzle = Puzzle(level);
    expect(puzzle.place('a', const Placement(0, 0, 1)), isTrue);
    final hint = solveHint(HintSnapshot(puzzle));
    expect(hint.kind, HintKind.placement);
    expect(hint.parcelId, 'b');
    expect(puzzle.canPlace('b', hint.placement!), isTrue);
    expect(
      hint.placement!.x == level.solution['b']!.x &&
          hint.placement!.y == level.solution['b']!.y,
      isFalse,
    );
  });

  test('unsolvable board identifies the newest removable blocker', () {
    final a = Parcel('a', shapes['single']!);
    final b = Parcel('b', shapes['bar2']!);
    final level = Level(
      1,
      3,
      1,
      {},
      [a, b],
      {'a': const Placement(0, 0, 0), 'b': const Placement(1, 0, 0)},
    );
    final puzzle = Puzzle(level);
    puzzle.place('a', const Placement(1, 0, 0));
    final hint = solveHint(HintSnapshot(puzzle));
    expect(hint.kind, HintKind.removeParcel);
    expect(hint.parcelId, 'a');
    expect(hint.placement, isNotNull);
    expect(hint.placement!.x, isNot(1));
    expect(puzzle.canPlace('a', hint.placement!), isTrue);
  });

  test('when no single removal helps, hint offers rearrangement', () {
    final a = Parcel('a', shapes['single']!);
    final b = Parcel('b', shapes['single']!);
    final bar = Parcel('bar', [for (var x = 0; x < 5; x++) Cell(x, 0)]);
    final level = Level(
      1,
      7,
      1,
      {},
      [a, b, bar],
      {
        'a': const Placement(0, 0, 0),
        'b': const Placement(6, 0, 0),
        'bar': const Placement(1, 0, 0),
      },
    );
    final puzzle = Puzzle(level);
    puzzle.place('a', const Placement(2, 0, 0));
    puzzle.place('b', const Placement(4, 0, 0));
    expect(solveHint(HintSnapshot(puzzle)).kind, HintKind.rearrange);
  });

  test('time budget returns a retry result', () {
    final puzzle = Puzzle(levels.last);
    expect(
      solveHint(HintSnapshot(puzzle), budget: Duration.zero).kind,
      HintKind.timedOut,
    );
  });

  test('changed board discards a still-running hint result', () async {
    final pending = Completer<HintResult>();
    final service = HintService(worker: (_) => pending.future);
    final puzzle = Puzzle(levels.first);
    final future = service.request(puzzle);
    puzzle.place(puzzle.level.parcels.first.id, const Placement(0, 0, 0));
    pending.complete(const HintResult(HintKind.rearrange));
    expect(await future, isNull);
  });

  test('default hint worker runs off the UI isolate', () async {
    final puzzle = Puzzle(levels.first);
    final result = await HintService().request(puzzle);
    expect(result?.kind, HintKind.placement);
    expect(puzzle.canPlace(result!.parcelId!, result.placement!), isTrue);
  });

  test('all daily puzzles yield a bounded placement hint', () {
    for (final level in dailyPool) {
      final puzzle = Puzzle(level);
      final first = level.parcels.first;
      puzzle.place(first.id, level.solution[first.id]!);
      final result = solveHint(HintSnapshot(puzzle));
      expect(
        result.kind,
        HintKind.placement,
        reason: 'Daily puzzle ${level.number} did not produce a hint',
      );
      expect(puzzle.canPlace(result.parcelId!, result.placement!), isTrue);
    }
  });
}
