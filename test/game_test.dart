import 'package:flutter_test/flutter_test.dart';
import 'package:parcel/game.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('rotation is clockwise and returns to the original shape', () {
    final p = Parcel('p', shapes['ell']!);
    expect(p.cellsAt(1).toSet(), {
      const Cell(0, 0),
      const Cell(1, 0),
      const Cell(0, 1),
    });
    expect(p.cellsAt(4).toSet(), p.shape.toSet());
  });

  test('collision and blocked cells are rejected', () {
    final level = Level(
      1,
      3,
      3,
      {const Cell(2, 2)},
      [Parcel('a', shapes['square']!), Parcel('b', shapes['bar2']!)],
      const {},
    );
    final puzzle = Puzzle(level);
    expect(puzzle.place('a', const Placement(0, 0, 0)), isTrue);
    expect(puzzle.place('b', const Placement(1, 0, 0)), isFalse);
    expect(puzzle.place('b', const Placement(2, 1, 1)), isFalse);
    expect(puzzle.packed, 1);
  });

  test('invalid placement rolls back without adding an undo entry', () {
    final p = Puzzle(levels.first);
    final id = p.level.parcels.first.id;
    expect(p.place(id, const Placement(0, 0, 0)), isTrue);
    expect(p.place(id, const Placement(-1, 0, 1)), isFalse);
    expect(p.placements[id]!.x, 0);
    expect(p.placements[id]!.turns, 0);
    expect(p.undo(), isTrue);
    expect(p.canUndo, isFalse);
    expect(p.packed, 0);
  });

  test('undo restores location and orientation', () {
    final p = Puzzle(levels.first);
    final id = p.level.parcels.first.id;
    expect(p.place(id, const Placement(0, 0, 0)), isTrue);
    expect(p.place(id, const Placement(3, 3, 1)), isTrue);
    expect(p.undo(), isTrue);
    expect(p.placements[id]!.x, 0);
    expect(p.placements[id]!.turns, 0);
  });

  test(
    'in-progress layout saves and restores; corrupt layout resets',
    () async {
      SharedPreferences.setMockInitialValues({});
      final store = ProgressStore(await SharedPreferences.getInstance());
      final puzzle = Puzzle(levels.first);
      final id = puzzle.level.parcels.first.id;
      puzzle.place(id, const Placement(2, 2, 1));
      await store.savePuzzle(puzzle);
      expect(store.activeLevel, 1);
      expect(
        Puzzle(
          levels.first,
          store.loadLayout(levels.first),
        ).placements[id]!.turns,
        1,
      );
      await store.preferences.setString('layout_1', '{bad json');
      expect(store.loadLayout(levels.first), isEmpty);
    },
  );

  test(
    'completing a level unlocks next and replay keeps later progress',
    () async {
      SharedPreferences.setMockInitialValues({});
      final store = ProgressStore(await SharedPreferences.getInstance());
      await store.finish(levels[4]);
      expect(store.unlocked, 1);
      await store.finish(levels.first);
      expect(store.unlocked, 2);
      await store.finish(levels.first);
      expect(store.unlocked, 2);
      expect(store.completed, containsAll([1, 5]));
    },
  );

  test('all thirty reference layouts are valid and complete', () {
    expect(levels, hasLength(30));
    for (final level in levels) {
      expect(
        level.solution.length,
        level.parcels.length,
        reason: 'Level ${level.number} must pack every parcel',
      );
      expect(
        isLayoutValid(level, level.solution),
        isTrue,
        reason: 'Level ${level.number} has an invalid reference layout',
      );
      expect(
        level.parcels.map((p) => p.id).toSet().length,
        level.parcels.length,
      );
    }
  });
}
