import 'dart:async';

import 'package:design_widgets/design_widgets.dart' show DesignFonts;
import 'package:flutter_test/flutter_test.dart' show tearDownAll;
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';

/// Enables leak tracking before setting up each test library.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  LeakTesting.enable();
  tearDownAll(DesignFonts.registry.dispose);
  await testMain();
}
