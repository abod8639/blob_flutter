import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

T _pick<T>(T a, T b, double t) => t < 0.5 ? a : b;
double _lerp(double a, double b, double t) => lerpDouble(a, b, t)!;

/// Coloration and shader appearance of particles.
@immutable
class BlobColors with Diagnosticable {
  /// The gradient used when none is specified.
  static const Gradient defaultGradient = LinearGradient(
    colors: [Colors.blueAccent, Colors.purpleAccent],
  );

  final Gradient? _customGradient;
  final List<Color>? _linearColors;
  final AlignmentGeometry? _linearBegin;
  final AlignmentGeometry? _linearEnd;
  final Color? _solidColor;

  /// Linear, radial, or sweep gradient wrapped around the 3D surface.
  Gradient get gradient {
    final customGradient = _customGradient;
    if (customGradient != null) return customGradient;
    final solidColor = _solidColor;
    if (solidColor != null) {
      return LinearGradient(colors: [solidColor, solidColor]);
    }
    return LinearGradient(
      colors: _linearColors ?? const [Colors.blueAccent, Colors.purpleAccent],
      begin: _linearBegin ?? Alignment.topLeft,
      end: _linearEnd ?? Alignment.bottomRight,
    );
  }

  /// Speed at which colors flow over the surface. `0` keeps them static.
  /// Default: 1.0.
  final double flow;

  /// Strength of the liquid shimmer on the gradient. Default: 1.0.
  final double shimmer;

  /// Whether colors cycle through the rainbow spectrum instead of [gradient].
  final bool isRainbow;

  /// Canvas blend mode; [BlendMode.plus] or [BlendMode.screen] produce vibrant neon glows.
  final BlendMode blendMode;

  /// Creates a color description.
  const BlobColors({
    Gradient gradient = defaultGradient,
    this.flow = 1.0,
    this.shimmer = 1.0,
    this.blendMode = BlendMode.srcOver,
  })  : _customGradient = gradient,
        _linearColors = null,
        _linearBegin = null,
        _linearEnd = null,
        _solidColor = null,
        isRainbow = false,
        assert(flow >= 0.0 && flow <= 5.0,
            "BlobColors: 'flow' must be in [0, 5]."),
        assert(shimmer >= 0.0 && shimmer <= 5.0,
            "BlobColors: 'shimmer' must be in [0, 5].");

  /// A diagonal linear gradient through [colors].
  const BlobColors.linear(
    List<Color> colors, {
    AlignmentGeometry begin = Alignment.topLeft,
    AlignmentGeometry end = Alignment.bottomRight,
    this.flow = 1.0,
    this.shimmer = 1.0,
    this.blendMode = BlendMode.srcOver,
  })  : _customGradient = null,
        _linearColors = colors,
        _linearBegin = begin,
        _linearEnd = end,
        _solidColor = null,
        isRainbow = false,
        assert(flow >= 0.0 && flow <= 5.0,
            "BlobColors: 'flow' must be in [0, 5]."),
        assert(shimmer >= 0.0 && shimmer <= 5.0,
            "BlobColors: 'shimmer' must be in [0, 5].");

  /// A radial gradient through [colors], from the center outward.
  BlobColors.radial(
    List<Color> colors, {
    double flow = 1.0,
    double shimmer = 1.0,
    BlendMode blendMode = BlendMode.srcOver,
  }) : this(
          gradient: RadialGradient(colors: colors),
          flow: flow,
          shimmer: shimmer,
          blendMode: blendMode,
        );

  /// A sweep gradient through [colors], around the vertical axis.
  BlobColors.sweep(
    List<Color> colors, {
    double flow = 1.0,
    double shimmer = 1.0,
    BlendMode blendMode = BlendMode.srcOver,
  }) : this(
          gradient: SweepGradient(colors: colors),
          flow: flow,
          shimmer: shimmer,
          blendMode: blendMode,
        );

  /// A single solid color.
  const BlobColors.solid(
    Color color, {
    this.blendMode = BlendMode.srcOver,
  })  : _customGradient = null,
        _linearColors = null,
        _linearBegin = null,
        _linearEnd = null,
        _solidColor = color,
        flow = 0.0,
        shimmer = 0.0,
        isRainbow = false;

  /// Colors dynamically cycling through the rainbow.
  const BlobColors.rainbow({
    this.flow = 1.0,
    this.shimmer = 1.0,
    this.blendMode = BlendMode.srcOver,
  })  : _customGradient = defaultGradient,
        _linearColors = null,
        _linearBegin = null,
        _linearEnd = null,
        _solidColor = null,
        isRainbow = true,
        assert(flow >= 0.0 && flow <= 5.0,
            "BlobColors: 'flow' must be in [0, 5]."),
        assert(shimmer >= 0.0 && shimmer <= 5.0,
            "BlobColors: 'shimmer' must be in [0, 5].");

  /// Creates a copy with the given fields replaced.
  BlobColors copyWith({
    Gradient? gradient,
    double? flow,
    double? shimmer,
    BlendMode? blendMode,
  }) {
    if (isRainbow && gradient == null) {
      return BlobColors.rainbow(
        flow: flow ?? this.flow,
        shimmer: shimmer ?? this.shimmer,
        blendMode: blendMode ?? this.blendMode,
      );
    }
    return BlobColors(
      gradient: gradient ?? this.gradient,
      flow: flow ?? this.flow,
      shimmer: shimmer ?? this.shimmer,
      blendMode: blendMode ?? this.blendMode,
    );
  }

  /// Interpolates between two color descriptions (gradients cross-fade).
  static BlobColors lerp(BlobColors a, BlobColors b, double t) {
    if (identical(a, b)) return a;
    final bool rainbow = _pick(a.isRainbow, b.isRainbow, t);
    if (rainbow) {
      return BlobColors.rainbow(
        flow: _lerp(a.flow, b.flow, t),
        shimmer: _lerp(a.shimmer, b.shimmer, t),
        blendMode: _pick(a.blendMode, b.blendMode, t),
      );
    }
    return BlobColors(
      gradient: Gradient.lerp(a.gradient, b.gradient, t) ?? b.gradient,
      flow: _lerp(a.flow, b.flow, t),
      shimmer: _lerp(a.shimmer, b.shimmer, t),
      blendMode: _pick(a.blendMode, b.blendMode, t),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! BlobColors) return false;
    if (flow != other.flow ||
        shimmer != other.shimmer ||
        isRainbow != other.isRainbow ||
        blendMode != other.blendMode) {
      return false;
    }
    if (_solidColor != null && other._solidColor != null) {
      return _solidColor == other._solidColor;
    }
    if (_linearColors != null && other._linearColors != null) {
      return listEquals(_linearColors, other._linearColors) &&
          _linearBegin == other._linearBegin &&
          _linearEnd == other._linearEnd;
    }
    return gradient == other.gradient;
  }

  @override
  int get hashCode {
    if (_solidColor != null) {
      return Object.hash(_solidColor, blendMode);
    }
    final linearColors = _linearColors;
    if (linearColors != null) {
      return Object.hash(
        Object.hashAll(linearColors),
        _linearBegin,
        _linearEnd,
        flow,
        shimmer,
        isRainbow,
        blendMode,
      );
    }
    return Object.hash(gradient, flow, shimmer, isRainbow, blendMode);
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<Gradient>('gradient', gradient))
      ..add(DoubleProperty('flow', flow))
      ..add(DoubleProperty('shimmer', shimmer))
      ..add(FlagProperty('isRainbow', value: isRainbow, ifTrue: 'rainbow'))
      ..add(EnumProperty<BlendMode>('blendMode', blendMode));
  }
}
