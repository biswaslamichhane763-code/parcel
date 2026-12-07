import 'dart:async';

import 'package:parcel/home_fx.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  loopAnimationsEnabled = false;
  await testMain();
}
