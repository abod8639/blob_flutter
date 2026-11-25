import 'package:flutter/widgets.dart';

import 'blob_exception.dart';

/// A standard, lightweight widget displayed when [BlobFlutter] encounters an unrecoverable failure.
///
/// Can be used as a tear-off for `BlobFlutter(errorBuilder: BlobErrorView.builder)`.
class BlobErrorView extends StatelessWidget {
  /// The error that occurred.
  final BlobFlutterException error;

  /// Creates a fallback error view.
  const BlobErrorView({super.key, required this.error});

  /// Standard builder tear-off for [BlobFlutter.errorBuilder].
  static Widget builder(BuildContext context, BlobFlutterException error) {
    return BlobErrorView(error: error);
  }

  /// Hidden error view builder tear-off that renders nothing on failure.
  static Widget hidden(BuildContext context, Object error) =>
      const SizedBox.shrink();

  @override
  Widget build(BuildContext context) {
    const errorColor = Color(0xFFD32F2F);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              IconData(0xf712, fontFamily: 'MaterialIcons'),
              color: errorColor,
              size: 32.0,
            ),
            const SizedBox(height: 8.0),
            const Text(
              'Blob Rendering Error',
              style: TextStyle(
                color: errorColor,
                fontWeight: FontWeight.bold,
                fontSize: 14.0,
              ),
            ),
            if (error.details != null) ...[
              const SizedBox(height: 4.0),
              Text(
                error.details!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF757575),
                  fontSize: 12.0,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
