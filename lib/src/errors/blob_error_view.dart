import 'package:material_ui/material_ui.dart';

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
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline_rounded,
              color: Theme.of(context).colorScheme.error,
              size: 32.0,
            ),
            const SizedBox(height: 8.0),
            Text(
              'Blob Rendering Error',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: Theme.of(context).colorScheme.error,
                    fontWeight: FontWeight.bold,
                  ),
            ),
            if (error.details != null) ...[
              const SizedBox(height: 4.0),
              Text(
                error.details!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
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
