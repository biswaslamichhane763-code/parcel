import 'package:flutter_test/flutter_test.dart';
import 'package:parcel/fragile.dart';
import 'package:parcel/game.dart';
import 'package:parcel/hints.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Level pairLevel(
    Parcel fragile,
    Parcel heavy, {
    int width = 6,
    int height = 6,
  }) => Level(1, width, height, const {}, [fragile, heavy], const {});

  test(
    'edge contact fails, diagonal contact and both placement orders work',
    () {
      final level = pairLevel(
        Parcel('f', shapes['single']!, type: CargoType.fragile),
        Parcel('h', shapes['single']!, type: CargoType.heavy),
      );
      final puzzle = Puzzle(level);
      expect(puzzle.place('f', const Placement(1, 1, 0)), isTrue);
      expect(puzzle.place('h', const Placement(2, 1, 0)), isFalse);
      expect(puzzle.placements.containsKey('h'), isFalse);
      expect(puzzle.place('h', const Placement(2, 2, 0)), isTrue);
      final reverse = Puzzle(level);
      expect(reverse.place('h', const Placement(2, 1, 0)), isTrue);
      expect(reverse.place('f', const Placement(1, 1, 0)), isFalse);
      expect(reverse.place('f', const Placement(1, 2, 0)), isTrue);
      expect(reverse.complete, isTrue);
    },
  );

  test('rotated L and T cells are checked beyond their anchor', () {
    final l = Parcel('f', shapes['ell4']!, type: CargoType.fragile);
    final t = Parcel('h', shapes['tee']!, type: CargoType.heavy);
    final level = pairLevel(l, t);
    final conflict = {
      'f': const Placement(0, 0, 1),
      'h': const Placement(1, 1, 1),
    };
    expect(safetyConflicts(level, conflict), isNotEmpty);
    expect(isLayoutValid(level, conflict), isFalse);
    expect(
      isLayoutValid(level, {
        'f': const Placement(0, 0, 1),
        'h': const Placement(3, 3, 1),
      }),
      isTrue,
    );
  });

  test(
    'invalid rearrangement leaves the previous placement and undo intact',
    () {
      final level = pairLevel(
        Parcel('f', shapes['single']!, type: CargoType.fragile),
        Parcel('h', shapes['bar2']!, type: CargoType.heavy),
      );
      final puzzle = Puzzle(level);
      expect(puzzle.place('f', const Placement(0, 0, 0)), isTrue);
      expect(puzzle.place('h', const Placement(3, 3, 0)), isTrue);
      final revision = puzzle.revision;
      expect(puzzle.place('h', const Placement(1, 0, 0)), isFalse);
      expect(puzzle.placements['h']!.x, 3);
      expect(puzzle.revision, revision);
      expect(puzzle.undo(), isTrue);
      expect(puzzle.placements.containsKey('h'), isFalse);
    },
  );

  test('all 15 example solutions satisfy the gameplay validator', () {
    expect(fragileLevels, hasLength(15));
    for (final level in fragileLevels) {
      expect(level.solution, hasLength(level.parcels.length));
      expect(
        isLayoutValid(level, level.solution),
        isTrue,
        reason: 'Fragile ${level.number}',
      );
      final puzzle = Puzzle(level);
      for (final parcel in level.parcels) {
        expect(puzzle.place(parcel.id, level.solution[parcel.id]!), isTrue);
      }
      expect(puzzle.complete, isTrue);
    }
  });

  test('hint gives a safe step with a safe completion', () async {
    final level = fragileLevels.first;
    final puzzle = Puzzle(level);
    for (var i = 0; i < level.parcels.length; i++) {
      final hint = await HintService().request(puzzle);
      expect(hint?.kind, HintKind.placement);
      expect(puzzle.canPlace(hint!.parcelId!, hint.placement!), isTrue);
      expect(puzzle.place(hint.parcelId!, hint.placement!), isTrue);
    }
    expect(puzzle.complete, isTrue);
    expect(isLayoutValid(level, puzzle.placements), isTrue);
  });

  test('hint completes an alternate safe starting arrangement', () async {
    final level = fragileLevels.first;
    final puzzle = Puzzle(level);
    expect(puzzle.place(level.parcels[0].id, const Placement(0, 0, 0)), isTrue);
    expect(puzzle.place(level.parcels[1].id, const Placement(3, 3, 0)), isTrue);
    final hint = await HintService().request(puzzle);
    expect(hint?.kind, HintKind.placement);
    expect(puzzle.place(hint!.parcelId!, hint.placement!), isTrue);
    expect(puzzle.complete, isTrue);
    expect(isLayoutValid(level, puzzle.placements), isTrue);
  });

  test('older untyped parcels remain Standard', () {
    expect(Parcel('old', shapes['single']!).type, CargoType.standard);
    expect(
      levels.first.parcels.every((p) => p.type == CargoType.standard),
      isTrue,
    );
  });

  test('chapter unlock, saved layout, and reward survive replay', () async {
    SharedPreferences.setMockInitialValues({
      'completed': ['15'],
      'unlocked': 16,
    });
    final prefs = await SharedPreferences.getInstance();
    final store = ProgressStore(prefs);
    expect(store.fragileChapterUnlocked, isTrue);
    expect(store.fragileUnlocked, 1);
    final level = fragileLevels.first;
    final puzzle = Puzzle(level);
    final parcel = level.parcels.first;
    puzzle.place(parcel.id, level.solution[parcel.id]!);
    await store.saveFragilePuzzle(puzzle);
    expect(
      store.loadFragileLayout(level)[parcel.id]!.x,
      level.solution[parcel.id]!.x,
    );
    expect(await store.finishFragile(1), 30);
    expect(await store.finishFragile(1), 0);
    expect(store.fragileUnlocked, 2);
    expect(store.garage.state.claims, contains('fragile:1'));
    expect(store.completed, contains(15));
    expect(store.specialCompleted, isEmpty);
  });
}
