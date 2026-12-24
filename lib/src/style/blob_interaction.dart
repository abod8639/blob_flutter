import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

T _pick<T>(T a, T b, double t) => t < 0.5 ? a : b;
double _lerp(double a, double b, double t) => lerpDouble(a, b, t)!;

/// Interactive gestures supported by [BlobFlutter].
enum BlobGesture {
  /// Dragging rotates the blob in 3D space with damping inertia.
  rotate,

  /// Two-finger pinch or scroll wheel zooms the blob between [minScale] and [maxScale].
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
  final Set<BlobGesture> _gestures;
  final double _sensitivity;
  final double _hoverRadius;
  final double _minScale;
  final double _maxScale;

  /// How pointer events should be hit-tested by the blob container.
  final HitTestBehavior hitTestBehavior;

  /// Physical reaction mode when pointers interact with particles. Default: [BlobTouchMode.repel].
  final BlobTouchMode touchMode;

  /// Whether drag rotation remains at the rotated orientation after release (`true`)
  /// instead of springing back to `initialRotation` (`false`, default).
  final bool stickyDrag;

  // ── Legacy storage fields for const backward compatibility ─────────────────
  final bool? _legacyEnabled;
  final bool? _legacyRotate;
  final bool? _legacyZoom;
  final bool? _legacyHover;
  final bool? _legacyTilt;
  final double? _legacyStrength;
  final double? _legacyReach;
  final double? _legacyMinZoom;
  final double? _legacyMaxZoom;

  /// The active gestures enabled for pointer interactions.
  Set<BlobGesture> get gestures {
    if (_legacyEnabled == false) return const {};
    if (_legacyRotate != null ||
        _legacyZoom != null ||
        _legacyHover != null ||
        _legacyTilt != null) {
      return {
        if (_legacyRotate ?? _gestures.contains(BlobGesture.rotate))
          BlobGesture.rotate,
        if (_legacyZoom ?? _gestures.contains(BlobGesture.zoom))
          BlobGesture.zoom,
        if (_legacyHover ?? _gestures.contains(BlobGesture.hover))
          BlobGesture.hover,
        if (_legacyTilt ?? _gestures.contains(BlobGesture.tilt))
          BlobGesture.tilt,
      };
    }
    return _gestures;
  }

  /// Impulse intensity multiplier when particles are pushed away on tap or hover.
  double get sensitivity => _legacyStrength ?? _sensitivity;

  /// Radius of influence for touch and mouse interactions relative to blob size.
  double get hoverRadius => _legacyReach ?? _hoverRadius;

  /// Minimum pinch scale allowed. Default: 0.1.
  double get minScale => _legacyMinZoom ?? _minScale;

  /// Maximum pinch scale allowed. Default: 10.0.
  double get maxScale => _legacyMaxZoom ?? _maxScale;

  // ── Backward Compatibility Getters ──────────────────────────────────────────

  /// Whether pointer interaction is enabled.
  @Deprecated('Use BlobInteraction.none instead. Will be removed in 2.0.')
  bool get enabled =>
      _legacyEnabled ?? (gestures.isNotEmpty || sensitivity > 0.0);

  /// Deprecated alias for gestures containing [BlobGesture.rotate].
  @Deprecated(
      'Use gestures.contains(BlobGesture.rotate) instead. Will be removed in 2.0.')
  bool get rotate => _legacyRotate ?? gestures.contains(BlobGesture.rotate);

  /// Deprecated alias for gestures containing [BlobGesture.zoom].
  @Deprecated(
      'Use gestures.contains(BlobGesture.zoom) instead. Will be removed in 2.0.')
  bool get zoom => _legacyZoom ?? gestures.contains(BlobGesture.zoom);

  /// Deprecated alias for gestures containing [BlobGesture.hover].
  @Deprecated(
      'Use gestures.contains(BlobGesture.hover) instead. Will be removed in 2.0.')
  bool get hover => _legacyHover ?? gestures.contains(BlobGesture.hover);

  /// Deprecated alias for gestures containing [BlobGesture.tilt].
  @Deprecated(
      'Use gestures.contains(BlobGesture.tilt) instead. Will be removed in 2.0.')
  bool get tilt => _legacyTilt ?? gestures.contains(BlobGesture.tilt);

  /// Deprecated alias for [sensitivity].
  @Deprecated('Use sensitivity instead. Will be removed in 2.0.')
  double get strength => sensitivity;

  /// Deprecated alias for [hoverRadius].
  @Deprecated('Use hoverRadius instead. Will be removed in 2.0.')
  double get reach => hoverRadius;

  /// Deprecated alias for [minScale].
  @Deprecated('Use minScale instead. Will be removed in 2.0.')
  double get minZoom => minScale;

  /// Deprecated alias for [maxScale].
  @Deprecated('Use maxScale instead. Will be removed in 2.0.')
  double get maxZoom => maxScale;

  /// Creates an interaction description.
  const BlobInteraction({
    Set<BlobGesture> gestures = const {},
    double sensitivity = 0.4,
    double hoverRadius = 0.3,
    double minScale = 0.1,
    double maxScale = 10.0,
    this.hitTestBehavior = HitTestBehavior.translucent,
    this.touchMode = BlobTouchMode.repel,
    this.stickyDrag = false,
    // Deprecated legacy parameters:
    @Deprecated('Use gestures: {} or BlobInteraction.none instead.')
    bool? enabled,
    @Deprecated('Use gestures: {BlobGesture.rotate} instead.') bool? rotate,
    @Deprecated('Use gestures: {BlobGesture.zoom} instead.') bool? zoom,
    @Deprecated('Use gestures: {BlobGesture.hover} instead.') bool? hover,
    @Deprecated('Use gestures: {BlobGesture.tilt} instead.') bool? tilt,
    @Deprecated('Use sensitivity instead.') double? strength,
    @Deprecated('Use hoverRadius instead.') double? reach,
    @Deprecated('Use minScale instead.') double? minZoom,
    @Deprecated('Use maxScale instead.') double? maxZoom,
  })  : _gestures = gestures,
        _sensitivity = sensitivity,
        _hoverRadius = hoverRadius,
        _minScale = minScale,
        _maxScale = maxScale,
        _legacyEnabled = enabled,
        _legacyRotate = rotate,
        _legacyZoom = zoom,
        _legacyHover = hover,
        _legacyTilt = tilt,
        _legacyStrength = strength,
        _legacyReach = reach,
        _legacyMinZoom = minZoom,
        _legacyMaxZoom = maxZoom,
        assert((strength ?? sensitivity) >= 0.0,
            "BlobInteraction: 'sensitivity' must be >= 0."),
        assert((reach ?? hoverRadius) >= 0.0,
            "BlobInteraction: 'hoverRadius' must be >= 0."),
        assert(
            (minZoom ?? minScale) > 0.0 &&
                (minZoom ?? minScale) <= (maxZoom ?? maxScale),
            "BlobInteraction: 'minScale' must be > 0 and <= 'maxScale'.");

  /// Ignores all pointers; touches pass through seamlessly to widgets below.
  static const BlobInteraction none = BlobInteraction(
    gestures: {},
    sensitivity: 0.0,
    enabled: false,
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
    rotate: true,
    zoom: true,
    hover: true,
    tilt: true,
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
    // Deprecated legacy overrides:
    bool? enabled,
    bool? rotate,
    bool? zoom,
    bool? hover,
    bool? tilt,
    double? strength,
    double? reach,
    double? minZoom,
    double? maxZoom,
  }) {
    Set<BlobGesture>? effectiveGestures = gestures;
    if (effectiveGestures == null &&
        (rotate != null || zoom != null || hover != null || tilt != null)) {
      effectiveGestures = {
        if (rotate ?? this.rotate) BlobGesture.rotate,
        if (zoom ?? this.zoom) BlobGesture.zoom,
        if (hover ?? this.hover) BlobGesture.hover,
        if (tilt ?? this.tilt) BlobGesture.tilt,
      };
    }
    if (enabled == false) {
      effectiveGestures = const {};
    }

    return BlobInteraction(
      gestures: effectiveGestures ?? this.gestures,
      sensitivity: sensitivity ??
          strength ??
          (enabled == false ? 0.0 : this.sensitivity),
      hoverRadius: hoverRadius ?? reach ?? this.hoverRadius,
      minScale: minScale ?? minZoom ?? this.minScale,
      maxScale: maxScale ?? maxZoom ?? this.maxScale,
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
      enabled: _pick(a.enabled, b.enabled, t),
      rotate: _pick(a.rotate, b.rotate, t),
      zoom: _pick(a.zoom, b.zoom, t),
      hover: _pick(a.hover, b.hover, t),
      tilt: _pick(a.tilt, b.tilt, t),
      strength: sensitivity,
      reach: hoverRadius,
      minZoom: minScale,
      maxZoom: maxScale,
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
      ..add(FlagProperty('enabled', value: enabled, ifFalse: 'disabled'))
      ..add(FlagProperty('rotate', value: rotate, ifTrue: 'rotate'))
      ..add(FlagProperty('zoom', value: zoom, ifTrue: 'zoom'))
      ..add(FlagProperty('hover', value: hover, ifTrue: 'hover'))
      ..add(FlagProperty('tilt', value: tilt, ifTrue: 'tilt'))
      ..add(DoubleProperty('sensitivity', sensitivity))
      ..add(DoubleProperty('hoverRadius', hoverRadius))
      ..add(DoubleProperty('strength', strength))
      ..add(DoubleProperty('reach', reach))
      ..add(DoubleProperty('minScale', minScale))
      ..add(DoubleProperty('maxScale', maxScale))
      ..add(EnumProperty<HitTestBehavior>('hitTestBehavior', hitTestBehavior))
      ..add(EnumProperty<BlobTouchMode>('touchMode', touchMode))
      ..add(FlagProperty('stickyDrag', value: stickyDrag, ifTrue: 'sticky'));
  }
}
