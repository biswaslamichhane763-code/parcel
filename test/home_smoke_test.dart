import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parcel/main.dart';
import 'package:parcel/game.dart';
import 'package:parcel/home_fx.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('home screen animates without errors', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    tester.view.physicalSize = const Size(1080, 2200);
    tester.view.devicePixelRatio = 3;
    await tester.pumpWidget(ParcelStackApp(store: ProgressStore(prefs)));
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(find.byType(PlayButton), findsOneWidget);
  });
}
