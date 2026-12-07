import 'dart:async';
import 'dart:isolate';

import 'game.dart';
import 'special.dart';

enum HintKind { placement, removeParcel, rearrange, timedOut }

class HintResult {
  const HintResult(this.kind, {this.parcelId, this.placement});
  final HintKind kind;
  final String? parcelId;
  final Placement? placement;
}

class HintSnapshot {
  HintSnapshot(Puzzle puzzle, {this.special})
    : level = puzzle.level,
      placements = {...puzzle.placements},
      placementOrder = [...puzzle.placementOrder];
  final Level level;
  final Map<String, Placement> placements;
  final List<String> placementOrder;
  final SpecialLevel? special;
}

typedef HintWorker = Future<HintResult> Function(HintSnapshot snapshot);

/// A worker result is ignored if a committed board change happened meanwhile.
class HintService {
  HintService({HintWorker? worker}) : _worker = worker ?? _isolateWorker;
  final HintWorker _worker;

  Future<HintResult?> request(Puzzle puzzle, {SpecialLevel? special}) async {
    final revision = puzzle.revision;
    final snapshot = HintSnapshot(puzzle, special: special);
    final result = await _worker(snapshot);
    return puzzle.revision == revision ? result : null;
  }
}

Future<HintResult> _isolateWorker(HintSnapshot snapshot) => Isolate.run(
  () => solveHint(snapshot, budget: const Duration(milliseconds: 450)),
);

HintResult solveHint(
  HintSnapshot snapshot, {
  Duration budget = const Duration(milliseconds: 450),
}) {
  final solver = _HintSolver(
    snapshot.level,
    budget,
    preferred: snapshot.special?.level.solution ?? snapshot.level.solution,
  );
  final bool Function(Map<String, Placement>)? routeWorks =
      snapshot.special == null
      ? null
      : (layout) => checkUnload(snapshot.special!, layout).success;
  try {
    final solution = solver.solve(snapshot.placements, accept: routeWorks);
    if (solution != null) {
      for (final parcel in snapshot.level.parcels) {
        final at = solution[parcel.id];
        if (!snapshot.placements.containsKey(parcel.id) && at != null) {
          return HintResult(
            HintKind.placement,
            parcelId: parcel.id,
            placement: at,
          );
        }
      }
      return const HintResult(HintKind.rearrange);
    }
    for (final id in snapshot.placementOrder.reversed) {
      final reduced = {...snapshot.placements}..remove(id);
      final repaired = solver.solve(reduced, accept: routeWorks);
      if (repaired != null) {
        return HintResult(
          HintKind.removeParcel,
          parcelId: id,
          placement: repaired[id],
        );
      }
    }
    return const HintResult(HintKind.rearrange);
  } on TimeoutException {
    return const HintResult(HintKind.timedOut);
  }
}

class _HintSolver {
  _HintSolver(this.level, this.budget, {this.preferred}) {
    for (final parcel in level.parcels) {
      final options = <(Placement, int)>[];
      final seen = <int>{};
      for (var turn = 0; turn < 4; turn++) {
        final cells = parcel.cellsAt(turn);
        final maxX = cells.map((c) => c.x).reduce((a, b) => a > b ? a : b);
        final maxY = cells.map((c) => c.y).reduce((a, b) => a > b ? a : b);
        for (var y = 0; y < level.height - maxY; y++) {
          for (var x = 0; x < level.width - maxX; x++) {
            var mask = 0;
            for (final c in cells) {
              mask |= 1 << ((y + c.y) * level.width + x + c.x);
            }
            if (seen.add(mask)) options.add((Placement(x, y, turn), mask));
          }
        }
      }
      final example = preferred?[parcel.id];
      if (example != null) {
        final index = options.indexWhere(
          (option) =>
              option.$1.x == example.x &&
              option.$1.y == example.y &&
              option.$1.turns == example.turns,
        );
        if (index > 0) options.insert(0, options.removeAt(index));
      }
      candidates[parcel.id] = options;
    }
  }
  final Level level;
  final Duration budget;
  final Map<String, Placement>? preferred;
  final Stopwatch clock = Stopwatch()..start();
  final Map<String, List<(Placement, int)>> candidates = {};
  bool get hasSafetyRule =>
      level.parcels.any((parcel) => parcel.type != CargoType.standard);

  void _checkTime() {
    if (clock.elapsed > budget) throw TimeoutException('Hint search timed out');
  }

  Map<String, Placement>? solve(
    Map<String, Placement> fixed, {
    bool Function(Map<String, Placement>)? accept,
  }) {
    _checkTime();
    if (!isLayoutValid(level, fixed)) return null;
    var occupied = 0;
    for (final c in level.blocked) {
      occupied |= 1 << (c.y * level.width + c.x);
    }
    for (final parcel in level.parcels) {
      final at = fixed[parcel.id];
      if (at == null) continue;
      for (final c in parcel.cellsAt(at.turns)) {
        occupied |= 1 << ((at.y + c.y) * level.width + at.x + c.x);
      }
    }
    final remaining = [
      for (final p in level.parcels)
        if (!fixed.containsKey(p.id)) p.id,
    ];
    final result = {...fixed};
    final dead = <String>{};

    bool search(List<String> left, int used) {
      _checkTime();
      if (left.isEmpty) return accept?.call(result) ?? true;
      final state = '$used:${left.join(',')}';
      if (accept == null && !hasSafetyRule && dead.contains(state)) {
        return false;
      }
      String? bestId;
      List<(Placement, int)>? best;
      for (final id in left) {
        final viable = <(Placement, int)>[];
        for (final option in candidates[id]!) {
          if (option.$2 & used == 0 &&
              (!hasSafetyRule ||
                  isLayoutValid(level, {...result, id: option.$1}))) {
            viable.add(option);
          }
        }
        if (viable.isEmpty) {
          if (accept == null && !hasSafetyRule) dead.add(state);
          return false;
        }
        if (best == null || viable.length < best.length) {
          bestId = id;
          best = viable;
        }
      }
      final next = [...left]..remove(bestId);
      for (final (at, mask) in best!) {
        result[bestId!] = at;
        if (search(next, used | mask)) return true;
      }
      result.remove(bestId);
      if (accept == null && !hasSafetyRule) dead.add(state);
      return false;
    }

    return search(remaining, occupied) ? result : null;
  }
}
