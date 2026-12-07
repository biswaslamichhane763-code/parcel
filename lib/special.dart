import 'game.dart';

/// Special Deliveries use the left edge of the existing cargo grid as the door.
class SpecialLevel {
  const SpecialLevel(this.level, this.stops);
  final Level level;
  final Map<String, int> stops;
  int get number => level.number;
  int stopOf(String id) => stops[id]!;
}

class UnloadResult {
  const UnloadResult.success(this.order)
    : blockedParcelId = null,
      blockingParcelId = null,
      obstructionCells = const {};

  const UnloadResult.blocked(
    this.order,
    this.blockedParcelId,
    this.blockingParcelId,
    this.obstructionCells,
  );

  final List<String> order;
  final String? blockedParcelId;
  final String? blockingParcelId;
  final Set<Cell> obstructionCells;
  bool get success => blockedParcelId == null;

  String message(SpecialLevel route) {
    if (success) return 'All stops can unload in order.';
    final stop = route.stopOf(blockedParcelId!);
    final blocker = blockingParcelId;
    if (blocker != null) {
      return 'The Stop ${route.stopOf(blocker)} crate blocks Stop $stop.';
    }
    return 'A blocked cell blocks Stop $stop.';
  }
}

/// Slides every remaining parcel one cell at a time toward the left door.
/// The source board is never changed, including when the route fails.
UnloadResult checkUnload(
  SpecialLevel route,
  Map<String, Placement> placements,
) {
  final level = route.level;
  if (placements.length != level.parcels.length ||
      !isLayoutValid(level, placements)) {
    throw ArgumentError('A complete, valid packing is required');
  }
  final remaining = {...placements};
  final parcels = {for (final p in level.parcels) p.id: p};
  final order = <String>[];
  final lastStop = route.stops.values.reduce((a, b) => a > b ? a : b);

  ({Set<Cell> cells, String? blocker}) obstructions(String id) {
    final at = remaining[id]!;
    final shape = parcels[id]!.cellsAt(at.turns);
    final rightmost = shape.map((c) => c.x).reduce((a, b) => a > b ? a : b);
    final occupiedBy = <Cell, String>{};
    for (final entry in remaining.entries) {
      if (entry.key == id) continue;
      for (final c in parcels[entry.key]!.cellsAt(entry.value.turns)) {
        occupiedBy[c + Cell(entry.value.x, entry.value.y)] = entry.key;
      }
    }
    final blocked = <Cell>{};
    String? firstBlocker;
    for (var step = 1; step <= at.x + rightmost + 1; step++) {
      for (final c in shape) {
        final point = Cell(at.x + c.x - step, at.y + c.y);
        if (point.x < 0) continue;
        if (level.blocked.contains(point)) blocked.add(point);
        final other = occupiedBy[point];
        if (other != null) {
          blocked.add(point);
          firstBlocker ??= other;
        }
      }
    }
    return (cells: blocked, blocker: firstBlocker);
  }

  for (var stop = 1; stop <= lastStop; stop++) {
    while (true) {
      final due = [
        for (final id in remaining.keys)
          if (route.stopOf(id) == stop) id,
      ];
      if (due.isEmpty) break;
      String? exit;
      for (final id in due) {
        if (obstructions(id).cells.isEmpty) {
          exit = id;
          break;
        }
      }
      if (exit != null) {
        remaining.remove(exit);
        order.add(exit);
        continue;
      }
      final failed = obstructions(due.first);
      return UnloadResult.blocked(
        order,
        due.first,
        failed.blocker,
        failed.cells,
      );
    }
  }
  return UnloadResult.success(order);
}

typedef _Crate = (String shape, int stop, int x, int y, int turns);

SpecialLevel _make(
  int number,
  int width,
  int height,
  Set<Cell> blocked,
  List<_Crate> crates,
) {
  final parcels = <Parcel>[];
  final stops = <String, int>{};
  final solution = <String, Placement>{};
  for (var i = 0; i < crates.length; i++) {
    final (shape, stop, x, y, turns) = crates[i];
    final id = 'S${number}P${i + 1}';
    parcels.add(Parcel(id, shapes[shape]!));
    stops[id] = stop;
    solution[id] = Placement(x, y, turns);
  }
  final route = SpecialLevel(
    Level(number, width, height, blocked, parcels, solution),
    stops,
  );
  if (!isLayoutValid(route.level, solution) ||
      !checkUnload(route, solution).success) {
    throw StateError('Special Delivery $number has an invalid solution');
  }
  return route;
}

final specialLevels = List<SpecialLevel>.unmodifiable([
  _make(1, 5, 4, {}, [
    ('bar2', 1, 0, 0, 0),
    ('bar2', 2, 3, 0, 0),
    ('single', 1, 0, 2, 0),
    ('single', 2, 4, 2, 0),
  ]),
  _make(2, 5, 4, {}, [
    ('square', 1, 0, 0, 0),
    ('square', 2, 3, 0, 0),
    ('bar2', 1, 0, 3, 0),
    ('bar2', 2, 3, 3, 0),
  ]),
  _make(3, 6, 4, {}, [
    ('bar3', 1, 0, 0, 0),
    ('bar2', 2, 4, 0, 0),
    ('square', 1, 0, 2, 0),
    ('bar2', 2, 4, 2, 0),
  ]),
  for (var n = 4; n <= 8; n++)
    _make(
      n,
      6,
      5,
      {Cell((n - 4) % 6, 3), if (n >= 7) const Cell(5, 2)},
      [
        (
          ['ell', 'tee', 'ell4', 'square', 'ell'][n - 4],
          1,
          0,
          0,
          n == 8 ? 1 : 0,
        ),
        ('square', 2, 4, 0, 0),
        ('bar2', 1, 0, 4, 0),
        ('bar2', 2, 4, 4, 0),
      ],
    ),
  for (var n = 9; n <= 15; n++)
    _make(
      n,
      7,
      6,
      {Cell((n - 9) % 7, 4), if (n >= 12) Cell((n + 2) % 7, 3)},
      [
        (
          ['ell', 'tee', 'ell4', 'square', 'ell', 'tee', 'ell4'][n - 9],
          1,
          0,
          0,
          n == 13
              ? 1
              : n == 14
              ? 2
              : n == 15
              ? 3
              : 0,
        ),
        ('square', 2, 3, 0, 0),
        ('bar2', 3, 5, 0, 0),
        ('bar2', 1, 0, 5, 0),
        ('bar2', 2, 3, 5, 0),
        ('single', 3, 6, 5, 0),
      ],
    ),
]);
