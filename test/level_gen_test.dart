import 'package:flutter_test/flutter_test.dart';
import 'package:parcel/game.dart';

void main() {
  test('all 1500 campaign levels are solvable and get harder', () {
    final sw = Stopwatch()..start();
    var prevCells = 0;
    for (var n = 1; n <= totalLevels; n++) {
      final level = levelAt(n);
      expect(level.number, n);
      expect(isLayoutValid(level, level.solution), isTrue, reason: 'level $n');
      expect(level.solution.length, level.parcels.length, reason: 'level $n');
      final cells = level.width * level.height;
      expect(cells >= prevCells, isTrue, reason: 'level $n shrank');
      prevCells = cells;
      expect(identical(levelAt(n), level), isTrue);
    }
    // ignore: avoid_print
    print(
      'generated in ${sw.elapsedMilliseconds} ms; '
      'L6=${levelAt(6).parcels.length}p ${levelAt(6).width}x${levelAt(6).height}, '
      'L100=${levelAt(100).parcels.length}p, L1500=${levelAt(1500).parcels.length}p '
      '${levelAt(1500).width}x${levelAt(1500).height}',
    );
  });
}
