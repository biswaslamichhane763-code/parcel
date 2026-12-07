import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'endless.dart';
import 'game.dart';
import 'garage.dart';
import 'main.dart' show ActionButton, gold, ink, rust, sage;
import 'realistic_visuals.dart';

class EndlessGameScreen extends StatefulWidget {
  const EndlessGameScreen({super.key, required this.store, required this.game});
  final EndlessStore store;
  final EndlessGame game;

  @override
  State<EndlessGameScreen> createState() => _EndlessGameScreenState();
}

class _EndlessGameScreenState extends State<EndlessGameScreen> {
  late EndlessGame game = widget.game;
  Future<void> pendingSave = Future.value();
  int? selectedId;
  Placement? preview;
  EndlessMove? hint;
  bool invalid = false;
  bool snapping = false;
  bool leaving = false;
  bool allowPop = false;
  int earnedThisRun = 0;
  int lastEarned = 0;
  final boardKey = GlobalKey();
  final ScrollController trayController = ScrollController();

  @override
  void dispose() {
    trayController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (game.gameOver) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showGameOver();
      });
    }
  }

  Future<void> _save() {
    final snapshot = jsonEncode(game.toJson());
    final score = game.score;
    pendingSave = pendingSave.then((_) async {
      lastEarned = await widget.store.saveEncoded(snapshot, score);
      earnedThisRun += lastEarned;
    });
    return pendingSave;
  }

  Future<void> _home() async {
    if (leaving) return;
    setState(() => leaving = true);
    await _save();
    if (!mounted) return;
    setState(() => allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context);
    });
  }

  Cell? _cellAt(Offset global, double cellSize) {
    final box = boardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return null;
    final local = box.globalToLocal(global);
    return Cell((local.dx / cellSize).floor(), (local.dy / cellSize).floor());
  }

  /// Cell for a piece dragged from the tray. [tileTopLeft] is the drag
  /// feedback's top-left; the parcel is drawn centred inside that tile, so
  /// use the parcel's visual centre and snap to the nearest in-bounds cell.
  Cell? _dropCell(int id, Offset tileTopLeft, double cellSize) {
    final box = boardKey.currentContext?.findRenderObject() as RenderBox?;
    final piece = game.piece(id);
    if (box == null || piece == null) return null;
    final cells = piece.parcel.cellsAt(piece.turns);
    final w = cells.map((c) => c.x).reduce(max) + 1;
    final h = cells.map((c) => c.y).reduce(max) + 1;
    final tileWidth = max(82.0, w * 24.0 + 22);
    const tileHeight = 96.0;
    final centre = box.globalToLocal(
      tileTopLeft + Offset(tileWidth / 2, tileHeight / 2),
    );
    final x = (centre.dx / cellSize - w / 2).round();
    final y = (centre.dy / cellSize - h / 2).round();
    if (x < -w || y < -h || x > game.width || y > game.height) return null;
    return Cell(
      x.clamp(0, max(0, game.width - w)),
      y.clamp(0, max(0, game.height - h)),
    );
  }

  void _select(int id) {
    setState(() {
      selectedId = id;
      preview = null;
      hint = null;
      invalid = false;
    });
  }

  Future<void> _place(Placement at) async {
    final id = selectedId;
    if (leaving || id == null) return;
    if (!game.place(id, at)) {
      if (widget.store.preferences.getBool('haptics') ?? true) {
        HapticFeedback.lightImpact();
      }
      setState(() {
        invalid = true;
        preview = null;
      });
      Future.delayed(const Duration(milliseconds: 350), () {
        if (mounted) setState(() => invalid = false);
      });
      return;
    }
    if (widget.store.preferences.getBool('haptics') ?? true) {
      HapticFeedback.selectionClick();
    }
    setState(() {
      selectedId = null;
      preview = null;
      hint = null;
      snapping = true;
    });
    Future.delayed(const Duration(milliseconds: 130), () {
      if (mounted) setState(() => snapping = false);
    });
    await _save();
    if (mounted && lastEarned > 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('+$lastEarned Delivery Tokens!')));
    }
    if (mounted && game.gameOver) _showGameOver();
  }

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
    return ok;
  }

  Future<void> _undo() async {
    if (leaving || !game.canUndo) return;
    if (!await _pay(GarageStore.undoCost)) return;
    if (!game.undo()) return;
    setState(() {
      selectedId = null;
      preview = null;
      hint = null;
    });
    await _save();
  }

  Future<void> _rotate() async {
    final id = selectedId;
    if (leaving || id == null) return;
    if (!await _pay(GarageStore.rotateCost)) return;
    if (game.piece(id) == null) return;
    game.rotate(id);
    setState(() {
      hint = null;
      if (preview != null) {
        preview = Placement(preview!.x, preview!.y, game.piece(id)!.turns);
      }
    });
    await _save();
  }

  Future<void> _showHint() async {
    if (leaving) return;
    final move = game.firstMove();
    if (move == null) return; // Nothing to suggest: free.
    if (!await _pay(GarageStore.hintCost)) return;
    if (!mounted) return;
    while (game.piece(move.pieceId)!.turns != move.placement.turns) {
      game.rotate(move.pieceId);
    }
    setState(() {
      hint = move;
      selectedId = move.pieceId;
      preview = null;
    });
    _save();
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

  void _showGameOver() {
    if (!mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cargo bay full!'),
        content: Text(
          'Final score: ${game.score}\nPersonal best: ${widget.store.best}\nDelivery Tokens earned: $earnedThisRun',
        ),
        actions: [
          if (game.canUndo)
            TextButton(
              onPressed: () async {
                Navigator.pop(dialogContext);
                await _undo();
              },
              child: const Text('Undo'),
            ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _home();
            },
            child: const Text('Home'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              setState(() {
                game = EndlessGame(seed: DateTime.now().microsecondsSinceEpoch);
                earnedThisRun = 0;
                selectedId = null;
                preview = null;
                hint = null;
              });
              await _save();
            },
            child: const Text('Play Again'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _home();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Endless Cargo'),
          leading: IconButton(
            tooltip: 'Home',
            icon: const Icon(Icons.arrow_back),
            onPressed: _home,
          ),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Text(
                      'SCORE  ${game.score}',
                      style: const TextStyle(
                        color: rust,
                        fontWeight: FontWeight.w900,
                        fontSize: 19,
                      ),
                    ),
                    Text(
                      'BEST  ${max(game.score, widget.store.best)}',
                      style: const TextStyle(
                        color: ink,
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, area) {
                      // The realistic truck adds 40px width and 84px height around the board.
                      final unit = min(
                        (area.maxWidth - TruckFrame.extraWidth) / game.width,
                        (area.maxHeight - TruckFrame.extraHeight) / game.height,
                      ).clamp(14.0, 64.0);
                      final boardWidth = game.width * unit;
                      final boardHeight = game.height * unit;
                      return Center(
                        child: TruckFrame(
                          width: boardWidth,
                          height: boardHeight,
                          paintId: widget.store.garage.state.equippedPaint,
                          warehouseId:
                              widget.store.garage.state.equippedWarehouse,
                          child: DragTarget<int>(
                            onMove: (details) {
                              final cell = _dropCell(
                                details.data,
                                details.offset,
                                unit,
                              );
                              if (cell != null) {
                                setState(() {
                                  selectedId = details.data;
                                  preview = Placement(
                                    cell.x,
                                    cell.y,
                                    game.piece(details.data)?.turns ?? 0,
                                  );
                                });
                              }
                            },
                            onLeave: (_) => setState(() => preview = null),
                            onAcceptWithDetails: (details) {
                              final cell = _dropCell(
                                details.data,
                                details.offset,
                                unit,
                              );
                              if (cell != null) {
                                _place(
                                  Placement(
                                    cell.x,
                                    cell.y,
                                    game.piece(details.data)?.turns ?? 0,
                                  ),
                                );
                              }
                            },
                            builder: (context, candidates, rejects) =>
                                GestureDetector(
                                  onTapUp: (details) {
                                    final cell = _cellAt(
                                      details.globalPosition,
                                      unit,
                                    );
                                    if (cell != null && selectedId != null) {
                                      _place(
                                        Placement(
                                          cell.x,
                                          cell.y,
                                          game.piece(selectedId!)!.turns,
                                        ),
                                      );
                                    }
                                  },
                                  child: AnimatedScale(
                                    scale: snapping ? 1.025 : 1,
                                    duration: const Duration(milliseconds: 130),
                                    child: CustomPaint(
                                      key: boardKey,
                                      size: Size(boardWidth, boardHeight),
                                      painter: EndlessBoardPainter(
                                        game,
                                        selectedId,
                                        preview,
                                        hint,
                                        invalid,
                                      ),
                                    ),
                                  ),
                                ),
                          ),
                        ),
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
                        color: rust,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.4,
                      ),
                    ),
                    const Spacer(),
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
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE3CCAA),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Scrollbar(
                    controller: trayController,
                    thumbVisibility: true,
                    child: ListView(
                      controller: trayController,
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final item in game.tray)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: Draggable<int>(
                              affinity: Axis.vertical,
                              data: item.id,
                              onDragStarted: () => _select(item.id),
                              onDragEnd: (_) => setState(() => preview = null),
                              feedback: Material(
                                color: Colors.transparent,
                                child: ParcelTile(
                                  parcel: item.parcel,
                                  turns: item.turns,
                                  selected: true,
                                ),
                              ),
                              childWhenDragging: Opacity(
                                opacity: .3,
                                child: ParcelTile(
                                  parcel: item.parcel,
                                  turns: item.turns,
                                ),
                              ),
                              child: GestureDetector(
                                onTap: () => _select(item.id),
                                child: ParcelTile(
                                  parcel: item.parcel,
                                  turns: item.turns,
                                  selected: selectedId == item.id,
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
                Row(
                  children: [
                    Expanded(
                      child: ActionButton(
                        'Hint',
                        Icons.lightbulb_outline_rounded,
                        game.gameOver ? null : _showHint,
                        cost: GarageStore.hintCost,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ActionButton(
                        'Rotate',
                        Icons.rotate_right_rounded,
                        selectedId == null || game.gameOver ? null : _rotate,
                        cost: GarageStore.rotateCost,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ActionButton(
                        'Undo',
                        Icons.undo_rounded,
                        game.canUndo ? _undo : null,
                        cost: GarageStore.undoCost,
                      ),
                    ),
                  ],
                ),
                SizedBox(
                  height: 34,
                  child: hint == null
                      ? null
                      : const Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'Place the highlighted parcel in the gold outline.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: rust,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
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

class EndlessBoardPainter extends CustomPainter {
  EndlessBoardPainter(
    this.game,
    this.selectedId,
    this.preview,
    this.hint,
    this.invalid,
  );
  final EndlessGame game;
  final int? selectedId;
  final Placement? preview;
  final EndlessMove? hint;
  final bool invalid;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / game.width;
    paintCargoFloor(canvas, size, game.width, game.height);
    for (final entry in game.board.entries) {
      canvas.save();
      canvas.translate(entry.key.x * cell, entry.key.y * cell);
      ParcelPainter(
        const [Cell(0, 0)],
        cell,
        entry.value % 4,
      ).paint(canvas, size);
      canvas.restore();
    }

    void drawGhost(
      int id,
      Placement at,
      Color color,
      double opacity, {
      bool outline = false,
    }) {
      final piece = game.piece(id);
      if (piece == null) return;
      for (final c in piece.parcel.cellsAt(at.turns)) {
        final x = at.x + c.x;
        final y = at.y + c.y;
        if (x < 0 || y < 0 || x >= game.width || y >= game.height) continue;
        final rect = Rect.fromLTWH(
          x * cell + 3,
          y * cell + 3,
          cell - 6,
          cell - 6,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(4)),
          Paint()
            ..color = color.withValues(alpha: opacity)
            ..style = outline ? PaintingStyle.stroke : PaintingStyle.fill
            ..strokeWidth = 3,
        );
      }
    }

    if (hint != null) {
      drawGhost(hint!.pieceId, hint!.placement, gold, 1, outline: true);
    }
    if (preview != null && selectedId != null) {
      drawGhost(
        selectedId!,
        preview!,
        game.canPlace(selectedId!, preview!) ? sage : rust,
        .72,
      );
    }
    if (invalid) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = rust.withValues(alpha: .13),
      );
    }
  }

  @override
  bool shouldRepaint(covariant EndlessBoardPainter old) => true;
}
