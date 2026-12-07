import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'garage.dart';

const _ink = Color(0xFF382E29);
const _gold = Color(0xFFE9AF55);
const _rust = Color(0xFFB95F3B);

/// Shows a rewarded ad and reports whether the viewer earned the reward.
///
/// Swap [RewardedAds.service] for a real ad network implementation
/// (e.g. google_mobile_ads `RewardedAd`) when ad unit ids are ready.
abstract class RewardedAdService {
  Future<bool> show(BuildContext context);
}

class RewardedAds {
  static RewardedAdService service = DemoRewardedAdService();
}

/// Stand-in ad: a short countdown the player can't skip early.
class DemoRewardedAdService implements RewardedAdService {
  DemoRewardedAdService({this.seconds = 5});
  final int seconds;

  @override
  Future<bool> show(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DemoAdDialog(seconds: seconds),
    );
    return ok ?? false;
  }
}

class _DemoAdDialog extends StatefulWidget {
  const _DemoAdDialog({required this.seconds});
  final int seconds;
  @override
  State<_DemoAdDialog> createState() => _DemoAdDialogState();
}

class _DemoAdDialogState extends State<_DemoAdDialog> {
  late int _left = widget.seconds;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _left--);
      if (_left <= 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: const Color(0xFFFBF0DC),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    title: const Text(
      'Sponsored delivery',
      style: TextStyle(fontWeight: FontWeight.w900, color: _ink),
    ),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.ondemand_video_rounded, size: 56, color: _rust),
        const SizedBox(height: 12),
        Text(
          _left > 0 ? 'Reward in $_left s…' : 'Thanks for watching!',
          style: const TextStyle(fontWeight: FontWeight.w700, color: _ink),
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: 1 - _left / widget.seconds,
            minHeight: 8,
            color: _gold,
            backgroundColor: _ink.withValues(alpha: .1),
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Close'),
      ),
      FilledButton(
        onPressed: _left > 0 ? null : () => Navigator.pop(context, true),
        child: Text('Claim +${GarageStore.adReward}'),
      ),
    ],
  );
}

/// Runs the whole "watch an ad, get tokens" flow. Returns tokens earned.
Future<int> watchAdForTokens(BuildContext context, GarageStore garage) async {
  final messenger = ScaffoldMessenger.of(context);
  if (garage.adsLeftToday() == 0) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('No more rewarded ads today. Come back tomorrow!'),
      ),
    );
    return 0;
  }
  final watched = await RewardedAds.service.show(context);
  if (!watched) return 0;
  final earned = await garage.awardRewardedAd();
  HapticFeedback.mediumImpact();
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        earned > 0 ? '+$earned Delivery Tokens!' : 'Daily ad limit reached.',
      ),
    ),
  );
  return earned;
}

/// Round glass icon button used in the home screen's top-right corner.
class CornerButton extends StatelessWidget {
  const CornerButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.color = _ink,
    this.background,
    this.badge,
    this.spin,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color color;
  final Gradient? background;
  final String? badge;

  /// Optional looping animation that slowly turns the icon.
  final Animation<double>? spin;

  @override
  Widget build(BuildContext context) {
    Widget glyph = Icon(icon, size: 22, color: color);
    if (spin != null) {
      glyph = AnimatedBuilder(
        animation: spin!,
        builder: (_, child) =>
            Transform.rotate(angle: spin!.value * 2 * pi, child: child),
        child: glyph,
      );
    }
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: SizedBox(
          width: 46,
          height: 46,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: background == null
                        ? Colors.white.withValues(alpha: .85)
                        : null,
                    gradient: background,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: .9),
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: _ink.withValues(alpha: .22),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Center(child: glyph),
                ),
              ),
              if (badge != null)
                Positioned(
                  right: -4,
                  bottom: -4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: _ink,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: Text(
                      badge!,
                      style: const TextStyle(
                        color: _gold,
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Token balance pill.
class TokenPill extends StatelessWidget {
  const TokenPill({super.key, required this.balance, required this.onTap});
  final int balance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
      decoration: BoxDecoration(
        color: _ink.withValues(alpha: .78),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: .5),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: _ink.withValues(alpha: .25),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CoinIcon(size: 26),
          const SizedBox(width: 7),
          TweenAnimationBuilder<double>(
            tween: Tween(end: balance.toDouble()),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (_, v, _) => Text(
              '${v.round()}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class CoinIcon extends StatelessWidget {
  const CoinIcon({super.key, this.size = 24});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFFE08A), Color(0xFFE29A2B)],
      ),
      border: Border.all(color: const Color(0xFFB8741A), width: 1.5),
    ),
    child: Icon(
      Icons.local_shipping_rounded,
      size: size * .56,
      color: const Color(0xFF8A4F12),
    ),
  );
}
