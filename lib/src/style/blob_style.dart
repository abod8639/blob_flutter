import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'blob_colors.dart';
import 'blob_interaction.dart';
import 'blob_motion.dart';
import 'blob_performance.dart';
import 'blob_shape.dart';

export 'blob_colors.dart';
export 'blob_interaction.dart';
export 'blob_motion.dart';
export 'blob_performance.dart';
export 'blob_shape.dart';

T _pick<T>(T a, T b, double t) => t < 0.5 ? a : b;

/// Complete visual, interactive, and performance style description for [BlobFlutter].
///
/// Encapsulates geometry ([shape]), dynamics ([motion]), shader colors ([colors]),
/// gestures ([interaction]), and fidelity ([performance]).
///
/// Every component is immutable, `const`-friendly, comparable with `==`, and supports
/// `copyWith` and `lerp` for smooth runtime transitions with `BlobController.animateTo`.
@immutable
class BlobStyle with Diagnosticable {
  /// Geometry: particle count, size, noise algorithm, perspective depth, and placement.
  final BlobShape shape;

  /// Animation: speed, deformation intensity, spin, and drag inertia.
  final BlobMotion motion;

  /// Gradient, color flow, shimmer, rainbow mode, and canvas blending.
  final BlobColors colors;

  /// Which gestures the blob reacts to, sensitivity, and zoom bounds.
  final BlobInteraction interaction;

  /// Frame-rate and fidelity trade-offs.
  final BlobPerformance performance;

  /// Creates a style. Every group defaults to its library defaults.
  const BlobStyle({
    this.shape = const BlobShape(),
    this.motion = const BlobMotion(),
    this.colors = const BlobColors(),
    this.interaction = BlobInteraction.touch,
    this.performance = BlobPerformance.balanced,
  });

  // ── Presets ─────────────────────────────────────────────────────────────────

  /// Glowing cyan-to-magenta particles with additive blending.
  static const BlobStyle neon = BlobStyle(
    shape: BlobShape(
      particleSize: 1.6,
      pointSize: 1.6,
      noise: BlobNoise.simplex,
    ),
    colors: BlobColors(
      gradient: LinearGradient(
        colors: [Color(0xFF00F5D4), Color(0xFFFF00E5)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      shimmer: 1.5,
      blendMode: BlendMode.plus,
    ),
  );

  /// Rolling ocean surface in blues and mint.
  static const BlobStyle ocean = BlobStyle(
    shape: BlobShape(noise: BlobNoise.wave),
    motion: BlobMotion(speed: 0.8),
    colors: BlobColors(
      gradient: LinearGradient(
        colors: [Color(0xFF023E8A), Color(0xFF00B4D8), Color(0xFF06D6A0)],
      ),
    ),
  );

  /// Slow, gentle, and battery-friendly; suited to decorative backgrounds.
  static const BlobStyle calm = BlobStyle(
    shape: BlobShape(
      particleCount: 2500,
      particles: 2500,
    ),
    motion: BlobMotion(speed: 0.4, intensity: 0.6, spin: 0.2),
    colors: BlobColors(
      gradient: LinearGradient(colors: [Color(0xFF7B2CBF), Color(0xFF4ECDC4)]),
      flow: 0.5,
    ),
    performance: BlobPerformance(maxFrameRate: 30, maxFps: 30),
  );

  /// Creates a copy with the given groups replaced.
  BlobStyle copyWith({
    BlobShape? shape,
    BlobMotion? motion,
    BlobColors? colors,
    BlobInteraction? interaction,
    BlobPerformance? performance,
  }) {
    return BlobStyle(
      shape: shape ?? this.shape,
      motion: motion ?? this.motion,
      colors: colors ?? this.colors,
      interaction: interaction ?? this.interaction,
      performance: performance ?? this.performance,
    );
  }

  /// Interpolates between two styles.
  static BlobStyle lerp(BlobStyle a, BlobStyle b, double t) {
    if (identical(a, b) || t == 0.0) return a;
    if (t == 1.0) return b;
    return BlobStyle(
      shape: BlobShape.lerp(a.shape, b.shape, t),
      motion: BlobMotion.lerp(a.motion, b.motion, t),
      colors: BlobColors.lerp(a.colors, b.colors, t),
      interaction: BlobInteraction.lerp(a.interaction, b.interaction, t),
      performance: _pick(a.performance, b.performance, t),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BlobStyle &&
          other.shape == shape &&
          other.motion == motion &&
          other.colors == colors &&
          other.interaction == interaction &&
          other.performance == performance;

  @override
  int get hashCode =>
      Object.hash(shape, motion, colors, interaction, performance);

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<BlobShape>('shape', shape))
      ..add(DiagnosticsProperty<BlobMotion>('motion', motion))
      ..add(DiagnosticsProperty<BlobColors>('colors', colors))
      ..add(DiagnosticsProperty<BlobInteraction>('interaction', interaction))
      ..add(DiagnosticsProperty<BlobPerformance>('performance', performance));
  }
}
