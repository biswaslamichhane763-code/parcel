import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ads.dart';
import 'game.dart';
import 'hints.dart';
import 'endless.dart';
import 'endless_ui.dart';
import 'realistic_visuals.dart';
import 'special.dart';
import 'fragile.dart';
import 'daily_result.dart';
import 'daily_result_ui.dart';
import 'garage.dart';
import 'garage_ui.dart';
import 'home_fx.dart';
import 'level_select_ui.dart';
import 'rewards.dart';
import 'settings_ui.dart';

// endless_ui.dart gets TruckFrame / ParcelTile / ParcelPainter through here.
export 'realistic_visuals.dart';
export 'level_select_ui.dart' show LevelSelectScreen;
export 'settings_ui.dart' show SettingsScreen;

const cream = Color(0xFFF7EBD5);
const ink = Color(0xFF382E29);
const rust = Color(0xFFB95F3B);
const gold = Color(0xFFE9AF55);
const sage = Color(0xFF6F8D73);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  await GarageStore.forPreferences(prefs).ensureMigrated();
  runApp(ParcelStackApp(store: ProgressStore(prefs)));
  // After runApp: the consent form needs the app's screen to appear on.
  unawaited(Ads.init());
}

class ParcelStackApp extends StatelessWidget {
  const ParcelStackApp({super.key, required this.store});
  final ProgressStore store;
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Parcel Stack',
    theme: ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: cream,
      colorScheme: ColorScheme.fromSeed(seedColor: rust, surface: cream),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontSize: 42,
          fontWeight: FontWeight.w900,
          color: ink,
          letterSpacing: -1.8,
        ),
        headlineSmall: TextStyle(
          fontSize: 25,
          fontWeight: FontWeight.w800,
          color: ink,
        ),
        bodyLarge: TextStyle(color: ink, fontWeight: FontWeight.w600),
      ),
    ),
    home: HomeScreen(store: store),
  );
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.store});
  final ProgressStore store;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  Timer? _midnightTimer;
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  )..repeatIfEnabled();
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..playIntro();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleMidnight();
  }

  void _scheduleMidnight() {
    _midnightTimer?.cancel();
    final now = DateTime.now();
    final next = DateTime(now.year, now.month, now.day + 1);
    _midnightTimer = Timer(
      next.difference(now) + const Duration(seconds: 1),
      () {
        if (mounted) setState(() {});
        _scheduleMidnight();
      },
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() {});
      _scheduleMidnight();
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    _intro.dispose();
    _midnightTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) setState(() {});
  }

  Future<void> _newEndless(
    EndlessStore store, {
    required bool replacing,
  }) async {
    if (replacing) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Start a new run?'),
          content: const Text(
            'Your current Endless Cargo run will be replaced.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('New Run'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    final game = EndlessGame(seed: DateTime.now().microsecondsSinceEpoch);
    await store.save(game);
    if (mounted) await _open(EndlessGameScreen(store: store, game: game));
  }

  @override
  Widget build(BuildContext context) {
    final today = dailyDeliveryFor(DateTime.now());
    final dailyComplete = widget.store.isDailyComplete(today.dateKey);
    final firstDailyResult = widget.store.firstDailyResult(today.dateKey);
    final endlessStore = EndlessStore(widget.store.preferences);
    final savedRun = endlessStore.load();
    final level = widget.store.activeLevel.clamp(1, totalLevels);
    final doneCount = widget.store.completed.length;

    Widget reveal(int i, Widget child) => Reveal(
      controller: _intro,
      start: (0.07 * i).clamp(0.0, 0.6),
      child: child,
    );

    final garage = widget.store.garage;
    final adsLeft = garage.adsLeftToday();

    final dailyCard = FeatureCard(
      loop: _loop,
      anim: CardAnim.flame,
      icon: Icons.local_fire_department_rounded,
      title: 'Daily Delivery',
      subtitle: dailyComplete
          ? 'Done today. Tap to play again'
          : 'A fresh puzzle, one per day',
      badge: dailyComplete ? '✓ DONE' : 'NEW',
      colors: const [Color(0xFFF7C259), Color(0xFFE08A2E)],
      dark: false,
      trailing: dailyComplete && firstDailyResult != null
          ? GestureDetector(
              onTap: () => _open(DailyResultScreen(result: firstDailyResult)),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .65),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'View first result',
                  style: TextStyle(
                    color: ink,
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            )
          : null,
      onTap: () {
        final session = dailyDeliveryFor(DateTime.now());
        _open(
          GameScreen(
            store: widget.store,
            number: session.level.number,
            daily: session,
          ),
        );
      },
    );

    final endlessCard = FeatureCard(
      loop: _loop,
      anim: CardAnim.orbit,
      phase: 2,
      icon: Icons.all_inclusive_rounded,
      title: 'Endless Cargo',
      subtitle: savedRun == null
          ? 'How long can you keep stacking?'
          : 'Run in progress. Tap to resume',
      badge: '${endlessStore.best}',
      badgeIcon: Icons.star_rounded,
      colors: const [Color(0xFF4A3B33), Color(0xFF2B211C)],
      dark: true,
      onTap: () => savedRun == null
          ? _newEndless(endlessStore, replacing: false)
          : _open(EndlessGameScreen(store: endlessStore, game: savedRun)),
      trailing: savedRun == null
          ? null
          : Tooltip(
              message: 'New run',
              child: GestureDetector(
                onTap: () => _newEndless(endlessStore, replacing: true),
                child: const Icon(
                  Icons.restart_alt_rounded,
                  color: gold,
                  size: 22,
                ),
              ),
            ),
    );

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(child: HomeBackdrop(loop: _loop)),
          LayoutBuilder(
            builder: (context, c) {
              final top = MediaQuery.paddingOf(context).top;
              final bottom = MediaQuery.paddingOf(context).bottom;
              return FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.topCenter,
                child: SizedBox(
                  width: c.maxWidth,
                  height: max(c.maxHeight, 760.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // ── hero banner with corner controls ──
                      SizedBox(
                        height: 196 + top,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: ClipRRect(
                                borderRadius: const BorderRadius.vertical(
                                  bottom: Radius.circular(34),
                                ),
                                child: HeroScene(intro: _intro),
                              ),
                            ),
                            Positioned(
                              left: 16,
                              top: top + 10,
                              child: TokenPill(
                                balance: garage.state.balance,
                                onTap: () => _open(
                                  GarageScreen(store: widget.store.garage),
                                ),
                              ),
                            ),
                            Positioned(
                              right: 14,
                              top: top + 8,
                              child: Column(
                                children: [
                                  CornerButton(
                                    icon: Icons.settings_rounded,
                                    tooltip: 'Settings',
                                    onTap: () => _open(
                                      SettingsScreen(store: widget.store),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  AnimatedBuilder(
                                    animation: _loop,
                                    builder: (_, child) => Transform.scale(
                                      scale:
                                          1 +
                                          .07 *
                                              max(
                                                0.0,
                                                sin(_loop.value * pi * 16),
                                              ),
                                      child: child,
                                    ),
                                    child: CornerButton(
                                      icon: Icons.smart_display_rounded,
                                      tooltip: 'Watch ad for tokens',
                                      color: Colors.white,
                                      background: const LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          Color(0xFFF7C259),
                                          Color(0xFFE0782E),
                                        ],
                                      ),
                                      badge: adsLeft > 0
                                          ? '+${GarageStore.adReward}'
                                          : null,
                                      onTap: () async {
                                        await watchAdForTokens(
                                          context,
                                          widget.store.garage,
                                        );
                                        if (mounted) setState(() {});
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(20, 0, 20, 12 + bottom),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Spacer(flex: 2),
                              Center(
                                child: AnimatedTitle(
                                  loop: _loop,
                                  intro: _intro,
                                ),
                              ),
                              const SizedBox(height: 6),
                              reveal(
                                2,
                                const Text(
                                  'A little room for every delivery.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Color(0xFF79685B),
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const Spacer(flex: 2),
                              reveal(
                                3,
                                Row(
                                  children: [
                                    Expanded(
                                      child: StatChip(
                                        loop: _loop,
                                        icon: Icons.flag_rounded,
                                        prefix: 'Level ',
                                        value: level,
                                        color: sage,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: StatChip(
                                        loop: _loop,
                                        icon: Icons.inventory_2_rounded,
                                        prefix: '',
                                        value: doneCount,
                                        suffix: ' done',
                                        color: rust,
                                        phase: 1,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: StatChip(
                                        loop: _loop,
                                        icon: Icons.emoji_events_rounded,
                                        prefix: 'Best ',
                                        value: endlessStore.best,
                                        color: const Color(0xFFC98A1E),
                                        phase: 2,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Spacer(flex: 2),
                              reveal(
                                4,
                                PlayButton(
                                  loop: _loop,
                                  subtitle: 'Level $level',
                                  onTap: () => _open(
                                    GameScreen(
                                      store: widget.store,
                                      number: level,
                                    ),
                                  ),
                                ),
                              ),
                              const Spacer(),
                              reveal(
                                5,
                                IntrinsicHeight(
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Expanded(child: dailyCard),
                                      const SizedBox(width: 12),
                                      Expanded(child: endlessCard),
                                    ],
                                  ),
                                ),
                              ),
                              const Spacer(),
                              reveal(
                                6,
                                Row(
                                  children: [
                                    Expanded(
                                      child: MiniTile(
                                        loop: _loop,
                                        anim: MiniAnim.pulse,
                                        icon: Icons.grid_view_rounded,
                                        label: 'Levels',
                                        detail: '$doneCount / $totalLevels',
                                        onTap: () => _open(
                                          LevelSelectScreen(
                                            store: widget.store,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: MiniTile(
                                        loop: _loop,
                                        anim: MiniAnim.sway,
                                        icon: Icons.local_shipping_rounded,
                                        label: 'Garage',
                                        detail: 'Paints & depots',
                                        onTap: () => _open(
                                          GarageScreen(
                                            store: widget.store.garage,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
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
            },
          ),
        ],
      ),
    );
  }
}

class BigButton extends StatelessWidget {
  const BigButton(
    this.label,
    this.icon,
    this.onPressed, {
    super.key,
    this.secondary = false,
  });
  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool secondary;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 56,
    child: FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: secondary ? const Color(0xFFE8D5B8) : rust,
        foregroundColor: secondary ? ink : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(
        label,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
      ),
    ),
  );
}

class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.store,
    required this.number,
    this.daily,
    this.special,
    this.fragile,
    this.hintService,
  });
  final ProgressStore store;
  final int number;
  final DailyDelivery? daily;
  final SpecialLevel? special;
  final Level? fragile;
  final HintService? hintService;
  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late Puzzle puzzle;
  late int currentNumber;
  SpecialLevel? special;
  Level? fragile;
  DailyRun? dailyRun;
  String? selected;
  int turns = 0;
  Placement? preview;
  bool draggingBoard = false;
  bool invalid = false;
  bool departing = false;
  bool snapping = false;
  bool instructionDismissed = false;
  bool hintBusy = false;
  HintResult? hintResult;
  UnloadResult? unloadFailure;
  bool unloading = false;
  int earnedTokens = 0;
  String? slidingId;
  final Set<String> unloadedIds = {};
  late final AnimationController unloadController =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 300),
      )..addListener(() {
        if (mounted && unloading) setState(() {});
      });
  late final HintService hintService = widget.hintService ?? HintService();
  final boardKey = GlobalKey();
  late final AnimationController confetti = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  final ScrollController trayController = ScrollController();

  @override
  void dispose() {
    dailyRun?.pause();
    if (dailyRun != null && !puzzle.complete) {
      widget.store.saveDailyRun(dailyRun!);
    }
    WidgetsBinding.instance.removeObserver(this);
    unloadController.dispose();
    confetti.dispose();
    trayController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    special = widget.special;
    fragile = widget.fragile;
    _load(widget.number);
    WidgetsBinding.instance.addPostFrameCallback((_) => _levelAd());
  }

  /// Video ad when the player reaches level 3, 5, 7, … (main levels only).
  Future<void> _levelAd() async {
    if (special != null || fragile != null || widget.daily != null) return;
    await Ads.maybeShowLevelAd(widget.store.preferences, currentNumber);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final run = dailyRun;
    if (run == null) return;
    if (state == AppLifecycleState.resumed) {
      if (!puzzle.complete && !departing) run.resume();
    } else {
      run.pause();
      widget.store.saveDailyRun(run);
    }
  }

  void _load(int number) {
    currentNumber = number;
    final level =
        fragile ?? special?.level ?? widget.daily?.level ?? levelAt(number);
    final saved = fragile != null
        ? widget.store.loadFragileLayout(level)
        : special != null
        ? widget.store.loadSpecialLayout(level)
        : widget.daily == null
        ? widget.store.loadLayout(level)
        : widget.store.loadDailyLayout(widget.daily!.dateKey, level);
    final savedOrder = fragile != null
        ? widget.store.loadFragileOrder(level)
        : special != null
        ? widget.store.loadSpecialOrder(level)
        : widget.daily == null
        ? widget.store.loadOrder(level)
        : widget.store.loadDailyOrder(widget.daily!.dateKey);
    final completedLayout =
        saved.length == level.parcels.length &&
        (special == null || widget.store.specialCompleted.contains(number)) &&
        (fragile == null || widget.store.fragileCompleted.contains(number));
    puzzle = Puzzle(level, completedLayout ? null : saved, savedOrder);
    dailyRun = widget.daily == null
        ? null
        : widget.store.isDailyComplete(widget.daily!.dateKey)
        ? DailyRun(widget.daily!.dateKey)
        : widget.store.loadDailyRun(widget.daily!.dateKey);
    dailyRun?.resume();
    selected = null;
    turns = 0;
    preview = null;
    departing = false;
    snapping = false;
    hintResult = null;
    hintBusy = false;
    unloadFailure = null;
    unloading = false;
    earnedTokens = 0;
    slidingId = null;
    unloadedIds.clear();
    instructionDismissed = saved.isNotEmpty;
    _savePuzzle();
  }

  Future<void> _savePuzzle() => fragile != null
      ? widget.store.saveFragilePuzzle(puzzle)
      : special != null
      ? widget.store.saveSpecialPuzzle(puzzle)
      : widget.daily == null
      ? widget.store.savePuzzle(puzzle)
      : widget.store.saveDailyPuzzle(
          widget.daily!.dateKey,
          puzzle,
          run: dailyRun,
        );

  /// Takes [cost] tokens for a helper action, or explains why it can't.
  Future<bool> _pay(int cost) async {
    final ok = await widget.store.garage.spend(cost);
    if (!mounted) return false;
    if (!ok) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Not enough tokens (needs $cost). Watch a video on the home '
              'screen for +${GarageStore.adReward}.',
            ),
          ),
        );
    }
    setState(() {});
    return ok;
  }

  Future<void> _requestHint() async {
    if (hintBusy || (puzzle.complete && special == null)) return;
    if (!await _pay(GarageStore.hintCost)) return;
    final target = puzzle;
    setState(() {
      hintBusy = true;
      hintResult = null;
    });
    final result = await hintService.request(target, special: special);
    final useful =
        result?.kind == HintKind.placement ||
        result?.kind == HintKind.removeParcel;
    if (!useful) {
      // No hint was given, so the player keeps their tokens.
      await widget.store.garage.refund(GarageStore.hintCost);
    }
    if (!mounted || !identical(puzzle, target)) {
      if (mounted) setState(() => hintBusy = false);
      return;
    }
    setState(() {
      hintBusy = false;
      hintResult = result;
      if (result?.kind == HintKind.placement) {
        selected = result!.parcelId;
        turns = result.placement!.turns;
        preview = null;
      } else if (result?.kind == HintKind.removeParcel) {
        selected = result!.parcelId;
        turns = result.placement?.turns ?? puzzle.placements[selected]!.turns;
        preview = null;
      }
    });
    if (result == null) return;
    if (result.kind != HintKind.timedOut) {
      dailyRun?.recordHint();
      if (dailyRun != null) await widget.store.saveDailyRun(dailyRun!);
    }
    if (!mounted) return;
    if (result.kind == HintKind.timedOut) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Hint took too long. Try again.')),
      );
    } else if (result.kind == HintKind.rearrange) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            puzzle.canUndo
                ? 'No single move frees a solution. Undo or Restart.'
                : 'No single move frees a solution. Restart to try again.',
          ),
        ),
      );
    }
  }

  void _select(String id) {
    setState(() {
      final sameParcel = selected == id;
      selected = id;
      if (!sameParcel) turns = puzzle.placements[id]?.turns ?? 0;
      preview = null;
      invalid = false;
      if (!sameParcel) hintResult = null;
    });
  }

  Future<void> _rotateSelected() async {
    if (selected == null) return;
    if (!await _pay(GarageStore.rotateCost)) return;
    final id = selected;
    if (id == null) return;
    final next = (turns + 1) % 4;
    final placed = puzzle.placements[id];
    final hinted = hintResult?.placement;
    if (placed != null && hinted == null && preview == null) {
      final rotated = Placement(placed.x, placed.y, next);
      if (puzzle.canPlace(id, rotated)) {
        turns = next;
        _commit(rotated);
        return;
      }
    }
    setState(() {
      turns = next;
      final anchor = preview ?? hinted ?? placed;
      if (anchor != null) {
        preview = Placement(anchor.x, anchor.y, next);
      }
    });
  }

  void _scrollTray(double delta) {
    if (!trayController.hasClients) return;
    final next = (trayController.offset + delta).clamp(
      0.0,
      trayController.position.maxScrollExtent,
    );
    trayController.animateTo(
      next.toDouble(),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  void _feedback(bool good) {
    if (widget.store.haptics) {
      good ? HapticFeedback.selectionClick() : HapticFeedback.lightImpact();
    }
    if (!good) {
      setState(() => invalid = true);
      Future.delayed(const Duration(milliseconds: 350), () {
        if (mounted) setState(() => invalid = false);
      });
    } else {
      setState(() => snapping = true);
      Future.delayed(const Duration(milliseconds: 130), () {
        if (mounted) setState(() => snapping = false);
      });
    }
  }

  Future<void> _commit(Placement at) async {
    if (selected == null || unloading) return;
    final beforeRevision = puzzle.revision;
    final good = puzzle.place(selected!, at);
    _feedback(good);
    if (!good) {
      if (fragile != null &&
          safetyConflicts(puzzle.level, {
            ...puzzle.placements,
            selected!: at,
          }).isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Keep heavy cargo away from fragile boxes.'),
          ),
        );
      }
      setState(() => preview = null);
      return;
    }
    if (puzzle.revision != beforeRevision) dailyRun?.recordMove();
    instructionDismissed = true;
    setState(() {
      hintResult = null;
      unloadFailure = null;
      preview = null;
      selected = null;
    });
    final complete = puzzle.complete;
    if (complete) dailyRun?.pause();
    await _savePuzzle();
    if (!mounted) return;
    if (complete && special == null) {
      if (widget.daily == null) {
        earnedTokens = fragile == null
            ? await widget.store.finish(puzzle.level)
            : await widget.store.finishFragile(puzzle.level.number);
      } else {
        earnedTokens = await widget.store.finishDailyWithReward(
          widget.daily!.dateKey,
          result: dailyRun?.result,
        );
      }
      if (!mounted) return;
      setState(() => departing = true);
      confetti.forward(from: 0);
      await Future.delayed(const Duration(milliseconds: 850));
      if (mounted) _showComplete();
    }
  }

  Future<void> _checkDelivery() async {
    final route = special;
    if (route == null || !puzzle.complete || unloading) return;
    final result = checkUnload(route, puzzle.placements);
    if (!result.success) {
      setState(() {
        unloadFailure = result;
        hintResult = null;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(result.message(route))));
      return;
    }
    earnedTokens = await widget.store.finishSpecial(route.number);
    if (!mounted) return;
    setState(() {
      unloading = true;
      unloadFailure = null;
      selected = null;
    });
    for (final id in result.order) {
      if (!mounted) return;
      setState(() => slidingId = id);
      await unloadController.forward(from: 0);
      if (!mounted) return;
      setState(() {
        unloadedIds.add(id);
        slidingId = null;
      });
    }
    if (!mounted) return;
    setState(() => departing = true);
    confetti.forward(from: 0);
    await Future.delayed(const Duration(milliseconds: 850));
    if (mounted) _showComplete();
  }

  Cell? _cellAt(Offset global, double cellSize) {
    final box = boardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return null;
    final local = box.globalToLocal(global);
    return Cell((local.dx / cellSize).floor(), (local.dy / cellSize).floor());
  }

  /// Cell for a parcel dragged from the tray. [tileTopLeft] is the drag
  /// feedback's top-left; the parcel is drawn centred inside that tile, so
  /// use the parcel's visual centre and snap to the nearest in-bounds cell.
  Cell? _dropCell(String id, Offset tileTopLeft, double cellSize) {
    final box = boardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return null;
    final parcel = puzzle.level.parcels.firstWhere((p) => p.id == id);
    final cells = parcel.cellsAt(turns);
    final w = cells.map((c) => c.x).reduce(max) + 1;
    final h = cells.map((c) => c.y).reduce(max) + 1;
    final tileWidth = max(82.0, w * 24.0 + 22);
    const tileHeight = 96.0;
    final centre = box.globalToLocal(
      tileTopLeft + Offset(tileWidth / 2, tileHeight / 2),
    );
    final level = puzzle.level;
    final x = (centre.dx / cellSize - w / 2).round();
    final y = (centre.dy / cellSize - h / 2).round();
    // Ignore drags that are clearly outside the truck.
    if (x < -w || y < -h || x > level.width || y > level.height) return null;
    return Cell(
      x.clamp(0, max(0, level.width - w)),
      y.clamp(0, max(0, level.height - h)),
    );
  }

  void _onBoardTap(Offset global, double size) {
    final cell = _cellAt(global, size);
    if (cell == null) return;
    final hit = _parcelAt(cell);
    if (selected == null && hit != null) {
      _select(hit);
      return;
    }
    if (selected != null) {
      _commit(Placement(cell.x, cell.y, turns));
    }
  }

  String? _parcelAt(Cell cell) {
    for (final p in puzzle.level.parcels) {
      final at = puzzle.placements[p.id];
      if (at == null) continue;
      if (p.cellsAt(at.turns).any((c) => c + Cell(at.x, at.y) == cell)) {
        return p.id;
      }
    }
    return null;
  }

  Future<void> _showPauseMenu() async {
    if (unloading || departing) return;
    final timed = !puzzle.complete;
    if (timed) dailyRun?.pause();
    final choice = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        Widget option(
          String value,
          IconData icon,
          String label,
          Color bg,
          Color fg,
        ) {
          return Padding(
            padding: const EdgeInsets.only(top: 10),
            child: SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: bg,
                  foregroundColor: fg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                    letterSpacing: .5,
                  ),
                ),
                onPressed: () => Navigator.pop(dialogContext, value),
                icon: Icon(icon),
                label: Text(label),
              ),
            ),
          );
        }

        return AlertDialog(
          backgroundColor: cream,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: const BorderSide(color: gold, width: 3),
          ),
          icon: const Icon(Icons.pause_circle_rounded, color: rust, size: 48),
          title: const Text(
            'Paused',
            style: TextStyle(color: ink, fontWeight: FontWeight.w900),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${puzzle.packed}/${puzzle.level.parcels.length} parcels packed',
                style: const TextStyle(color: ink, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              option(
                'resume',
                Icons.play_arrow_rounded,
                'Resume',
                sage,
                Colors.white,
              ),
              option(
                'restart',
                Icons.restart_alt_rounded,
                'Restart',
                rust,
                Colors.white,
              ),
              option(
                'menu',
                Icons.home_rounded,
                'Main Menu',
                ink,
                Colors.white,
              ),
            ],
          ),
        );
      },
    );
    if (!mounted) return;
    if (choice == 'menu') {
      await offerMainMenuAd(context, widget.store.garage);
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
      return;
    }
    if (timed) dailyRun?.resume();
    if (choice == 'restart') await _restart(confirm: false);
  }

  Future<void> _restart({bool confirm = true}) async {
    if (confirm && puzzle.packed > 0) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Restart this delivery?'),
          content: const Text('All parcels will return to the tray.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Restart'),
            ),
          ],
        ),
      );
      if (yes != true) return;
    }
    setState(() {
      puzzle.restart();
      selected = null;
      preview = null;
      hintResult = null;
      unloadFailure = null;
    });
    await _savePuzzle();
  }

  void _showComplete() {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: cream,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: const BorderSide(color: gold, width: 3),
        ),
        icon: const _CompleteBadge(),
        title: Text(
          special != null
              ? 'Special Delivery complete!'
              : fragile != null
              ? 'Fragile Freight complete!'
              : widget.daily != null
              ? 'Daily Delivery complete!'
              : puzzle.level.number == totalLevels
              ? 'All Levels Complete!'
              : 'Delivery complete!',
        ),
        content: Text(
          '${special != null
              ? 'Every stop unloaded in the right order.'
              : fragile != null
              ? 'Fragile shipments are safely separated from heavy cargo.'
              : 'Everything is packed. The truck is on its way!'}\n'
          '${earnedTokens > 0 ? '+$earnedTokens Delivery Tokens' : 'Already rewarded'}',
        ),
        actions: [
          if (widget.daily != null && dailyRun != null)
            TextButton.icon(
              onPressed: () => Navigator.of(dialogContext).push(
                MaterialPageRoute(
                  builder: (_) => DailyResultScreen(result: dailyRun!.result),
                ),
              ),
              icon: const Icon(Icons.share_rounded),
              label: const Text('Share Result'),
            ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              if (special != null || fragile != null) {
                puzzle.restart();
                await _savePuzzle();
              }
              if (mounted) setState(() => _load(currentNumber));
            },
            child: const Text('Replay'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              if (special != null && special!.number < specialLevels.length) {
                setState(() {
                  special = specialLevels[special!.number];
                  _load(special!.number);
                });
              } else if (special != null) {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => LevelSelectScreen(store: widget.store),
                  ),
                );
              } else if (fragile != null &&
                  fragile!.number < fragileLevels.length) {
                setState(() {
                  fragile = fragileLevels[fragile!.number];
                  _load(fragile!.number);
                });
              } else if (fragile != null) {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => LevelSelectScreen(store: widget.store),
                  ),
                );
              } else if (widget.daily != null) {
                Navigator.pop(context);
              } else if (puzzle.level.number < totalLevels) {
                setState(() => _load(puzzle.level.number + 1));
                _levelAd();
              } else {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => LevelSelectScreen(store: widget.store),
                  ),
                );
              }
            },
            child: Text(
              special != null
                  ? special!.number < specialLevels.length
                        ? 'Next Delivery'
                        : 'Level Select'
                  : fragile != null
                  ? fragile!.number < fragileLevels.length
                        ? 'Next Freight'
                        : 'Level Select'
                  : widget.daily != null
                  ? 'Home'
                  : puzzle.level.number < totalLevels
                  ? 'Next Level'
                  : 'Level Select',
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final level = puzzle.level;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _showPauseMenu();
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: rust,
          surfaceTintColor: Colors.transparent,
          foregroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
          systemOverlayStyle: SystemUiOverlayStyle.light,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(22)),
          ),
          clipBehavior: Clip.antiAlias,
          leading: IconButton(
            tooltip: 'Pause',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: _showPauseMenu,
          ),
          flexibleSpace: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFD9774A), rust, Color(0xFF7E3A22)],
              ),
              border: Border(bottom: BorderSide(color: gold, width: 3)),
            ),
          ),
          titleSpacing: 4,
          title: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.local_shipping_rounded, color: gold, size: 22),
                const SizedBox(width: 8),
                Text(
                  special != null
                      ? 'Special ${special!.number}'
                      : fragile != null
                      ? 'Fragile ${fragile!.number}'
                      : widget.daily == null
                      ? 'Level ${level.number}'
                      : 'Daily • ${widget.daily!.dateKey}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                    fontSize: 21,
                    shadows: [
                      Shadow(color: Color(0x66000000), offset: Offset(0, 2)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(right: 6),
                padding: const EdgeInsets.fromLTRB(3, 3, 9, 3),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: .22),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CoinIcon(size: 22),
                    const SizedBox(width: 5),
                    Text(
                      '${widget.store.garage.state.balance}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            _packedPill(level),
          ],
        ),
        bottomNavigationBar: const BannerAdBar(),
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFBF0DC), Color(0xFFF3DDB8), Color(0xFFEBC896)],
            ),
          ),
          child: Stack(
            children: [
              SafeArea(
                child: AbsorbPointer(
                  absorbing: unloading,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: Column(
                      children: [
                        _progressBar(level),
                        const SizedBox(height: 10),
                        const Text(
                          'CARGO BAY',
                          style: TextStyle(
                            letterSpacing: 3,
                            fontWeight: FontWeight.w900,
                            color: rust,
                          ),
                        ),
                        if (special != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.keyboard_double_arrow_left_rounded,
                                  color: rust,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'LOADING DOOR  •  STOP 1 FIRST',
                                  style: TextStyle(
                                    color: rust,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (special?.number == 1 && !instructionDismissed)
                          TweenAnimationBuilder<double>(
                            tween: Tween(begin: 16, end: -16),
                            duration: const Duration(milliseconds: 1100),
                            builder: (context, x, child) => Transform.translate(
                              offset: Offset(x, 0),
                              child: child,
                            ),
                            child: const Text(
                              '← Slide parcels toward the door. Stop 1 unloads first.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: ink,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, area) {
                              // Use the truck's real frame size so the board is as
                              // big as the space allows. Hint text floats on top,
                              // so it never shrinks or resizes the board.
                              final cell = min(
                                (area.maxWidth - TruckFrame.extraWidth) /
                                    level.width,
                                (area.maxHeight - TruckFrame.extraHeight) /
                                    level.height,
                              ).clamp(14.0, 64.0);
                              final boardWidth = cell * level.width;
                              final boardHeight = cell * level.height;
                              return Stack(
                                fit: StackFit.expand,
                                children: [
                                  Positioned.fill(
                                    child: Center(
                                      child: AnimatedSlide(
                                        duration: const Duration(
                                          milliseconds: 780,
                                        ),
                                        curve: Curves.easeInCubic,
                                        offset: departing
                                            ? const Offset(1.4, 0)
                                            : Offset.zero,
                                        child: TruckFrame(
                                          width: boardWidth,
                                          height: boardHeight,
                                          paintId: widget
                                              .store
                                              .garage
                                              .state
                                              .equippedPaint,
                                          warehouseId: widget
                                              .store
                                              .garage
                                              .state
                                              .equippedWarehouse,
                                          child: DragTarget<String>(
                                            onMove: (details) {
                                              final at = _dropCell(
                                                details.data,
                                                details.offset,
                                                cell,
                                              );
                                              if (at != null) {
                                                setState(() {
                                                  selected = details.data;
                                                  preview = Placement(
                                                    at.x,
                                                    at.y,
                                                    turns,
                                                  );
                                                });
                                              }
                                            },
                                            onLeave: (_) =>
                                                setState(() => preview = null),
                                            onAcceptWithDetails: (details) {
                                              final at = _dropCell(
                                                details.data,
                                                details.offset,
                                                cell,
                                              );
                                              if (at != null) {
                                                _commit(
                                                  Placement(at.x, at.y, turns),
                                                );
                                              }
                                            },
                                            builder:
                                                (
                                                  context,
                                                  candidates,
                                                  rejects,
                                                ) => GestureDetector(
                                                  onTapUp: (d) => _onBoardTap(
                                                    d.globalPosition,
                                                    cell,
                                                  ),
                                                  onPanStart: (d) {
                                                    final hitCell = _cellAt(
                                                      d.globalPosition,
                                                      cell,
                                                    );
                                                    final hit = hitCell == null
                                                        ? null
                                                        : _parcelAt(hitCell);
                                                    if (hit != null) {
                                                      _select(hit);
                                                      draggingBoard = true;
                                                    }
                                                  },
                                                  onPanUpdate: (d) {
                                                    if (!draggingBoard ||
                                                        selected == null) {
                                                      return;
                                                    }
                                                    final at = _cellAt(
                                                      d.globalPosition,
                                                      cell,
                                                    );
                                                    if (at != null) {
                                                      setState(
                                                        () =>
                                                            preview = Placement(
                                                              at.x,
                                                              at.y,
                                                              turns,
                                                            ),
                                                      );
                                                    }
                                                  },
                                                  onPanEnd: (_) {
                                                    draggingBoard = false;
                                                    if (preview != null) {
                                                      _commit(preview!);
                                                    }
                                                  },
                                                  child: AnimatedScale(
                                                    scale: snapping ? 1.025 : 1,
                                                    duration: const Duration(
                                                      milliseconds: 130,
                                                    ),
                                                    child: CustomPaint(
                                                      key: boardKey,
                                                      size: Size(
                                                        boardWidth,
                                                        boardHeight,
                                                      ),
                                                      painter: BoardPainter(
                                                        level,
                                                        puzzle.placements,
                                                        selected,
                                                        preview,
                                                        preview != null &&
                                                            selected != null &&
                                                            puzzle.canPlace(
                                                              selected!,
                                                              preview!,
                                                            ),
                                                        invalid,
                                                        hintResult,
                                                        special: special,
                                                        failure: unloadFailure,
                                                        unloadedIds:
                                                            unloadedIds,
                                                        slidingId: slidingId,
                                                        slideProgress:
                                                            unloadController
                                                                .value,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    left: 0,
                                    right: 0,
                                    bottom: 0,
                                    child: IgnorePointer(
                                      child: Center(
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                          ),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (fragile != null &&
                                                  fragile!.number == 1 &&
                                                  !instructionDismissed)
                                                const Padding(
                                                  padding: EdgeInsets.only(
                                                    top: 10,
                                                  ),
                                                  child: Text(
                                                    'Fragile boxes and heavy crates must not share an edge. Corners are safe.',
                                                    textAlign: TextAlign.center,
                                                    style: TextStyle(
                                                      color: ink,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                ),
                                              if (special == null &&
                                                  fragile == null &&
                                                  level.number == 1 &&
                                                  !instructionDismissed)
                                                const Padding(
                                                  padding: EdgeInsets.only(
                                                    top: 12,
                                                  ),
                                                  child: Text(
                                                    'Drag a parcel here, or tap a parcel then a square.',
                                                    textAlign: TextAlign.center,
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ),
                                              if (unloadFailure != null)
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        top: 10,
                                                      ),
                                                  child: Text(
                                                    unloadFailure!.message(
                                                      special!,
                                                    ),
                                                    textAlign: TextAlign.center,
                                                    style: const TextStyle(
                                                      color: rust,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                    ),
                                                  ),
                                                ),
                                              if (hintResult?.kind ==
                                                  HintKind.placement)
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        top: 10,
                                                      ),
                                                  child: Text(
                                                    'Hint: place the highlighted parcel in the gold outline.',
                                                    textAlign: TextAlign.center,
                                                    style: const TextStyle(
                                                      color: rust,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                ),
                                              if (hintResult?.kind ==
                                                  HintKind.removeParcel)
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        top: 10,
                                                      ),
                                                  child: Text(
                                                    'Move the red parcel to the gold outline.',
                                                    textAlign: TextAlign.center,
                                                    style: const TextStyle(
                                                      color: rust,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                ),
                                              if (preview != null &&
                                                  selected != null &&
                                                  fragile != null &&
                                                  safetyConflicts(level, {
                                                    ...puzzle.placements,
                                                    selected!: preview!,
                                                  }).isNotEmpty)
                                                const Padding(
                                                  padding: EdgeInsets.only(
                                                    top: 8,
                                                  ),
                                                  child: Text(
                                                    'Keep heavy cargo away from fragile boxes.',
                                                    textAlign: TextAlign.center,
                                                    style: TextStyle(
                                                      color: rust,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                ),
                                              if (preview != null &&
                                                  selected != null &&
                                                  puzzle.placements.containsKey(
                                                    selected,
                                                  ) &&
                                                  !puzzle.canPlace(
                                                    selected!,
                                                    preview!,
                                                  ) &&
                                                  safetyConflicts(level, {
                                                    ...puzzle.placements,
                                                    selected!: preview!,
                                                  }).isEmpty)
                                                const Padding(
                                                  padding: EdgeInsets.only(
                                                    top: 8,
                                                  ),
                                                  child: Text(
                                                    'The rotated preview needs open space. Tap another square to move it.',
                                                    textAlign: TextAlign.center,
                                                    style: TextStyle(
                                                      color: rust,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Text(
                              'PARCEL TRAY',
                              style: TextStyle(
                                letterSpacing: 2,
                                fontWeight: FontWeight.w900,
                                color: rust,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                selected == null
                                    ? ''
                                    : '${level.parcels.firstWhere((p) => p.id == selected).type.label} • ${turns * 90}°',
                                textAlign: TextAlign.center,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: ink,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            Text(
                              '${level.parcels.length - puzzle.packed} left',
                              style: const TextStyle(color: ink),
                            ),
                            IconButton(
                              tooltip: 'Scroll tray left',
                              visualDensity: VisualDensity.compact,
                              onPressed: () => _scrollTray(-160),
                              icon: const Icon(Icons.chevron_left),
                            ),
                            IconButton(
                              tooltip: 'Scroll tray right',
                              visualDensity: VisualDensity.compact,
                              onPressed: () => _scrollTray(160),
                              icon: const Icon(Icons.chevron_right),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Container(
                          height: 118,
                          decoration: BoxDecoration(
                            color: const Color(0xFFE3CCAA),
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x338C6749),
                                offset: Offset(0, 5),
                              ),
                            ],
                          ),
                          child: Scrollbar(
                            controller: trayController,
                            thumbVisibility: true,
                            child: ListView(
                              controller: trayController,
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.all(10),
                              children: [
                                for (final parcel in level.parcels)
                                  if (!puzzle.placements.containsKey(parcel.id))
                                    Padding(
                                      padding: const EdgeInsets.only(right: 9),
                                      child: Draggable<String>(
                                        affinity: Axis.vertical,
                                        data: parcel.id,
                                        onDragStarted: () => _select(parcel.id),
                                        onDragEnd: (_) =>
                                            setState(() => preview = null),
                                        feedback: Material(
                                          color: Colors.transparent,
                                          child: ParcelTile(
                                            parcel: parcel,
                                            turns: selected == parcel.id
                                                ? turns
                                                : 0,
                                            selected: true,
                                            stop: special?.stops[parcel.id],
                                          ),
                                        ),
                                        childWhenDragging: Opacity(
                                          opacity: .3,
                                          child: ParcelTile(
                                            parcel: parcel,
                                            turns: turns,
                                            stop: special?.stops[parcel.id],
                                          ),
                                        ),
                                        child: GestureDetector(
                                          onTap: () => selected == parcel.id
                                              ? _rotateSelected()
                                              : _select(parcel.id),
                                          child: ParcelTile(
                                            parcel: parcel,
                                            turns: selected == parcel.id
                                                ? turns
                                                : 0,
                                            selected: selected == parcel.id,
                                            stop: special?.stops[parcel.id],
                                          ),
                                        ),
                                      ),
                                    ),
                                const SizedBox(width: 240),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (special != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: puzzle.complete && !unloading
                                    ? _checkDelivery
                                    : null,
                                icon: const Icon(Icons.door_front_door_rounded),
                                label: const Text('Check Delivery'),
                              ),
                            ),
                          ),
                        Row(
                          children: [
                            Expanded(
                              child: ActionButton(
                                hintBusy ? 'Thinking' : 'Hint',
                                Icons.lightbulb_outline_rounded,
                                hintBusy ? null : _requestHint,
                                cost: GarageStore.hintCost,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ActionButton(
                                'Rotate',
                                Icons.rotate_right_rounded,
                                selected == null ? null : _rotateSelected,
                                cost: GarageStore.rotateCost,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ActionButton(
                                'Undo',
                                Icons.undo_rounded,
                                puzzle.canUndo
                                    ? () async {
                                        if (!await _pay(GarageStore.undoCost)) {
                                          return;
                                        }
                                        if (!puzzle.canUndo) return;
                                        setState(() {
                                          puzzle.undo();
                                          selected = null;
                                          preview = null;
                                          hintResult = null;
                                          unloadFailure = null;
                                        });
                                        await _savePuzzle();
                                      }
                                    : null,
                                cost: GarageStore.undoCost,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ActionButton(
                                'Restart',
                                Icons.restart_alt_rounded,
                                _restart,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: confetti,
                    builder: (_, _) => confetti.isAnimating
                        ? CustomPaint(painter: _ConfettiPainter(confetti.value))
                        : const SizedBox.shrink(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _packedPill(Level level) => Padding(
    padding: const EdgeInsets.only(right: 12),
    child: Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF4D9),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: gold, width: 2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.inventory_2_rounded, size: 15, color: rust),
            const SizedBox(width: 6),
            Text(
              '${puzzle.packed}/${level.parcels.length}',
              semanticsLabel:
                  '${puzzle.packed} of ${level.parcels.length} parcels packed',
              style: const TextStyle(
                color: ink,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _progressBar(Level level) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: puzzle.packed / level.parcels.length),
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
        builder: (_, v, _) => LinearProgressIndicator(
          value: v,
          minHeight: 10,
          backgroundColor: Colors.white70,
          color: v >= 1 ? sage : gold,
        ),
      ),
    ),
  );
}

class ActionButton extends StatelessWidget {
  const ActionButton(
    this.label,
    this.icon,
    this.onPressed, {
    super.key,
    this.cost,
  });
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  /// Token price shown as a small coin badge, if the action costs tokens.
  final int? cost;

  Color get _color => switch (label) {
    'Hint' || 'Thinking' => const Color(0xFFC98A1E),
    'Rotate' => const Color(0xFF557A5B),
    'Restart' => const Color(0xFFA9482A),
    _ => const Color(0xFF4A3B33),
  };

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final base = enabled ? _color : const Color(0xFFCDBFA9);
    final dark = HSLColor.fromColor(base)
        .withLightness(
          (HSLColor.fromColor(base).lightness - .14).clamp(0.0, 1.0),
        )
        .toColor();
    return Semantics(
      label: label,
      button: true,
      child: GestureDetector(
        onTap: onPressed == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onPressed!();
              },
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: enabled ? 1 : .75,
          child: Container(
            height: 62,
            decoration: BoxDecoration(
              color: base,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.white.withValues(alpha: enabled ? .5 : .25),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(color: dark, offset: Offset(0, enabled ? 4 : 2)),
              ],
            ),
            child: Stack(
              children: [
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 24, color: Colors.white),
                      Text(
                        label,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                if (cost != null)
                  Positioned(
                    top: 4,
                    right: 5,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(2, 2, 5, 2),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: .28),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CoinIcon(size: 13),
                          const SizedBox(width: 2),
                          Text(
                            '$cost',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CompleteBadge extends StatelessWidget {
  const _CompleteBadge();
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 900),
    curve: Curves.elasticOut,
    builder: (_, v, _) => Transform.scale(
      scale: v,
      child: Transform.rotate(
        angle: (1 - v) * -.8,
        child: Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFF7C259), Color(0xFFE08A2E)],
            ),
            border: Border.all(color: Colors.white, width: 4),
            boxShadow: [
              BoxShadow(
                color: gold.withValues(alpha: .6),
                blurRadius: 22,
                spreadRadius: 2,
              ),
            ],
          ),
          child: const Icon(Icons.star_rounded, color: Colors.white, size: 46),
        ),
      ),
    ),
  );
}

/// A burst of confetti fired when a delivery is finished.
class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t);
  final double t;
  static const _colors = [
    Color(0xFFE9AF55),
    Color(0xFFB95F3B),
    Color(0xFF6F8D73),
    Color(0xFFF7EBD5),
    Color(0xFFE2764A),
    Color(0xFFFFD27A),
  ];
  @override
  void paint(Canvas canvas, Size size) {
    final rnd = Random(11);
    final secs = t * 1.8;
    final origin = Offset(size.width / 2, size.height * .42);
    for (var i = 0; i < 70; i++) {
      final angle = -pi * (.08 + .84 * rnd.nextDouble());
      final speed = 260 + 520 * rnd.nextDouble();
      final spin = (rnd.nextDouble() - .5) * 18;
      final w = 6 + rnd.nextDouble() * 6;
      final color = _colors[i % _colors.length];
      final p =
          origin +
          Offset(
            cos(angle) * speed * secs,
            sin(angle) * speed * secs + 520 * secs * secs,
          );
      final fade = (1 - ((t - .6) / .4)).clamp(0.0, 1.0);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(spin * secs);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: w, height: w * .55),
          const Radius.circular(1.5),
        ),
        Paint()..color = color.withValues(alpha: fade),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) => old.t != t;
}

// TruckFrame, ParcelTile and ParcelPainter now live in realistic_visuals.dart.

class BoardPainter extends CustomPainter {
  BoardPainter(
    this.level,
    this.placements,
    this.selected,
    this.preview,
    this.previewValid,
    this.invalid,
    this.hint, {
    this.special,
    this.failure,
    this.unloadedIds = const {},
    this.slidingId,
    this.slideProgress = 0,
  });
  final Level level;
  final Map<String, Placement> placements;
  final String? selected;
  final Placement? preview;
  final bool previewValid;
  final bool invalid;
  final HintResult? hint;
  final SpecialLevel? special;
  final UnloadResult? failure;
  final Set<String> unloadedIds;
  final String? slidingId;
  final double slideProgress;
  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / level.width;
    paintCargoFloor(canvas, size, level.width, level.height);
    if (special != null) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, 6, size.height),
        Paint()..color = gold,
      );
      canvas.drawLine(
        Offset(6, 0),
        Offset(6, size.height),
        Paint()
          ..color = rust
          ..strokeWidth = 2,
      );
    }
    for (final b in level.blocked) {
      paintBlockedCell(
        canvas,
        Rect.fromLTWH(b.x * cell, b.y * cell, cell, cell),
      );
    }
    for (var i = 0; i < level.parcels.length; i++) {
      final parcel = level.parcels[i];
      final at = placements[parcel.id];
      if (at == null || unloadedIds.contains(parcel.id)) continue;
      canvas.save();
      if (slidingId == parcel.id) {
        final right = parcel.cellsAt(at.turns).map((c) => c.x).reduce(max);
        canvas.translate(-slideProgress * (at.x + right + 1) * cell, 0);
      }
      canvas.translate(at.x * cell, at.y * cell);
      ParcelPainter(
        parcel.cellsAt(at.turns),
        cell,
        i % 4,
        type: parcel.type,
      ).paint(canvas, size);
      if (special != null) {
        final labelCell = parcel
            .cellsAt(at.turns)
            .reduce((a, b) => a.y < b.y || (a.y == b.y && a.x < b.x) ? a : b);
        paintStopLabel(
          canvas,
          Rect.fromLTWH(labelCell.x * cell, labelCell.y * cell, cell, cell),
          special!.stopOf(parcel.id),
        );
      }
      canvas.restore();
    }
    if (failure != null) {
      for (final point in failure!.obstructionCells) {
        canvas.drawRect(
          Rect.fromLTWH(point.x * cell, point.y * cell, cell, cell),
          Paint()..color = rust.withValues(alpha: .55),
        );
      }
      final id = failure!.blockedParcelId;
      final parcel = level.parcels.where((p) => p.id == id).firstOrNull;
      final at = placements[id];
      if (parcel != null && at != null) {
        for (final c in parcel.cellsAt(at.turns)) {
          canvas.drawRect(
            Rect.fromLTWH(
              (at.x + c.x) * cell + 2,
              (at.y + c.y) * cell + 2,
              cell - 4,
              cell - 4,
            ),
            Paint()
              ..color = rust
              ..style = PaintingStyle.stroke
              ..strokeWidth = 4,
          );
        }
      }
    }
    if (hint?.parcelId != null) {
      final parcel = level.parcels
          .where((p) => p.id == hint!.parcelId)
          .firstOrNull;
      void drawCells(Placement at, Color color, {bool ghost = false}) {
        if (parcel == null) return;
        for (final c in parcel.cellsAt(at.turns)) {
          final x = at.x + c.x;
          final y = at.y + c.y;
          if (x < 0 || y < 0 || x >= level.width || y >= level.height) {
            continue;
          }
          final rect = Rect.fromLTWH(
            x * cell + 3,
            y * cell + 3,
            cell - 6,
            cell - 6,
          );
          final rounded = RRect.fromRectAndRadius(
            rect,
            const Radius.circular(4),
          );
          if (ghost) {
            canvas.drawRRect(
              rounded,
              Paint()..color = color.withValues(alpha: .36),
            );
          }
          canvas.drawRRect(
            rounded,
            Paint()
              ..color = color
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3,
          );
        }
      }

      if (hint!.kind == HintKind.removeParcel) {
        final source = placements[hint!.parcelId];
        if (source != null) drawCells(source, rust);
      }
      final destination = hint!.placement;
      if (destination != null) {
        drawCells(destination, gold, ghost: true);
      }
    }
    if (preview != null && selected != null) {
      final parcel = level.parcels.where((p) => p.id == selected).firstOrNull;
      if (parcel != null) {
        for (final c in parcel.cellsAt(preview!.turns)) {
          final x = preview!.x + c.x;
          final y = preview!.y + c.y;
          if (x < 0 || y < 0 || x >= level.width || y >= level.height) continue;
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(x * cell + 2, y * cell + 2, cell - 4, cell - 4),
              const Radius.circular(4),
            ),
            Paint()
              ..color = (previewValid ? sage : rust).withValues(alpha: .72),
          );
        }
      }
      final edges = safetyConflicts(level, {
        ...placements,
        selected!: preview!,
      });
      for (final edge in edges) {
        final horizontal = edge.heavy.y == edge.fragile.y;
        final a = horizontal
            ? Offset(
                max(edge.heavy.x, edge.fragile.x) * cell,
                edge.heavy.y * cell,
              )
            : Offset(
                edge.heavy.x * cell,
                max(edge.heavy.y, edge.fragile.y) * cell,
              );
        final b = horizontal ? a + Offset(0, cell) : a + Offset(cell, 0);
        canvas.drawLine(
          a,
          b,
          Paint()
            ..color = Colors.white
            ..strokeWidth = 8,
        );
        canvas.drawLine(
          a,
          b,
          Paint()
            ..color = const Color(0xFFB3261E)
            ..strokeWidth = 5,
        );
      }
    }
    if (invalid) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = rust.withValues(alpha: .13),
      );
    }
  }

  @override
  bool shouldRepaint(covariant BoardPainter old) => true;
}
