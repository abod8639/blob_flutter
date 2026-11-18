import 'dart:ui';

/// Extension providing modern [Color] channel getters (`a`, `r`, `g`, `b`) as normalized `double` [0.0, 1.0].
///
/// On Flutter >= 3.27.0, the native instance getters on [Color] shadow this extension.
/// On Flutter < 3.27.0, this extension provides backward compatibility.
extension BlobColorCompat on Color {
  /// Normalized alpha channel in range [0.0, 1.0].
  // ignore: deprecated_member_use
  double get a => opacity;

  /// Normalized red channel in range [0.0, 1.0].
  // ignore: deprecated_member_use
  double get r => red / 255.0;

  /// Normalized green channel in range [0.0, 1.0].
  // ignore: deprecated_member_use
  double get g => green / 255.0;

  /// Normalized blue channel in range [0.0, 1.0].
  // ignore: deprecated_member_use
  double get b => blue / 255.0;
}
