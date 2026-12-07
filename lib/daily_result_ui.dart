import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'daily_result.dart';
import 'game.dart';
import 'realistic_visuals.dart';

const _ink = Color(0xFF382E29);
const _rust = Color(0xFFB95F3B);

abstract class DailyShareService {
  Future<void> shareImage(Uint8List png, DailyResult result, Rect origin);
  Future<void> shareText(DailyResult result, Rect origin);
}

/// Keeps older exports out of cache while leaving a file in use by a share open.
class DailyExportCache {
  DailyExportCache(this.base, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final Directory base;
  final DateTime Function() _now;
  static final Set<String> activePaths = {};
  static int _sequence = 0;

  Future<File> write(Uint8List png, String dateKey) async {
    final folder = Directory(
      '${base.path}${Platform.pathSeparator}parcel_stack_shares',
    );
    await folder.create(recursive: true);
    await for (final entity in folder.list()) {
      if (entity is! File || activePaths.contains(entity.path)) continue;
      try {
        if (_now().difference(await entity.lastModified()) >
            const Duration(days: 2)) {
          await entity.delete();
        }
      } catch (_) {
        // Cache cleanup must never block a new share.
      }
    }
    final safeDate = dateKey.replaceAll(RegExp(r'[^0-9-]'), '_');
    final file = File(
      '${folder.path}${Platform.pathSeparator}daily-$safeDate-${_now().microsecondsSinceEpoch}-${_sequence++}.png',
    );
    await file.writeAsBytes(png, flush: true);
    return file;
  }
}

class PlatformDailyShareService implements DailyShareService {
  @override
  Future<void> shareImage(
    Uint8List png,
    DailyResult result,
    Rect origin,
  ) async {
    final cache = DailyExportCache(await getTemporaryDirectory());
    final file = await cache.write(png, result.dateKey);
    DailyExportCache.activePaths.add(file.path);
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text: result.challenge,
          sharePositionOrigin: origin,
        ),
      );
    } finally {
      DailyExportCache.activePaths.remove(file.path);
    }
  }

  @override
  Future<void> shareText(DailyResult result, Rect origin) async {
    await SharePlus.instance.share(
      ShareParams(text: result.challenge, sharePositionOrigin: origin),
    );
  }
}

class DailyResultScreen extends StatefulWidget {
  const DailyResultScreen({super.key, required this.result, this.shareService});
  final DailyResult result;
  final DailyShareService? shareService;

  @override
  State<DailyResultScreen> createState() => _DailyResultScreenState();
}

class _DailyResultScreenState extends State<DailyResultScreen> {
  final cardKey = GlobalKey();
  bool sharing = false;

  Future<void> _share() async {
    if (sharing) return;
    setState(() => sharing = true);
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null
        ? const Rect.fromLTWH(0, 0, 1, 1)
        : box.localToGlobal(Offset.zero) & box.size;
    final service = widget.shareService ?? PlatformDailyShareService();
    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary =
          cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) throw StateError('Result card is not ready');
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) throw StateError('Could not render result card');
      await service.shareImage(
        data.buffer.asUint8List(),
        widget.result,
        origin,
      );
    } catch (_) {
      try {
        await service.shareText(widget.result, origin);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Sharing is unavailable. Please try again.'),
            ),
          );
        }
      }
    } finally {
      if (mounted) setState(() => sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cardWidth = min(MediaQuery.sizeOf(context).width - 32, 360.0);
    return Scaffold(
      appBar: AppBar(title: const Text('Daily result')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Center(
                child: SizedBox(
                  width: cardWidth,
                  height: cardWidth * 640 / 360,
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: RepaintBoundary(
                      key: cardKey,
                      child: SizedBox(
                        width: 360,
                        height: 640,
                        child: DailyResultCard(result: widget.result),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: cardWidth,
                child: FilledButton.icon(
                  onPressed: sharing ? null : _share,
                  icon: const Icon(Icons.share_rounded),
                  label: Text(sharing ? 'Preparing result…' : 'Share Result'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DailyResultCard extends StatelessWidget {
  const DailyResultCard({super.key, required this.result});
  final DailyResult result;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: Stack(
      children: [
        const Positioned.fill(child: CustomPaint(painter: _WarehousePainter())),
        Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'DAILY DELIVERY  /  PARCEL STACK',
                style: TextStyle(
                  color: _rust,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.3,
                ),
              ),
              const SizedBox(height: 12),
              const Row(
                children: [
                  Icon(Icons.local_shipping_rounded, size: 34, color: _rust),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'PARCEL STACK',
                      style: TextStyle(
                        color: _ink,
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1.2,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'TODAY’S DELIVERY',
                style: TextStyle(
                  color: _rust,
                  fontWeight: FontWeight.w900,
                  fontSize: 11,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                result.dateKey,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 23,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 150,
                child: Stack(
                  children: [
                    Positioned(
                      left: 4,
                      bottom: 0,
                      child: SizedBox(
                        width: 72,
                        height: 48,
                        child: CustomPaint(
                          painter: ParcelPainter(
                            const [Cell(0, 0), Cell(1, 0)],
                            24,
                            1,
                          ),
                        ),
                      ),
                    ),
                    Center(
                      child: TruckFrame(
                        width: 205,
                        height: 90,
                        child: const CustomPaint(
                          painter: _ClosedCargoPainter(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: _Metric('TIME', result.formattedTime)),
                  const SizedBox(width: 8),
                  Expanded(child: _Metric('MOVES', '${result.moves}')),
                  const SizedBox(width: 8),
                  Expanded(child: _Metric('HINTS', '${result.hints}')),
                ],
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _ink,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  result.challenge,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 13),
              const Text(
                'PACKED & DELIVERED  •  PLAY OFFLINE',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _rust,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
    height: 72,
    padding: const EdgeInsets.all(8),
    decoration: BoxDecoration(
      color: const Color(0xFFF8EDD9),
      border: Border.all(color: const Color(0xFFC7A77E)),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: _rust,
            fontSize: 10,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _WarehousePainter extends CustomPainter {
  const _WarehousePainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF8EDD9), Color(0xFFE8CC9F)],
        ).createShader(Offset.zero & size),
    );
    final rack = Paint()
      ..color = const Color(0x33795135)
      ..strokeWidth = 3;
    for (final x in [18.0, size.width - 18]) {
      canvas.drawLine(Offset(x, 150), Offset(x, 470), rack);
    }
    for (var y = 170.0; y < 480; y += 78) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), rack);
    }
    final stripe = Paint()..color = const Color(0x16B95F3B);
    for (var x = -size.height; x < size.width + size.height; x += 44) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        stripe..strokeWidth = 14,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ClosedCargoPainter extends CustomPainter {
  const _ClosedCargoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFC9D1D0), Color(0xFF7C898B)],
        ).createShader(rect),
    );
    final groove = Paint()
      ..color = const Color(0x66727D80)
      ..strokeWidth = 2;
    for (var y = 10.0; y < size.height; y += 13) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), groove);
    }
    final rod = Paint()
      ..color = const Color(0xFF424D50)
      ..strokeWidth = 5;
    for (final x in [size.width * .3, size.width * .7]) {
      canvas.drawLine(Offset(x, 5), Offset(x, size.height - 5), rod);
    }
    final seal = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height / 2),
        width: 100,
        height: 36,
      ),
      const Radius.circular(5),
    );
    canvas.drawRRect(seal, Paint()..color = const Color(0xFFF8EDD9));
    final label = TextPainter(
      text: const TextSpan(
        text: 'SEALED',
        style: TextStyle(
          fontFamily: 'Roboto',
          color: _rust,
          fontSize: 18,
          fontWeight: FontWeight.w900,
          letterSpacing: 2,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    label.paint(
      canvas,
      Offset(
        seal.outerRect.center.dx - label.width / 2,
        seal.outerRect.center.dy - label.height / 2,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
