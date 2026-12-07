import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parcel/endless.dart';
import 'package:parcel/endless_ui.dart';
import 'package:parcel/game.dart';
import 'package:parcel/garage.dart';
import 'package:parcel/garage_ui.dart';
import 'package:parcel/main.dart';
import 'package:parcel/special.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Garage confirms a purchase and equips it', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final garage = GarageStore.forPreferences(prefs);
    await garage.awardEndless(5000);
    await tester.pumpWidget(MaterialApp(home: GarageScreen(store: garage)));
    await tester.tap(find.text('Warehouse'));
    await tester.pumpAndSettle();
    expect(find.text('Night Shift'), findsOneWidget);
    final nightCard = find.ancestor(
      of: find.text('Night Shift'),
      matching: find.byType(Card),
    );
    final buy = find.descendant(
      of: nightCard,
      matching: find.widgetWithText(FilledButton, 'Buy'),
    );
    await tester.ensureVisible(buy);
    await tester.pumpAndSettle();
    await tester.tap(buy);
    await tester.pumpAndSettle();
    expect(find.text('Buy Night Shift?'), findsOneWidget);
    await tester.tap(find.text('Buy and Equip'));
    await tester.pumpAndSettle();
    expect(garage.state.equippedWarehouse, 'night');
    expect(garage.state.balance, 60); // 160 earned - 100 for Night Shift
    expect(find.text('Equipped'), findsOneWidget);
  });

  testWidgets('Night Shift renders all four modes and both preview states', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'haptics': false, 'unlocked': 11});
    final prefs = await SharedPreferences.getInstance();
    final garage = GarageStore.forPreferences(prefs);
    await garage.awardEndless(5000);
    expect(
      await garage.buy(warehouses[1], paint: false),
      GaragePurchaseResult.bought,
    );
    final store = ProgressStore(prefs);
    final daily = dailyDeliveryFor(DateTime(2026, 12, 5));
    final screens = <Widget>[
      GameScreen(store: store, number: 1),
      GameScreen(store: store, number: daily.level.number, daily: daily),
      GameScreen(store: store, number: 1, special: specialLevels.first),
      EndlessGameScreen(store: EndlessStore(prefs), game: EndlessGame(seed: 1)),
    ];
    for (final screen in screens) {
      await tester.pumpWidget(MaterialApp(home: screen));
      await tester.pump();
      expect(
        tester.widget<TruckFrame>(find.byType(TruckFrame)).warehouseId,
        'night',
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
    for (final level in [
      levels.first,
      daily.level,
      specialLevels.first.level,
    ]) {
      final id = level.parcels.first.id;
      for (final valid in [true, false]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: TruckFrame(
                  width: 180,
                  height: 180,
                  warehouseId: 'night',
                  child: CustomPaint(
                    size: const Size(180, 180),
                    painter: BoardPainter(
                      level,
                      const {},
                      id,
                      const Placement(0, 0, 0),
                      valid,
                      !valid,
                      null,
                      special: level == specialLevels.first.level
                          ? specialLevels.first
                          : null,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
      }
    }
    final endless = EndlessGame(seed: 2);
    final id = endless.tray.first.id;
    for (final invalid in [false, true]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: TruckFrame(
                width: 180,
                height: 180,
                warehouseId: 'night',
                child: CustomPaint(
                  size: const Size(180, 180),
                  painter: EndlessBoardPainter(
                    endless,
                    id,
                    const Placement(0, 0, 0),
                    null,
                    invalid,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    }
  });
}
