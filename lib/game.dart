import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';
import 'garage.dart';

import 'daily_result.dart';

class Cell {
  const Cell(this.x, this.y);
  final int x;
  final int y;
  @override
  bool operator ==(Object other) =>
      other is Cell && x == other.x && y == other.y;
  @override
  int get hashCode => Object.hash(x, y);
  Cell operator +(Cell other) => Cell(x + other.x, y + other.y);
}

class Parcel {
  const Parcel(this.id, this.shape, {this.type = CargoType.standard});
  final String id;
  final List<Cell> shape;
  final CargoType type;

  List<Cell> cellsAt(int turns) {
    var cells = shape;
    for (var i = 0; i < turns % 4; i++) {
      cells = cells.map((c) => Cell(-c.y, c.x)).toList();
      final minX = cells.map((c) => c.x).reduce(min);
      final minY = cells.map((c) => c.y).reduce(min);
      cells = cells.map((c) => Cell(c.x - minX, c.y - minY)).toList();
    }
    return cells;
  }
}

enum CargoType { standard, fragile, heavy }

extension CargoTypeLabel on CargoType {
  String get label => switch (this) {
    CargoType.standard => 'Standard',
    CargoType.fragile => 'Fragile',
    CargoType.heavy => 'Heavy',
  };
}

typedef SafetyEdge = ({Cell heavy, Cell fragile});

/// Returns every shared edge between Heavy and Fragile cargo cells.
List<SafetyEdge> safetyConflicts(
  Level level,
  Map<String, Placement> placements,
) {
  if (!level.parcels.any((p) => p.type != CargoType.standard)) return const [];
  final heavy = <Cell>{};
  final fragile = <Cell>{};
  for (final parcel in level.parcels) {
    final at = placements[parcel.id];
    if (at == null ||
        parcel.type == CargoType.standard ||
        at.turns < 0 ||
        at.turns > 3) {
      continue;
    }
    final target = parcel.type == CargoType.heavy ? heavy : fragile;
    target.addAll(parcel.cellsAt(at.turns).map((c) => c + Cell(at.x, at.y)));
  }
  final edges = <SafetyEdge>[];
  for (final cell in heavy) {
    for (final neighbor in [
      Cell(cell.x - 1, cell.y),
      Cell(cell.x + 1, cell.y),
      Cell(cell.x, cell.y - 1),
      Cell(cell.x, cell.y + 1),
    ]) {
      if (fragile.contains(neighbor)) {
        edges.add((heavy: cell, fragile: neighbor));
      }
    }
  }
  return edges;
}

class Placement {
  const Placement(this.x, this.y, this.turns);
  final int x;
  final int y;
  final int turns;
  Map<String, int> toJson() => {'x': x, 'y': y, 'turns': turns};
  static Placement fromJson(Map<String, dynamic> json) =>
      Placement(json['x'] as int, json['y'] as int, json['turns'] as int);
}

class Level {
  const Level(
    this.number,
    this.width,
    this.height,
    this.blocked,
    this.parcels,
    this.solution,
  );
  final int number;
  final int width;
  final int height;
  final Set<Cell> blocked;
  final List<Parcel> parcels;
  final Map<String, Placement> solution;
}

const shapes = <String, List<Cell>>{
  'single': [Cell(0, 0)],
  'bar2': [Cell(0, 0), Cell(1, 0)],
  'bar3': [Cell(0, 0), Cell(1, 0), Cell(2, 0)],
  'bar4': [Cell(0, 0), Cell(1, 0), Cell(2, 0), Cell(3, 0)],
  'square': [Cell(0, 0), Cell(1, 0), Cell(0, 1), Cell(1, 1)],
  'ell': [Cell(0, 0), Cell(0, 1), Cell(1, 1)],
  'ell4': [Cell(0, 0), Cell(0, 1), Cell(0, 2), Cell(1, 2)],
  'tee': [Cell(0, 0), Cell(1, 0), Cell(2, 0), Cell(1, 1)],
};

/// A committed move is the only operation that enters the undo history.
class Puzzle {
  Puzzle(
    this.level, [
    Map<String, Placement>? saved,
    List<String>? savedOrder,
  ]) {
    if (saved != null && isLayoutValid(level, saved)) {
      placements.addAll(saved);
      placementOrder.addAll(
        savedOrder != null &&
                savedOrder.length == saved.length &&
                savedOrder.toSet().containsAll(saved.keys)
            ? savedOrder
            : saved.keys,
      );
    }
  }
  final Level level;
  final Map<String, Placement> placements = {};
  final List<String> placementOrder = [];
  final List<(Map<String, Placement>, List<String>)> _history = [];
  int revision = 0;
  int get packed => placements.length;
  bool get complete => packed == level.parcels.length;
  bool get canUndo => _history.isNotEmpty;

  bool canPlace(String id, Placement placement) =>
      isLayoutValid(level, {...placements}..[id] = placement);

  bool place(String id, Placement placement) {
    if (!canPlace(id, placement)) return false;
    if (placements[id]?.x == placement.x &&
        placements[id]?.y == placement.y &&
        placements[id]?.turns == placement.turns) {
      return true;
    }
    _history.add(({...placements}, [...placementOrder]));
    placements[id] = placement;
    placementOrder.remove(id);
    placementOrder.add(id);
    revision++;
    return true;
  }

  bool undo() {
    if (_history.isEmpty) return false;
    final (layout, order) = _history.removeLast();
    placements
      ..clear()
      ..addAll(layout);
    placementOrder
      ..clear()
      ..addAll(order);
    revision++;
    return true;
  }

  void restart() {
    placements.clear();
    placementOrder.clear();
    _history.clear();
    revision++;
  }
}

bool isLayoutValid(Level level, Map<String, Placement> placements) {
  final occupied = <Cell>{...level.blocked};
  final parcels = {for (final p in level.parcels) p.id: p};
  for (final entry in placements.entries) {
    final parcel = parcels[entry.key];
    if (parcel == null || entry.value.turns < 0 || entry.value.turns > 3) {
      return false;
    }
    if (!fitsCells(
      level.width,
      level.height,
      occupied,
      parcel.cellsAt(entry.value.turns),
      entry.value,
    )) {
      return false;
    }
    occupied.addAll(
      parcel
          .cellsAt(entry.value.turns)
          .map((cell) => cell + Cell(entry.value.x, entry.value.y)),
    );
  }
  return safetyConflicts(level, placements).isEmpty;
}

bool fitsCells(
  int width,
  int height,
  Set<Cell> occupied,
  List<Cell> cells,
  Placement placement,
) {
  if (placement.turns < 0 || placement.turns > 3) {
    return false;
  }
  for (final cell in cells) {
    final at = cell + Cell(placement.x, placement.y);
    if (at.x < 0 ||
        at.y < 0 ||
        at.x >= width ||
        at.y >= height ||
        occupied.contains(at)) {
      return false;
    }
  }
  return true;
}

/// Fixed seeds and shape lists make every puzzle and its reference solution stable.
final _baseLevels = List<Level>.unmodifiable(
  List.generate(30, (index) {
    final n = index + 1;
    final width = n <= 5
        ? 4
        : n <= 15 || n == 22 || n == 27
        ? 5
        : 6;
    final height = n <= 3
        ? 4
        : n <= 5
        ? 5
        : n <= 10
        ? 5
        : n <= 15
        ? 6
        : n <= 20
        ? 6
        : 7;
    final blocked = <Cell>{};
    if (n == 5 || n == 9 || n == 14 || n == 19 || n == 24 || n == 29) {
      blocked.add(Cell(width - 1, height - 1));
    }
    final types = <String>[];
    if (n == 1) {
      types.addAll(['single', 'bar2', 'bar3', 'square']);
    } else if (n <= 5) {
      types.addAll(['bar3', 'square', 'ell', 'bar2', 'ell']);
    } else if (n <= 15) {
      types.addAll(['square', 'ell4', 'bar3', 'ell', 'bar2', 'square', 'ell']);
      if (n > 10) types.add('bar3');
    } else {
      types.addAll([
        'tee',
        'ell4',
        'square',
        'bar4',
        'ell',
        'tee',
        'square',
        'bar3',
        'ell4',
        'bar2',
      ]);
      if (n <= 20) types.removeLast();
      if (n > 20) types.add('ell');
      if (n == 22 || n == 27) {
        types.remove('ell4');
        types.remove('bar2');
      }
    }
    final parcels = [
      for (var i = 0; i < types.length; i++)
        Parcel('L${n}P${i + 1}', shapes[types[i]]!),
    ];
    // The generated winning layout is deterministic and uses the same validity
    // check as player placements. Larger bays need a tighter exact-cover search.
    Map<String, Placement>? solution;
    if (n > 15) {
      solution = _findSolution(
        Level(n, width, height, blocked, parcels, const {}),
      );
    }
    for (var attempt = 0; attempt < 300 && solution == null; attempt++) {
      final random = Random(n * 7919 + attempt);
      final candidate = <String, Placement>{};
      final level = Level(n, width, height, blocked, parcels, const {});
      var ok = true;
      for (final parcel in parcels) {
        final options = <Placement>[
          for (var turn = 0; turn < 4; turn++)
            for (var y = 0; y < height; y++)
              for (var x = 0; x < width; x++) Placement(x, y, turn),
        ]..shuffle(random);
        final fitting = options
            .where((p) => isLayoutValid(level, {...candidate, parcel.id: p}))
            .toList();
        if (fitting.isEmpty) {
          ok = false;
          break;
        }
        candidate[parcel.id] = fitting.first;
      }
      if (ok) solution = candidate;
    }
    if (solution == null) throw StateError('No solution for level $n');
    return Level(n, width, height, blocked, parcels, solution);
  }),
);

/// How many campaign levels exist.
const totalLevels = 1500;

/// First 30 campaign levels. Levels 1-5 are the hand-tuned tutorial set;
/// everything after is generated and gets steadily harder.
final levels = List<Level>.unmodifiable(
  List.generate(30, (index) => levelAt(index + 1)),
);

final _levelCache = <int, Level>{};

/// Any campaign level 1..[totalLevels]. Generated lazily and cached.
Level levelAt(int number) {
  final n = number.clamp(1, totalLevels);
  if (n <= 5) return _baseLevels[n - 1];
  return _levelCache.putIfAbsent(n, () => _generateLevel(n));
}

typedef _Tier = ({int w, int h, int blocked, int spare, List<String> pool});

_Tier _tierFor(int n) {
  if (n <= 15) {
    return (
      w: 5,
      h: 5,
      blocked: n % 3 == 0 ? 1 : 0,
      spare: 2,
      pool: ['bar2', 'bar3', 'bar3', 'ell', 'ell', 'square', 'ell4'],
    );
  }
  if (n <= 30) {
    return (
      w: 5,
      h: 6,
      blocked: 1,
      spare: 2,
      pool: ['bar3', 'ell', 'ell', 'square', 'ell4', 'tee', 'bar4', 'bar2'],
    );
  }
  if (n <= 60) {
    return (
      w: 6,
      h: 6,
      blocked: 1 + n % 2,
      spare: 1,
      pool: ['ell', 'ell4', 'tee', 'square', 'bar3', 'bar4'],
    );
  }
  if (n <= 120) {
    return (
      w: 6,
      h: 7,
      blocked: 2,
      spare: n % 2,
      pool: ['ell', 'ell4', 'tee', 'tee', 'square', 'bar3', 'bar4'],
    );
  }
  if (n <= 250) {
    return (
      w: 7,
      h: 7,
      blocked: 2 + n % 2,
      spare: n % 2,
      pool: ['ell', 'ell4', 'tee', 'tee', 'square', 'bar3', 'bar4', 'ell4'],
    );
  }
  if (n <= 500) {
    return (
      w: 7,
      h: 8,
      blocked: 3,
      spare: 0,
      pool: ['ell', 'ell4', 'ell4', 'tee', 'tee', 'square', 'bar3', 'bar4'],
    );
  }
  if (n <= 900) {
    return (
      w: 8,
      h: 8,
      blocked: 3 + n % 2,
      spare: 0,
      pool: ['ell', 'ell4', 'ell4', 'tee', 'tee', 'square', 'bar4'],
    );
  }
  return (
    w: 8,
    h: 8,
    blocked: 4 + n % 3,
    spare: 0,
    pool: ['ell', 'ell4', 'ell4', 'tee', 'tee', 'tee', 'square'],
  );
}

/// Builds a level by randomly tiling the bay with parcels, so a valid
/// packing always exists. Seeded by the level number: stable across runs.
Level _generateLevel(int n) {
  final tier = _tierFor(n);
  for (var attempt = 0; attempt < 200; attempt++) {
    final random = Random(n * 7919 + attempt * 104729 + 13);
    final blocked = <Cell>{};
    while (blocked.length < tier.blocked) {
      blocked.add(Cell(random.nextInt(tier.w), random.nextInt(tier.h)));
    }
    final occupied = <Cell>{...blocked};
    // Free cells the player does not have to fill.
    final spare = <Cell>{};
    while (spare.length < tier.spare) {
      final c = Cell(random.nextInt(tier.w), random.nextInt(tier.h));
      if (!occupied.contains(c)) spare.add(c);
    }
    occupied.addAll(spare);

    final names = tier.pool.toSet().toList();
    final weight = {
      for (final s in names) s: tier.pool.where((p) => p == s).length,
    };
    final placed = <(String, Placement)>[];
    var nodes = 0;

    bool fill() {
      if (++nodes > 30000) return false;
      Cell? first;
      for (var y = 0; y < tier.h && first == null; y++) {
        for (var x = 0; x < tier.w; x++) {
          if (!occupied.contains(Cell(x, y))) {
            first = Cell(x, y);
            break;
          }
        }
      }
      if (first == null) return true;
      final options = <(String, Placement, List<Cell>)>[];
      for (final name in names) {
        final parcel = Parcel('t', shapes[name]!);
        final seen = <String>{};
        for (var turn = 0; turn < 4; turn++) {
          final cells = parcel.cellsAt(turn);
          for (final pivot in cells) {
            final at = Placement(first.x - pivot.x, first.y - pivot.y, turn);
            final pts = cells.map((c) => c + Cell(at.x, at.y)).toList();
            final key = (pts.map((c) => c.x * 100 + c.y).toList()..sort()).join(
              ',',
            );
            if (!seen.add(key)) continue;
            if (pts.every(
              (c) =>
                  c.x >= 0 &&
                  c.y >= 0 &&
                  c.x < tier.w &&
                  c.y < tier.h &&
                  !occupied.contains(c),
            )) {
              for (var k = 0; k < weight[name]!; k++) {
                options.add((name, at, pts));
              }
            }
          }
        }
      }
      options.shuffle(random);
      final tried = <String>{};
      for (final (name, at, pts) in options) {
        if (!tried.add('$name${at.x},${at.y},${at.turns}')) continue;
        occupied.addAll(pts);
        placed.add((name, at));
        if (fill()) return true;
        placed.removeLast();
        occupied.removeAll(pts);
      }
      return false;
    }

    if (!fill() || placed.length < 4) continue;
    final order = List<int>.generate(placed.length, (i) => i)..shuffle(random);
    final parcels = <Parcel>[];
    final solution = <String, Placement>{};
    for (var i = 0; i < order.length; i++) {
      final (name, at) = placed[order[i]];
      final id = 'L${n}P${i + 1}';
      parcels.add(Parcel(id, shapes[name]!));
      solution[id] = at;
    }
    final level = Level(n, tier.w, tier.h, blocked, parcels, solution);
    if (isLayoutValid(level, solution)) return level;
  }
  throw StateError('Could not generate level $n');
}

Map<String, Placement>? _findSolution(Level level) {
  final occupied = <Cell>{...level.blocked};
  final answer = <String, Placement>{};
  final spare =
      level.width * level.height -
      level.blocked.length -
      level.parcels.fold<int>(0, (sum, p) => sum + p.shape.length);
  var nodes = 0;
  bool search(int holes) {
    if (++nodes > 500000) return false;
    if (answer.length == level.parcels.length) return true;
    Cell? first;
    for (var y = 0; y < level.height && first == null; y++) {
      for (var x = 0; x < level.width; x++) {
        final c = Cell(x, y);
        if (!occupied.contains(c)) {
          first = c;
          break;
        }
      }
    }
    if (first == null) return false;
    final candidates = <(Parcel, Placement, List<Cell>)>[];
    for (final parcel in level.parcels) {
      if (answer.containsKey(parcel.id)) continue;
      final seen = <String>{};
      for (var turn = 0; turn < 4; turn++) {
        final cells = parcel.cellsAt(turn);
        for (final pivot in cells) {
          final at = Placement(first.x - pivot.x, first.y - pivot.y, turn);
          final points = cells.map((c) => c + Cell(at.x, at.y)).toList();
          final key = points.map((c) => '${c.x},${c.y}').join(';');
          if (!seen.add(key)) continue;
          if (points.every(
            (c) =>
                c.x >= 0 &&
                c.y >= 0 &&
                c.x < level.width &&
                c.y < level.height &&
                !occupied.contains(c),
          )) {
            candidates.add((parcel, at, points));
          }
        }
      }
    }
    candidates.shuffle(Random(level.number * 19 + nodes));
    for (final (parcel, at, points) in candidates) {
      occupied.addAll(points);
      answer[parcel.id] = at;
      if (search(holes)) return true;
      answer.remove(parcel.id);
      occupied.removeAll(points);
    }
    if (holes < spare) {
      occupied.add(first);
      if (search(holes + 1)) return true;
      occupied.remove(first);
    }
    return false;
  }

  return search(0) && isLayoutValid(level, answer) ? answer : null;
}

class DailyDelivery {
  const DailyDelivery(this.dateKey, this.level);
  final String dateKey;
  final Level level;
}

String localDateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// These are tightened variants of the campaign's thirty verified puzzle
/// designs. Parcel IDs and the extra blocked cell are fixed for each entry.
final dailyPool = List<Level>.unmodifiable(
  List.generate(30, (index) {
    final base = _baseLevels[index];
    final occupied = <Cell>{...base.blocked};
    for (final parcel in base.parcels) {
      final at = base.solution[parcel.id]!;
      occupied.addAll(
        parcel.cellsAt(at.turns).map((c) => c + Cell(at.x, at.y)),
      );
    }
    final spare = <Cell>[
      for (var y = 0; y < base.height; y++)
        for (var x = 0; x < base.width; x++)
          if (!occupied.contains(Cell(x, y))) Cell(x, y),
    ];
    if (spare.isEmpty) {
      throw StateError('Daily puzzle ${index + 1} has no spare cell');
    }
    final parcels = <Parcel>[
      for (var i = 0; i < base.parcels.length; i++)
        Parcel('D${index + 1}P${i + 1}', base.parcels[i].shape),
    ];
    final solution = <String, Placement>{
      for (var i = 0; i < parcels.length; i++)
        parcels[i].id: base.solution[base.parcels[i].id]!,
    };
    return Level(
      index + 1,
      base.width,
      base.height,
      {...base.blocked, spare[index % spare.length]},
      parcels,
      solution,
    );
  }),
);

DailyDelivery dailyDeliveryFor(DateTime localDate) {
  final day = DateTime.utc(
    localDate.year,
    localDate.month,
    localDate.day,
  ).difference(DateTime.utc(2020, 1, 1)).inDays;
  return DailyDelivery(
    localDateKey(localDate),
    dailyPool[day % dailyPool.length],
  );
}

class ProgressStore {
  ProgressStore(this.preferences);
  final SharedPreferences preferences;
  GarageStore get garage => GarageStore.forPreferences(preferences);
  int get unlocked => preferences.getInt('unlocked') ?? 1;
  Set<int> get completed =>
      (preferences.getStringList('completed') ?? []).map(int.parse).toSet();
  bool get haptics => preferences.getBool('haptics') ?? true;
  int get activeLevel => preferences.getInt('activeLevel') ?? unlocked;
  bool get specialChapterUnlocked => completed.contains(10) || unlocked > 10;
  Set<int> get specialCompleted =>
      (preferences.getStringList('special_completed') ?? [])
          .map(int.parse)
          .toSet();
  int get specialUnlocked {
    if (!specialChapterUnlocked) return 0;
    final done = specialCompleted;
    var next = 1;
    while (next < 15 && done.contains(next)) {
      next++;
    }
    return next;
  }

  bool get fragileChapterUnlocked => completed.contains(15) || unlocked > 15;
  Set<int> get fragileCompleted =>
      (preferences.getStringList('fragile_completed') ?? [])
          .map(int.parse)
          .toSet();
  int get fragileUnlocked {
    if (!fragileChapterUnlocked) return 0;
    final done = fragileCompleted;
    var next = 1;
    while (next < 15 && done.contains(next)) {
      next++;
    }
    return next;
  }

  String? get dailySessionDate => preferences.getString('daily_session_date');
  bool isDailyComplete(String dateKey) =>
      (preferences.getStringList('daily_completed') ?? []).contains(dateKey);

  DailyRun loadDailyRun(String dateKey, {Duration Function()? clock}) {
    try {
      final raw = preferences.getString('daily_run_$dateKey');
      if (raw != null) {
        final saved = DailyResult.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
        if (saved.dateKey == dateKey) {
          return DailyRun.fromResult(saved, clock: clock);
        }
      }
    } catch (_) {}
    return DailyRun(dateKey, clock: clock);
  }

  Future<void> saveDailyRun(DailyRun run) => preferences.setString(
    'daily_run_${run.dateKey}',
    jsonEncode(run.result.toJson()),
  );

  DailyResult? firstDailyResult(String dateKey) {
    try {
      final raw = preferences.getString('daily_result_$dateKey');
      if (raw == null) return null;
      final result = DailyResult.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
      return result.dateKey == dateKey ? result : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> setHaptics(bool value) => preferences.setBool('haptics', value);
  Future<void> savePuzzle(Puzzle puzzle) async {
    await preferences.setInt('activeLevel', puzzle.level.number);
    await preferences.setString(
      'layout_${puzzle.level.number}',
      jsonEncode(
        puzzle.placements.map((key, value) => MapEntry(key, value.toJson())),
      ),
    );
    await preferences.setStringList(
      'order_${puzzle.level.number}',
      puzzle.placementOrder,
    );
  }

  Map<String, Placement> loadLayout(Level level) {
    return _readLayout('layout_${level.number}', level);
  }

  List<String> loadOrder(Level level) =>
      preferences.getStringList('order_${level.number}') ?? [];

  Future<void> saveSpecialPuzzle(Puzzle puzzle) async {
    final number = puzzle.level.number;
    await preferences.setString(
      'special_layout_$number',
      jsonEncode(
        puzzle.placements.map((key, value) => MapEntry(key, value.toJson())),
      ),
    );
    await preferences.setStringList(
      'special_order_$number',
      puzzle.placementOrder,
    );
  }

  Map<String, Placement> loadSpecialLayout(Level level) =>
      _readLayout('special_layout_${level.number}', level);

  List<String> loadSpecialOrder(Level level) =>
      preferences.getStringList('special_order_${level.number}') ?? [];

  Future<void> saveFragilePuzzle(Puzzle puzzle) async {
    final number = puzzle.level.number;
    await preferences.setString(
      'fragile_layout_$number',
      jsonEncode(
        puzzle.placements.map((key, value) => MapEntry(key, value.toJson())),
      ),
    );
    await preferences.setStringList(
      'fragile_order_$number',
      puzzle.placementOrder,
    );
  }

  Map<String, Placement> loadFragileLayout(Level level) =>
      _readLayout('fragile_layout_${level.number}', level);

  List<String> loadFragileOrder(Level level) =>
      preferences.getStringList('fragile_order_${level.number}') ?? [];

  Future<int> finishFragile(int number) async {
    if (number < 1 || number > 15 || !fragileChapterUnlocked) return 0;
    final earned = await garage.awardFragile(number);
    final done = fragileCompleted..add(number);
    await preferences.setStringList(
      'fragile_completed',
      done.map((n) => '$n').toList(),
    );
    return earned;
  }

  Future<int> finishSpecial(int number) async {
    if (number < 1 || number > 15 || !specialChapterUnlocked) return 0;
    final earned = await garage.awardSpecial(number);
    final done = specialCompleted..add(number);
    await preferences.setStringList(
      'special_completed',
      done.map((n) => '$n').toList(),
    );
    return earned;
  }

  Map<String, Placement> _readLayout(String key, Level level) {
    try {
      final raw = preferences.getString(key);
      if (raw == null) return {};
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final layout = data.map(
        (key, value) =>
            MapEntry(key, Placement.fromJson(value as Map<String, dynamic>)),
      );
      return isLayoutValid(level, layout) ? layout : {};
    } catch (_) {
      return {};
    }
  }

  Future<void> saveDailyPuzzle(
    String dateKey,
    Puzzle puzzle, {
    DailyRun? run,
  }) async {
    await preferences.setString('daily_session_date', dateKey);
    await preferences.setString(
      'daily_layout_$dateKey',
      jsonEncode(
        puzzle.placements.map((key, value) => MapEntry(key, value.toJson())),
      ),
    );
    await preferences.setStringList(
      'daily_order_$dateKey',
      puzzle.placementOrder,
    );
    if (run != null) await saveDailyRun(run);
  }

  Map<String, Placement> loadDailyLayout(String dateKey, Level level) =>
      _readLayout('daily_layout_$dateKey', level);

  List<String> loadDailyOrder(String dateKey) =>
      preferences.getStringList('daily_order_$dateKey') ?? [];

  /// Returns true only for the first completion credited to this date.
  Future<bool> finishDaily(String dateKey, {DailyResult? result}) async {
    if (isDailyComplete(dateKey)) return false;
    if (result != null && result.dateKey != dateKey) {
      throw ArgumentError('Daily result date must match its session date');
    }
    await garage.awardDaily(dateKey);
    if (result != null) {
      await preferences.setString(
        'daily_result_$dateKey',
        jsonEncode(result.toJson()),
      );
    }
    final completedDates = preferences.getStringList('daily_completed') ?? [];
    await preferences.setStringList('daily_completed', [
      ...completedDates,
      dateKey,
    ]);
    return true;
  }

  Future<int> finishDailyWithReward(
    String dateKey, {
    DailyResult? result,
  }) async {
    if (isDailyComplete(dateKey)) return 0;
    if (result != null && result.dateKey != dateKey) {
      throw ArgumentError('Daily result date must match its session date');
    }
    final earned = await garage.awardDaily(dateKey);
    await finishDaily(dateKey, result: result);
    return earned;
  }

  Future<int> finish(Level level) async {
    final earned = await garage.awardCampaign(level.number);
    final done = completed..add(level.number);
    await preferences.setStringList(
      'completed',
      done.map((n) => '$n').toList(),
    );
    if (level.number < totalLevels && unlocked == level.number) {
      await preferences.setInt('unlocked', level.number + 1);
    }
    await preferences.setInt('activeLevel', unlocked);
    return earned;
  }
}
