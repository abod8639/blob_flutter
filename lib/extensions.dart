import 'package:flutter/widgets.dart';

/// Optional Flutter [BuildContext] extensions for `blob_flutter`.
///
/// Import explicitly via:
/// ```dart
/// import 'package:blob_flutter/extensions.dart';
/// ```
extension BlobContextX on BuildContext {
  /// Convenient accessor to check if animations are disabled on the current media query context.
  bool get isBlobReducedMotion =>
      MediaQuery.maybeDisableAnimationsOf(this) ?? false;
}
