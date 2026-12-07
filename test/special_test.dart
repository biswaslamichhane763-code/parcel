import 'package:flutter_test/flutter_test.dart';
import 'package:parcel/game.dart';
import 'package:parcel/hints.dart';
import 'package:parcel/special.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('all 15 reference layouts pack and unload in stop order', () {
    expect(specialLevels, hasLength(15));
    for (final route in specialLevels) {
      expect(isLayoutValid(route.level, route.level.solution), isTrue);
      final result = checkUnload(route, route.level.solution);
      expect(result.success, isTrue, reason: 'Special ${route.number}');
      expect(result.order, hasLength(route.level.parcels.length));
      final stops = result.order.map(route.stopOf).toList();
      expect(stops, orderedEquals([...stops]..sort()));
      if (route.number <= 3) {
        expect(route.stops.values.toSet(), {1, 2});
        expect(
          route.level.parcels.every(
            (p) =>
                p.shape.length == 1 ||
                p.shape.length == 2 ||
                p.shape.length == 3 ||
                p.shape.length == 4,
          ),
          isTrue,
        );
      }
    }
    expect(specialLevels[3].level.blocked, isNotEmpty);
    expect(specialLevels[8].stops.values.toSet(), {1, 2, 3});
  });

  test('a later stop blocks an earlier stop without changing the board', () {
    const first = Parcel('first', [Cell(0, 0)]);
    const later = Parcel('later', [Cell(0, 0)]);
    const layout = {'first': Placement(2, 0, 0), 'later': Placement(0, 0, 0)};
    final route = SpecialLevel(
      const Level(1, 3, 1, {}, [first, later], layout),
      const {'first': 1, 'later': 2},
    );
    final board = {...layout};
    final result = checkUnload(route, board);
    expect(result.success, isFalse);
    expect(result.blockedParcelId, 'first');
    expect(result.blockingParcelId, 'later');
    expect(result.obstructionCells, contains(const Cell(0, 0)));
    expect(result.message(route), 'The Stop 2 crate blocks Stop 1.');
    expect(board, layout);
  });

  test('blocked cells obstruct the whole footprint of an irregular crate', () {
    const parcel = Parcel('ell', [Cell(0, 0), Cell(0, 1), Cell(1, 1)]);
    const layout = {'ell': Placement(2, 0, 0)};
    final route = SpecialLevel(
      Level(1, 4, 3, {const Cell(1, 1)}, const [parcel], layout),
      const {'ell': 1},
    );
    final result = checkUnload(route, layout);
    expect(result.success, isFalse);
    expect(result.obstructionCells, contains(const Cell(1, 1)));
  });

  test('same-stop parcels repeatedly unload before a later stop', () {
    const parcels = [
      Parcel('front', [Cell(0, 0)]),
      Parcel('back', [Cell(0, 0)]),
      Parcel('last', [Cell(0, 0)]),
    ];
    const layout = {
      'front': Placement(0, 0, 0),
      'back': Placement(2, 0, 0),
      'last': Placement(3, 0, 0),
    };
    final route = SpecialLevel(
      const Level(1, 4, 1, {}, parcels, layout),
      const {'front': 1, 'back': 1, 'last': 2},
    );
    expect(checkUnload(route, layout).order, ['front', 'back', 'last']);
  });

  test('route-aware hint always leaves a valid unload completion', () {
    for (final route in specialLevels) {
      final puzzle = Puzzle(route.level);
      for (var i = 0; i < route.level.parcels.length; i++) {
        final hint = solveHint(HintSnapshot(puzzle, special: route));
        expect(
          hint.kind,
          HintKind.placement,
          reason: 'Special ${route.number}, move $i',
        );
        expect(puzzle.place(hint.parcelId!, hint.placement!), isTrue);
      }
      expect(checkUnload(route, puzzle.placements).success, isTrue);
    }
  });

  test('route-aware hint works after an alternate legal first move', () {
    final route = specialLevels.first;
    final puzzle = Puzzle(route.level);
    final moved = route.level.parcels[2].id;
    expect(puzzle.place(moved, const Placement(0, 3, 0)), isTrue);
    expect(route.level.solution[moved]!.y, isNot(3));
    while (!puzzle.complete) {
      final hint = solveHint(HintSnapshot(puzzle, special: route));
      expect(hint.kind, HintKind.placement);
      expect(puzzle.place(hint.parcelId!, hint.placement!), isTrue);
    }
    expect(checkUnload(route, puzzle.placements).success, isTrue);
  });

  test(
    'existing Level 10 completion unlocks separate chapter progress',
    () async {
      SharedPreferences.setMockInitialValues({
        'unlocked': 11,
        'completed': [for (var n = 1; n <= 10; n++) '$n'],
        'layout_11': '{}',
      });
      final store = ProgressStore(await SharedPreferences.getInstance());
      expect(store.specialChapterUnlocked, isTrue);
      expect(store.specialUnlocked, 1);
      final puzzle = Puzzle(specialLevels.first.level);
      puzzle.place(puzzle.level.parcels.first.id, const Placement(0, 0, 0));
      await store.saveSpecialPuzzle(puzzle);
      final saved = store.loadSpecialLayout(puzzle.level);
      expect(saved.keys, puzzle.placements.keys);
      expect(
        saved.values.single.toJson(),
        puzzle.placements.values.single.toJson(),
      );
      await store.finishSpecial(1);
      expect(store.specialUnlocked, 2);
      expect(store.unlocked, 11);
      expect(store.completed, contains(10));
      expect(store.preferences.getString('layout_11'), '{}');
    },
  );
}
