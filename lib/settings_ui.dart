import 'dart:math';

import 'package:flutter/material.dart';

import 'ads.dart';
import 'endless.dart';
import 'game.dart';
import 'home_fx.dart';
import 'main.dart' show gold, ink, rust, sage;

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.store});
  final ProgressStore store;
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  )..repeatIfEnabled();
  final Future<bool> _privacyRequired = Ads.privacyOptionsRequired();

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final prefs = store.preferences;
    final stats = <(IconData, String, String, Color)>[
      (
        Icons.flag_rounded,
        '${store.completed.length}/$totalLevels',
        'Levels delivered',
        sage,
      ),
      (
        Icons.toll_rounded,
        '${store.garage.state.balance}',
        'Delivery tokens',
        const Color(0xFFC98A1E),
      ),
      (
        Icons.all_inclusive_rounded,
        '${EndlessStore(prefs).best}',
        'Endless best',
        rust,
      ),
      (
        Icons.local_fire_department_rounded,
        '${(prefs.getStringList('daily_completed') ?? []).length}',
        'Daily deliveries',
        const Color(0xFFE2603A),
      ),
    ];
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: const Text(
          'Settings',
          style: TextStyle(fontWeight: FontWeight.w900, color: ink),
        ),
      ),
      body: Stack(
        children: [
          Positioned.fill(child: HomeBackdrop(loop: _loop)),
          SafeArea(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  width: MediaQuery.sizeOf(context).width,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: AnimatedBuilder(
                            animation: _loop,
                            builder: (_, child) => Transform.rotate(
                              angle: _loop.value * 2 * pi * 2,
                              child: child,
                            ),
                            child: Container(
                              width: 92,
                              height: 92,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color(0xFFE2764A),
                                    Color(0xFFA9482A),
                                  ],
                                ),
                                border: Border.all(
                                  color: Colors.white,
                                  width: 4,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: rust.withValues(alpha: .45),
                                    blurRadius: 20,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.settings_rounded,
                                size: 52,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .85),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: const Color(0xFFC4A77C)),
                            boxShadow: [
                              BoxShadow(
                                color: rust.withValues(alpha: .15),
                                blurRadius: 14,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: SwitchListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 4,
                            ),
                            secondary: Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: gold.withValues(alpha: .35),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.vibration_rounded,
                                color: ink,
                              ),
                            ),
                            title: const Text(
                              'Haptics',
                              style: TextStyle(fontWeight: FontWeight.w900),
                            ),
                            subtitle: const Text(
                              'Gentle vibration when a parcel lands',
                            ),
                            value: store.haptics,
                            activeThumbColor: rust,
                            onChanged: (value) async {
                              await store.setHaptics(value);
                              setState(() {});
                            },
                          ),
                        ),
                        // Required by Google once a player has seen the
                        // consent form: a way to change their ad choice.
                        FutureBuilder<bool>(
                          future: _privacyRequired,
                          builder: (context, snap) => snap.data != true
                              ? const SizedBox.shrink()
                              : Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: Material(
                                    color: Colors.white.withValues(alpha: .85),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(22),
                                      side: const BorderSide(
                                        color: Color(0xFFC4A77C),
                                      ),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: ListTile(
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 4,
                                          ),
                                      leading: Container(
                                        width: 46,
                                        height: 46,
                                        decoration: BoxDecoration(
                                          color: sage.withValues(alpha: .3),
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.privacy_tip_rounded,
                                          color: ink,
                                        ),
                                      ),
                                      title: const Text(
                                        'Privacy & ad choices',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      subtitle: const Text(
                                        'Change how ads use your data',
                                      ),
                                      trailing: const Icon(
                                        Icons.chevron_right_rounded,
                                      ),
                                      onTap: Ads.showPrivacyOptions,
                                    ),
                                  ),
                                ),
                        ),
                        const SizedBox(height: 22),
                        const Text(
                          'YOUR DELIVERY STATS',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: rust,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 10),
                        for (var r = 0; r < 2; r++) ...[
                          if (r > 0) const SizedBox(height: 10),
                          Row(
                            children: [
                              for (var c = 0; c < 2; c++) ...[
                                if (c > 0) const SizedBox(width: 10),
                                Expanded(
                                  child: _StatCard(
                                    loop: _loop,
                                    icon: stats[r * 2 + c].$1,
                                    value: stats[r * 2 + c].$2,
                                    label: stats[r * 2 + c].$3,
                                    color: stats[r * 2 + c].$4,
                                    phase: (r * 2 + c).toDouble(),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                        const SizedBox(height: 22),
                        const Text(
                          'Parcel Stack  •  A little room for every delivery.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFF79685B),
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.loop,
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
    required this.phase,
  });
  final Animation<double> loop;
  final IconData icon;
  final String value, label;
  final Color color;
  final double phase;
  @override
  Widget build(BuildContext context) {
    final hsl = HSLColor.fromColor(color);
    final dark = hsl
        .withLightness((hsl.lightness - .15).clamp(0.0, 1.0))
        .toColor();
    return AnimatedBuilder(
      animation: loop,
      builder: (_, child) => Transform.translate(
        offset: Offset(0, 2 * sin(loop.value * 2 * pi * 4 + phase)),
        child: child,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [color, dark],
          ),
          border: Border.all(
            color: Colors.white.withValues(alpha: .6),
            width: 1.5,
          ),
          boxShadow: [BoxShadow(color: dark, offset: const Offset(0, 4))],
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: dark, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      value,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: .85),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
