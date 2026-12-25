import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';

double _lerp(double a, double b, double t) => lerpDouble(a, b, t)!;

/// How the blob moves over time: speed, deformation intensity, spin, and inertia.
@immutable
class BlobMotion with Diagnosticable {
  /// Playback speed of deformation, spin, and color flow (`>= 0.0`, non-negative).
  /// `0.0` freezes the blob (and allows it to stop rendering while idle). Default: `1.0`.
  final double speed;

  /// How strongly the surface deforms (`>= 0.0`, non-negative).
  /// `0.0` is a perfect sphere. Default: `1.0`.
  final double intensity;

  /// Continuous rotation speed around the vertical Y-axis.
  ///
  /// Accepts negative values to reverse the rotation direction; `0.0` disables
  /// continuous spin. Default: `0.5`.
  final double spin;

  /// How long drag rotation keeps going after release, in `[0.0, 1.0)` (non-negative;
  /// `1.0` is not allowed). Higher values decay more slowly. Default: `0.92`.
  final double inertia;

  /// Creates a motion description.
  const BlobMotion({
    this.speed = 1.0,
    this.intensity = 1.0,
    this.spin = 0.5,
    this.inertia = 0.92,
  })  : assert(speed >= 0.0, "BlobMotion: 'speed' must be >= 0."),
        assert(intensity >= 0.0, "BlobMotion: 'intensity' must be >= 0."),
        assert(inertia >= 0.0 && inertia < 1.0,
            "BlobMotion: 'inertia' must be in [0, 1).");

  /// A motionless blob; rendering stops once inertia settles.
  static const BlobMotion still = BlobMotion(speed: 0.0);

  /// Creates a copy with the given fields replaced.
  BlobMotion copyWith({
    double? speed,
    double? intensity,
    double? spin,
    double? inertia,
  }) {
    return BlobMotion(
      speed: speed ?? this.speed,
      intensity: intensity ?? this.intensity,
      spin: spin ?? this.spin,
      inertia: inertia ?? this.inertia,
    );
  }

  /// Interpolates between two motions.
  static BlobMotion lerp(BlobMotion a, BlobMotion b, double t) {
    if (identical(a, b)) return a;
    return BlobMotion(
      speed: _lerp(a.speed, b.speed, t).clamp(0.0, double.infinity),
      intensity: _lerp(a.intensity, b.intensity, t).clamp(0.0, double.infinity),
      spin: _lerp(a.spin, b.spin, t),
      inertia: _lerp(a.inertia, b.inertia, t).clamp(0.0, 0.9999),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BlobMotion &&
          other.speed == speed &&
          other.intensity == intensity &&
          other.spin == spin &&
          other.inertia == inertia;

  @override
  int get hashCode => Object.hash(speed, intensity, spin, inertia);

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DoubleProperty('speed', speed))
      ..add(DoubleProperty('intensity', intensity))
      ..add(DoubleProperty('spin', spin))
      ..add(DoubleProperty('inertia', inertia));
  }
}
