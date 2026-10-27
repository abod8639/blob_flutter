import 'dart:async';

import 'package:blob_flutter/blob_flutter.dart';

/// Many tests exercise the deprecated API on purpose; keep their output free
/// of migration warnings. `blob_deprecation_test.dart` turns them back on.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  BlobFlutter.debugDeprecationWarnings = false;
  await testMain();
}
