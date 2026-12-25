import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

T _pick<T>(T a, T b, double t) => t < 0.5 ? a : b;
double _lerp(double a, double b, double t) => lerpDouble(a, b, t)!;

/// Interactive gestures supported by [BlobFlutter].
enum BlobGesture {
  /// Dragging rotates the blob in 3D space with damping inertia.
  rotate,

  /// Two-finger pinch or scroll wheel zooms the blob between [BlobInteraction.minScale] and [BlobInteraction.maxScale].
  zoom,

  /// Mouse hover pushes nearby particles radially away from the cursor.
  hover,

  /// Mouse hover tilts the blob towards the cursor position in 3D space.
  tilt,
}

/// Physical behavior applied to particles near active touch or hover pointers.
enum BlobTouchMode {
  /// Pushes nearby particles radially away from the pointer (default).
  repel,

  /// Pulls nearby particles inward toward the pointer like a magnet.
  attract,

  /// Spins nearby particles tangentially around the pointer in a swirl.
  swirl,
}

/// Gesture reactivity, sensitivity, and zoom bounds for [BlobFlutter].
@immutable
class BlobInteraction with Diagnosticable {
  /// The active gestures enabled for pointer interactions.
  final Set<BlobGesture> gestures;

  /// Impulse intensity multiplier when particles are pushed away on tap or hover (`>= 0.0`, non-negative).
  final double sensitivity;

  /// Radius of influence for touch and mouse interactions relative to blob size (`>= 0.0`, non-negative).
  final double hoverRadius;

  /// Minimum pinch scale allowed (`> 0.0` and `<= maxScale`, strictly positive). Default: `0.1`.
  final double minScale;

  /// Maximum pinch scale allowed (`>= minScale`, strictly positive). Default: `10.0`.
  final double maxScale;

  /// How pointer events should be hit-tested by the blob container.
  final HitTestBehavior hitTestBehavior;

  /// Physical reaction mode when pointers interact with particles. Default: [BlobTouchMode.repel].
  final BlobTouchMode touchMode;

  /// Whether drag rotation remains at the rotated orientation after release (`true`)
  /// instead of springing back to `initialRotation` (`false`, default).
  final bool stickyDrag;

  /// Creates an interaction description.
  const BlobInteraction({
    this.gestures = const {},
    this.sensitivity = 0.4,
    this.hoverRadius = 0.3,
    this.minScale = 0.1,
    this.maxScale = 10.0,
    this.hitTestBehavior = HitTestBehavior.translucent,
    this.touchMode = BlobTouchMode.repel,
    this.stickyDrag = false,
  })  : assert(
            sensitivity >= 0.0, "BlobInteraction: 'sensitivity' must be >= 0."),
        assert(
            hoverRadius >= 0.0, "BlobInteraction: 'hoverRadius' must be >= 0."),
        assert(minScale > 0.0 && minScale <= maxScale,
            "BlobInteraction: 'minScale' must be > 0 and <= 'maxScale'.");

  /// Ignores all pointers; touches pass through seamlessly to widgets below.
  static const BlobInteraction none = BlobInteraction(
    gestures: {},
    sensitivity: 0.0,
  );

  /// Tapping pushes particles away with default sensitivity (default).
  static const BlobInteraction touch = BlobInteraction();

  /// Tap push, drag rotation, pinch zoom, and mouse hover/tilt.
  static const BlobInteraction full = BlobInteraction(
    gestures: {
      BlobGesture.rotate,
      BlobGesture.zoom,
      BlobGesture.hover,
      BlobGesture.tilt,
    },
  );

  /// Creates a copy with the given fields replaced.
  BlobInteraction copyWith({
    Set<BlobGesture>? gestures,
    double? sensitivity,
    double? hoverRadius,
    double? minScale,
    double? maxScale,
    HitTestBehavior? hitTestBehavior,
    BlobTouchMode? touchMode,
    bool? stickyDrag,
  }) {
    return BlobInteraction(
      gestures: gestures ?? this.gestures,
      sensitivity: sensitivity ?? this.sensitivity,
      hoverRadius: hoverRadius ?? this.hoverRadius,
      minScale: minScale ?? this.minScale,
      maxScale: maxScale ?? this.maxScale,
      hitTestBehavior: hitTestBehavior ?? this.hitTestBehavior,
      touchMode: touchMode ?? this.touchMode,
      stickyDrag: stickyDrag ?? this.stickyDrag,
    );
  }

  /// Interpolates between two interaction descriptions.
  static BlobInteraction lerp(BlobInteraction a, BlobInteraction b, double t) {
    if (identical(a, b)) return a;
    final double sensitivity =
        _lerp(a.sensitivity, b.sensitivity, t).clamp(0.0, double.infinity);
    final double hoverRadius =
        _lerp(a.hoverRadius, b.hoverRadius, t).clamp(0.0, double.infinity);
    final double minScale =
        _lerp(a.minScale, b.minScale, t).clamp(1e-4, double.infinity);
    final double rawMaxScale =
        _lerp(a.maxScale, b.maxScale, t).clamp(1e-4, double.infinity);
    final double maxScale = rawMaxScale < minScale ? minScale : rawMaxScale;
    return BlobInteraction(
      gestures: _pick(a.gestures, b.gestures, t),
      sensitivity: sensitivity,
      hoverRadius: hoverRadius,
      minScale: minScale,
      maxScale: maxScale,
      hitTestBehavior: _pick(a.hitTestBehavior, b.hitTestBehavior, t),
      touchMode: _pick(a.touchMode, b.touchMode, t),
      stickyDrag: _pick(a.stickyDrag, b.stickyDrag, t),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BlobInteraction &&
          setEquals(other.gestures, gestures) &&
          other.sensitivity == sensitivity &&
          other.hoverRadius == hoverRadius &&
          other.minScale == minScale &&
          other.maxScale == maxScale &&
          other.hitTestBehavior == hitTestBehavior &&
          other.touchMode == touchMode &&
          other.stickyDrag == stickyDrag;

  @override
  int get hashCode => Object.hash(
        Object.hashAllUnordered(gestures),
        sensitivity,
        hoverRadius,
        minScale,
        maxScale,
        hitTestBehavior,
        touchMode,
        stickyDrag,
      );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(IterableProperty<BlobGesture>('gestures', gestures))
      ..add(DoubleProperty('sensitivity', sensitivity))
      ..add(DoubleProperty('hoverRadius', hoverRadius))
      ..add(DoubleProperty('minScale', minScale))
      ..add(DoubleProperty('maxScale', maxScale))
      ..add(EnumProperty<HitTestBehavior>('hitTestBehavior', hitTestBehavior))
      ..add(EnumProperty<BlobTouchMode>('touchMode', touchMode))
      ..add(FlagProperty('stickyDrag', value: stickyDrag, ifTrue: 'sticky'));
  }
}
