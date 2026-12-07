import 'dart:math';

import 'game.dart';

/// Each route has a fixed cargo manifest. The seeded layout is its verified
/// example solution; players may find any other safe arrangement.
final fragileLevels = List<Level>.unmodifiable(
  List.generate(15, (index) {
    final number = index + 1;
    final width = number <= 3
        ? 4
        : number <= 8
        ? 5
        : 6;
    final height = width;
    final blocked = <Cell>{
      if (number >= 5) Cell(width - 1, 0),
      if (number >= 8) Cell(0, height - 1),
      if (number >= 12) Cell(width - 1, height - 1),
    };
    final manifests = <List<(String, CargoType)>>[
      [
        ('single', CargoType.fragile),
        ('single', CargoType.heavy),
        ('bar2', CargoType.standard),
      ],
      [
        ('bar2', CargoType.fragile),
        ('bar2', CargoType.heavy),
        ('square', CargoType.standard),
      ],
      [
        ('square', CargoType.fragile),
        ('bar2', CargoType.heavy),
        ('ell', CargoType.standard),
      ],
      [
        ('bar2', CargoType.fragile),
        ('bar2', CargoType.fragile),
        ('square', CargoType.heavy),
        ('ell', CargoType.standard),
      ],
      [
        ('ell', CargoType.fragile),
        ('square', CargoType.heavy),
        ('single', CargoType.heavy),
        ('bar3', CargoType.standard),
      ],
      [
        ('square', CargoType.fragile),
        ('bar2', CargoType.fragile),
        ('ell4', CargoType.heavy),
        ('bar2', CargoType.standard),
      ],
      [
        ('ell4', CargoType.fragile),
        ('bar2', CargoType.fragile),
        ('tee', CargoType.heavy),
        ('square', CargoType.standard),
      ],
      [
        ('square', CargoType.fragile),
        ('ell', CargoType.fragile),
        ('square', CargoType.heavy),
        ('bar3', CargoType.standard),
        ('bar2', CargoType.standard),
      ],
      [
        ('ell4', CargoType.fragile),
        ('ell', CargoType.fragile),
        ('tee', CargoType.heavy),
        ('bar4', CargoType.standard),
        ('square', CargoType.standard),
      ],
      [
        ('tee', CargoType.fragile),
        ('bar3', CargoType.fragile),
        ('ell4', CargoType.heavy),
        ('square', CargoType.standard),
        ('ell', CargoType.standard),
      ],
      [
        ('square', CargoType.fragile),
        ('ell4', CargoType.fragile),
        ('tee', CargoType.heavy),
        ('bar2', CargoType.heavy),
        ('bar3', CargoType.standard),
      ],
      [
        ('tee', CargoType.fragile),
        ('ell', CargoType.fragile),
        ('ell4', CargoType.heavy),
        ('square', CargoType.heavy),
        ('bar4', CargoType.standard),
      ],
      [
        ('ell4', CargoType.fragile),
        ('square', CargoType.fragile),
        ('tee', CargoType.heavy),
        ('ell', CargoType.heavy),
        ('bar3', CargoType.standard),
        ('bar2', CargoType.standard),
      ],
      [
        ('tee', CargoType.fragile),
        ('ell4', CargoType.fragile),
        ('square', CargoType.fragile),
        ('ell4', CargoType.heavy),
        ('bar3', CargoType.standard),
        ('ell', CargoType.standard),
      ],
      [
        ('tee', CargoType.fragile),
        ('ell4', CargoType.fragile),
        ('bar3', CargoType.fragile),
        ('tee', CargoType.heavy),
        ('square', CargoType.heavy),
        ('ell', CargoType.standard),
      ],
    ];
    final parcels = [
      for (var i = 0; i < manifests[index].length; i++)
        Parcel(
          'F${number}P${i + 1}',
          shapes[manifests[index][i].$1]!,
          type: manifests[index][i].$2,
        ),
    ];
    final shell = Level(number, width, height, blocked, parcels, const {});
    Map<String, Placement>? solution;
    for (var attempt = 0; attempt < 500 && solution == null; attempt++) {
      final candidate = <String, Placement>{};
      var solved = true;
      for (var i = 0; i < parcels.length; i++) {
        final parcel = parcels[i];
        final options = <Placement>[
          for (var turn = 0; turn < 4; turn++)
            for (var y = 0; y < height; y++)
              for (var x = 0; x < width; x++) Placement(x, y, turn),
        ]..shuffle(Random(number * 7919 + attempt * 101 + i * 17));
        final fit = options
            .where((at) => isLayoutValid(shell, {...candidate, parcel.id: at}))
            .firstOrNull;
        if (fit == null) {
          solved = false;
          break;
        }
        candidate[parcel.id] = fit;
      }
      if (solved) solution = candidate;
    }
    if (solution == null) {
      throw StateError('No safe solution for Fragile Freight $number');
    }
    final level = Level(number, width, height, blocked, parcels, solution);
    assert(isLayoutValid(level, solution));
    return level;
  }),
);
