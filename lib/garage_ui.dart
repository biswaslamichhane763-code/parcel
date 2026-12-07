import 'dart:math';

import 'package:flutter/material.dart';

import 'garage.dart';
import 'home_fx.dart';
import 'main.dart' show gold, ink, rust, sage;
import 'realistic_visuals.dart';

class GarageScreen extends StatefulWidget {
  const GarageScreen({super.key, required this.store});
  final GarageStore store;

  @override
  State<GarageScreen> createState() => _GarageScreenState();
}

class _GarageScreenState extends State<GarageScreen>
    with TickerProviderStateMixin {
  bool busy = false;
  int tab = 0;
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  )..repeatIfEnabled();
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..playIntro();

  @override
  void dispose() {
    _loop.dispose();
    _intro.dispose();
    super.dispose();
  }

  Future<void> _choose(GarageItem item, {required bool paint}) async {
    if (busy) return;
    final store = widget.store;
    if (store.owns(item, paint: paint)) {
      setState(() => busy = true);
      try {
        await store.equip(item, paint: paint);
      } finally {
        if (mounted) setState(() => busy = false);
      }
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Buy ${item.name}?'),
        content: Text('Spend ${item.price} Delivery Tokens?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Buy and Equip'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || busy) return;
    setState(() => busy = true);
    try {
      final result = await store.buy(item, paint: paint);
      if (result == GaragePurchaseResult.insufficientFunds && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Need ${item.price - store.state.balance} more tokens.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _preview(GarageItem item, {required bool paint}) {
    final state = widget.store.state;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: TruckFrame(
        width: 132,
        height: 76,
        paintId: paint ? item.id : state.equippedPaint,
        warehouseId: paint ? state.equippedWarehouse : item.id,
        child: const SizedBox.expand(),
      ),
    );
  }

  Widget _card(GarageItem item, int index, {required bool paint}) {
    final state = widget.store.state;
    final owned = widget.store.owns(item, paint: paint);
    final equipped =
        (paint ? state.equippedPaint : state.equippedWarehouse) == item.id;
    final shortfall = item.price - state.balance;
    return Reveal(
      controller: _intro,
      start: (0.1 * index).clamp(0.0, 0.5),
      child: AnimatedBuilder(
        animation: _loop,
        builder: (_, child) {
          final glow = equipped ? (sin(_loop.value * 2 * pi * 8) + 1) / 2 : 0.0;
          return DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: (equipped ? gold : rust).withValues(
                    alpha: equipped ? .35 + .4 * glow : .15,
                  ),
                  blurRadius: equipped ? 10 + 10 * glow : 10,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: child,
          );
        },
        child: Card(
          margin: EdgeInsets.zero,
          color: Colors.white.withValues(alpha: .92),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(
              color: equipped ? gold : const Color(0xFFC4A77C),
              width: equipped ? 3 : 1.2,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: ink,
                          fontSize: 13,
                          height: 1.1,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    if (equipped)
                      const Icon(
                        Icons.check_circle_rounded,
                        color: sage,
                        size: 20,
                      )
                    else if (!owned)
                      const Icon(
                        Icons.lock_rounded,
                        color: Color(0xFF9A8B7B),
                        size: 18,
                      ),
                  ],
                ),
                Expanded(
                  child: Center(child: _preview(item, paint: paint)),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.toll_rounded, size: 14, color: rust),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        item.price == 0
                            ? 'Included'
                            : owned
                            ? 'Owned'
                            : shortfall > 0
                            ? '${item.price} · need $shortfall'
                            : '${item.price} tokens',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: ink,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 38,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: rust,
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: busy || equipped || (!owned && shortfall > 0)
                        ? null
                        : () => _choose(item, paint: paint),
                    child: Text(
                      equipped
                          ? 'Equipped'
                          : owned
                          ? 'Equip'
                          : 'Buy',
                      style: const TextStyle(fontWeight: FontWeight.w900),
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

  Widget _items(List<GarageItem> items, {required bool paint}) =>
      GridView.builder(
        key: PageStorageKey(paint ? 'paints' : 'warehouses'),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          mainAxisExtent: 200,
        ),
        itemCount: items.length,
        itemBuilder: (_, i) => _card(items[i], i, paint: paint),
      );

  Widget _tab(int i, String label, IconData icon) {
    final on = tab == i;
    return Expanded(
      child: Pressable(
        onTap: () {
          if (tab != i) {
            setState(() => tab = i);
            _intro.forward(from: 0);
          }
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: on ? rust : Colors.white.withValues(alpha: .7),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: on ? Colors.white : const Color(0xFFC4A77C),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: on ? Colors.white : rust),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: on ? Colors.white : ink,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBodyBehindAppBar: true,
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      title: const Text(
        'Garage',
        style: TextStyle(fontWeight: FontWeight.w900, color: ink),
      ),
    ),
    body: Stack(
      children: [
        Positioned.fill(child: HomeBackdrop(loop: _loop)),
        SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    gradient: const LinearGradient(
                      colors: [Color(0xFF4A3B33), Color(0xFF2B211C)],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: .25),
                        blurRadius: 12,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedBuilder(
                        animation: _loop,
                        builder: (_, child) => Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.diagonal3Values(
                            cos(_loop.value * 2 * pi * 6),
                            1,
                            1,
                          ),
                          child: child,
                        ),
                        child: const Icon(
                          Icons.toll_rounded,
                          color: gold,
                          size: 30,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '${widget.store.state.balance} Delivery Tokens',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    _tab(0, 'Truck Paint', Icons.format_paint_rounded),
                    _tab(1, 'Warehouse', Icons.warehouse_rounded),
                  ],
                ),
              ),
              Expanded(
                child: tab == 0
                    ? _items(truckPaints, paint: true)
                    : _items(warehouses, paint: false),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
