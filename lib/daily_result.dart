class DailyResult {
  const DailyResult({
    required this.dateKey,
    required this.elapsedMilliseconds,
    required this.moves,
    required this.hints,
  });

  final String dateKey;
  final int elapsedMilliseconds;
  final int moves;
  final int hints;

  String get formattedTime {
    final seconds = elapsedMilliseconds ~/ 1000;
    final hours = seconds ~/ 3600;
    final minutes = (seconds ~/ 60) % 60;
    final remainder = seconds % 60;
    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:${remainder.toString().padLeft(2, '0')}';
    }
    return '${(seconds ~/ 60).toString().padLeft(2, '0')}:${remainder.toString().padLeft(2, '0')}';
  }

  String get challenge =>
      'I packed the $dateKey Daily Delivery in $moves moves. Can you beat it?';

  Map<String, Object> toJson() => {
    'date': dateKey,
    'elapsedMs': elapsedMilliseconds,
    'moves': moves,
    'hints': hints,
  };

  static DailyResult fromJson(Map<String, dynamic> json) => DailyResult(
    dateKey: json['date'] as String,
    elapsedMilliseconds: (json['elapsedMs'] as int).clamp(0, 1 << 53),
    moves: (json['moves'] as int).clamp(0, 1 << 53),
    hints: (json['hints'] as int).clamp(0, 1 << 53),
  );
}

/// Counts only time spent in an active Daily Delivery screen.
class DailyRun {
  DailyRun(
    this.dateKey, {
    int elapsedMilliseconds = 0,
    this.moves = 0,
    this.hints = 0,
    Duration Function()? clock,
  }) : _savedMilliseconds = elapsedMilliseconds {
    final stopwatch = Stopwatch()..start();
    _now = clock ?? () => stopwatch.elapsed;
  }

  final String dateKey;
  int moves;
  int hints;
  int _savedMilliseconds;
  late final Duration Function() _now;
  Duration? _startedAt;

  bool get running => _startedAt != null;

  void resume() => _startedAt ??= _now();

  void pause() {
    final start = _startedAt;
    if (start == null) return;
    _savedMilliseconds += (_now() - start).inMilliseconds.clamp(0, 1 << 53);
    _startedAt = null;
  }

  void recordMove() => moves++;
  void recordHint() => hints++;

  DailyResult get result {
    final start = _startedAt;
    final runningMilliseconds = start == null
        ? 0
        : (_now() - start).inMilliseconds.clamp(0, 1 << 53);
    return DailyResult(
      dateKey: dateKey,
      elapsedMilliseconds: _savedMilliseconds + runningMilliseconds,
      moves: moves,
      hints: hints,
    );
  }

  static DailyRun fromResult(DailyResult saved, {Duration Function()? clock}) =>
      DailyRun(
        saved.dateKey,
        elapsedMilliseconds: saved.elapsedMilliseconds,
        moves: saved.moves,
        hints: saved.hints,
        clock: clock,
      );
}
