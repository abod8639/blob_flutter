import 'package:flutter/widgets.dart';

import '../blob_exception.dart';

export '../blob_exception.dart';
export 'blob_error_view.dart';

/// Semantic alias for [BlobFlutterException].
typedef BlobError = BlobFlutterException;

/// Signature for a builder that creates a widget to display when blob rendering fails.
typedef BlobErrorBuilder = Widget Function(
    BuildContext context, BlobFlutterException error);

/// Signature for handling errors reported by [BlobFlutter].
typedef BlobErrorCallback = void Function(
    BlobFlutterException error, StackTrace stackTrace);

/// Standard error handler callbacks and utilities.
abstract final class BlobErrorHandler {
  /// Silently ignores errors without printing to the debug console or logging.
  static void ignore(Object error, StackTrace stackTrace) {}
}
