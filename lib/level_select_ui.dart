import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'fragile.dart';
import 'game.dart';
import 'home_fx.dart';
import 'main.dart' show GameScreen, gold, ink, rust, sage;
import 'special.dart';

const _worldSize = 50;
const _worlds = totalLevels ~/ _worldSize;
const _worldNames = [
  'Sunny Docks',
  'Corner Store',
  'Harbor Run',
  'Mountain Pass',
  'Night Market',
  'Desert Depot',
  'River Barge',
  'Snow Route',
  'City Center',
  'Airport Cargo',
  'Farm Gate',
  'Rail Yard',
  'Island Ferry',
  'Canyon Road',
  'Neon District',
  'Lighthouse Pier',
  'Forest Mill',
  'Old Town',
  'Sky Bridge',
  'Salt Flats',
  'Crystal Cave',
  'Volcano Base',
  'Cloud Port',
  'Steel Works',
  'Glacier Gate',
  'Jungle Trail',
  'Moon Depot',
  'Storm Coast',
  'Golden Mile',
  'Legend Lane',
];

String _rank(int level) {
  if (level <= 5) return 'Rookie';
  if (level <= 30) return 'Driver';
  if (level <= 120) return 'Pro';
  if (level <= 400) return 'Expert';
  if (level <= 900) return 'Master';
  return 'Legend';
}

class LevelSelectScreen extends StatefulWidget {
  const LevelSelectScreen({super.key, required this.store});
  final ProgressStore store;
  @override
  State<LevelSelectScreen> createState() => _LevelSelectScreenState();
}

class _LevelSelectScreenState extends State<LevelSelectScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  )..repeatIfEnabled();
  ScrollController? _scroll;
  double Function(int level)? _offsetFor;
  int tab = 0;

  @override
  void dispose() {
    _loop.dispose();
    _scroll?.dispose();
    super.dispose();
  }

  ProgressStore get store => widget.store;
  int get _current => store.activeLevel.clamp(1, totalLevels);

  Future<void> _play(Widget game) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => game));
    if (mounted) setState(() {});
  }

  void _jump() {
    final c = _scroll;
    final f = _offsetFor;
    if (c == null || f == null || !c.hasClients) return;
    HapticFeedback.selectionClick();
    c.animateTo(
      f(_current).clamp(0.0, c.position.maxScrollExtent),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final done = store.completed;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: const Text(
          'Delivery Map',
          style: TextStyle(fontWeight: FontWeight.w900, color: ink),
        ),
      ),
      body: Stack(
        children: [
          Positioned.fill(child: HomeBackdrop(loop: _loop)),
          SafeArea(
            child: Column(
              children: [
                _summary(done.length),
                _tabs(),
                const SizedBox(height: 6),
                Expanded(
                  child: switch (tab) {
                    0 => _campaign(done),
                    1 => _chapter(special: true),
                    _ => _chapter(special: false),
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summary(int doneCount) {
    final level = _current;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
            colors: [Color(0xFF4A3B33), Color(0xFF2B211C)],
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: .25),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_rank(level).toUpperCase()}  •  NOW AT',
                    style: const TextStyle(
                      color: gold,
                      fontSize: 11,
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    'Level $level',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: doneCount / totalLevels,
                      minHeight: 8,
                      backgroundColor: Colors.white12,
                      color: gold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$doneCount of $totalLevels delivered',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Pressable(
              onTap: tab == 0 ? _jump : () => setState(() => tab = 0),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: rust,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Column(
                  children: [
                    Icon(Icons.my_location_rounded, color: Colors.white),
                    SizedBox(height: 2),
                    Text(
                      'Current',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabs() {
    Widget pill(int i, String label, IconData icon, bool locked) {
      final on = tab == i;
      return Expanded(
        child: Pressable(
          onTap: () => setState(() => tab = i),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: BoxDecoration(
              color: on ? rust : Colors.white.withValues(alpha: .7),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: on ? Colors.white : const Color(0xFFC4A77C),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  locked ? Icons.lock_rounded : icon,
                  size: 16,
                  color: on ? Colors.white : rust,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    color: on ? Colors.white : ink,
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          pill(0, 'Campaign', Icons.map_rounded, false),
          pill(
            1,
            'Special',
            Icons.alt_route_rounded,
            !store.specialChapterUnlocked,
          ),
          pill(
            2,
            'Fragile',
            Icons.wine_bar_rounded,
            !store.fragileChapterUnlocked,
          ),
        ],
      ),
    );
  }

  // ───────────── campaign: 1500 levels in worlds of 50 ─────────────

  Widget _campaign(Set<int> done) => LayoutBuilder(
    builder: (context, c) {
      final cell = (c.maxWidth - 32 - 40) / 5;
      const headerH = 74.0;
      final gridH = 10 * cell + 9 * 10;
      final worldH = headerH + gridH + 16;
      double offsetFor(int level) {
        final w = (level - 1) ~/ _worldSize;
        final row = ((level - 1) % _worldSize) ~/ 5;
        return max(
          0.0,
          w * worldH + headerH + row * (cell + 10) + cell / 2 - c.maxHeight / 2,
        );
      }

      _offsetFor = offsetFor;
      // Open straight at the level the player is on.
      _scroll ??= ScrollController(initialScrollOffset: offsetFor(_current));
      final unlocked = store.unlocked;
      final current = _current;
      return CustomScrollView(
        controller: _scroll,
        slivers: [
          for (var w = 0; w < _worlds; w++) ...[
            SliverToBoxAdapter(
              child: SizedBox(height: headerH, child: _worldHeader(w, done)),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 5,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                ),
                delegate: SliverChildBuilderDelegate((context, i) {
                  final n = w * _worldSize + i + 1;
                  return _LevelCell(
                    number: n,
                    complete: done.contains(n),
                    unlocked: n <= unlocked,
                    current: n == current,
                    loop: _loop,
                    onTap: () => _play(GameScreen(store: store, number: n)),
                  );
                }, childCount: _worldSize),
              ),
            ),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      );
    },
  );

  Widget _worldHeader(int w, Set<int> done) {
    var count = 0;
    for (var i = 1; i <= _worldSize; i++) {
      if (done.contains(w * _worldSize + i)) count++;
    }
    final flames = 1 + (w * 5) ~/ _worlds;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [Color(0xFFE2764A), Color(0xFFA9482A)],
              ),
              border: Border.all(color: Colors.white, width: 2),
            ),
            alignment: Alignment.center,
            child: Text(
              '${w + 1}',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 17,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _worldNames[w].toUpperCase(),
                  style: const TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: count / _worldSize,
                    minHeight: 6,
                    backgroundColor: Colors.white54,
                    color: sage,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Row(
            children: [
              for (var i = 0; i < 5; i++)
                Icon(
                  Icons.local_fire_department_rounded,
                  size: 16,
                  color: i < flames ? const Color(0xFFE2603A) : Colors.black12,
                ),
            ],
          ),
          const SizedBox(width: 8),
          Text(
            '$count/$_worldSize',
            style: const TextStyle(color: ink, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }

  // ───────────── special + fragile chapters ─────────────

  Widget _chapter({required bool special}) {
    final unlockedChapter = special
        ? store.specialChapterUnlocked
        : store.fragileChapterUnlocked;
    final count = special ? specialLevels.length : fragileLevels.length;
    final unlocked = special ? store.specialUnlocked : store.fragileUnlocked;
    final done = special ? store.specialCompleted : store.fragileCompleted;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            special ? 'SPECIAL DELIVERIES' : 'FRAGILE FREIGHT',
            style: const TextStyle(
              color: rust,
              fontWeight: FontWeight.w900,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            special
                ? (unlockedChapter
                      ? 'Pack for the order of the stops. The door is on the left.'
                      : 'Finish Campaign Level 10 to unlock this chapter.')
                : (unlockedChapter
                      ? 'Keep heavy cargo away from fragile boxes.'
                      : 'Finish Campaign Level 15 to unlock this chapter.'),
            style: const TextStyle(color: ink, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 5,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
            ),
            itemCount: count,
            itemBuilder: (context, index) {
              final n = index + 1;
              return _LevelCell(
                number: n,
                complete: done.contains(n),
                unlocked: n <= unlocked,
                current: n == unlocked && !done.contains(n),
                loop: _loop,
                label: special ? 'Special Delivery' : 'Fragile Freight',
                onTap: () => _play(
                  GameScreen(
                    store: store,
                    number: n,
                    special: special ? specialLevels[index] : null,
                    fragile: special ? null : fragileLevels[index],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _LevelCell extends StatelessWidget {
  const _LevelCell({
    required this.number,
    required this.complete,
    required this.unlocked,
    required this.current,
    required this.loop,
    required this.onTap,
    this.label = 'Level',
  });
  final int number;
  final bool complete, unlocked, current;
  final Animation<double> loop;
  final VoidCallback onTap;
  final String label;

  @override
  Widget build(BuildContext context) {
    final milestone = number % 10 == 0;
    final List<Color> colors = complete
        ? const [Color(0xFF8DB093), Color(0xFF557A5B)]
        : unlocked
        ? const [Color(0xFFF7C259), Color(0xFFE08A2E)]
        : const [Color(0xFFE6D9C5), Color(0xFFD3C3AB)];
    final Widget face = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
        ),
        border: Border.all(
          color: milestone && unlocked
              ? Colors.white
              : Colors.white.withValues(alpha: unlocked ? .55 : .3),
          width: milestone ? 2.5 : 1.5,
        ),
        boxShadow: unlocked
            ? [BoxShadow(color: colors.last, offset: const Offset(0, 3))]
            : null,
      ),
      child: Stack(
        children: [
          Center(
            child: unlocked
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$number',
                        style: TextStyle(
                          color: complete ? Colors.white : ink,
                          fontSize: number >= 1000 ? 16 : 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      if (complete)
                        const Icon(
                          Icons.check_circle_rounded,
                          size: 13,
                          color: Colors.white,
                        )
                      else if (current)
                        const Icon(
                          Icons.play_arrow_rounded,
                          size: 16,
                          color: ink,
                        ),
                    ],
                  )
                : const Icon(
                    Icons.lock_rounded,
                    size: 20,
                    color: Color(0xFF9A8B7B),
                  ),
          ),
          if (milestone)
            Positioned(
              top: 3,
              right: 4,
              child: Icon(
                Icons.star_rounded,
                size: 14,
                color: unlocked ? Colors.white : const Color(0xFFB5A590),
              ),
            ),
        ],
      ),
    );
    return Semantics(
      label:
          '$label $number, ${complete
              ? 'completed'
              : unlocked
              ? 'unlocked'
              : 'locked'}',
      button: unlocked,
      child: Pressable(
        onTap: unlocked
            ? () {
                HapticFeedback.selectionClick();
                onTap();
              }
            : () => HapticFeedback.lightImpact(),
        child: current
            ? AnimatedBuilder(
                animation: loop,
                builder: (_, child) {
                  final p = (sin(loop.value * 2 * pi * 8) + 1) / 2;
                  return Transform.scale(
                    scale: 1 + .06 * p,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: gold.withValues(alpha: .35 + .45 * p),
                            blurRadius: 8 + 10 * p,
                            spreadRadius: 1 + 2 * p,
                          ),
                        ],
                      ),
                      child: child,
                    ),
                  );
                },
                child: face,
              )
            : face,
      ),
    );
  }
}
