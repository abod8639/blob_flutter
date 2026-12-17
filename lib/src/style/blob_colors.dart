import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

T _pick<T>(T a, T b, double t) => t < 0.5 ? a : b;
double _lerp(double a, double b, double t) => lerpDouble(a, b, t)!;

/// Coloration and shader appearance of particles.
@immutable
class BlobColors with Diagnosticable {
  /// The gradient used when none is specified.
  static const Gradient defaultGradient = LinearGradient(
    colors: [Color(0xFF448AFF), Color(0xFFE040FB)],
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
      colors: _linearColors ?? const [Color(0xFF448AFF), Color(0xFFE040FB)],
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

  /// Whether particles render with a soft luminous aura around each point.
  final bool glow;

  /// Global opacity multiplier in `[0.0, 1.0]`. Applied without `saveLayer` overhead.
  final double opacity;

  /// 3D Fresnel rim lighting intensity in `[0.0, 2.0]` applied by the GPU shader.
  final double rimLight;

  /// Creates a color description.
  const BlobColors({
    Gradient gradient = defaultGradient,
    this.flow = 1.0,
    this.shimmer = 1.0,
    this.blendMode = BlendMode.srcOver,
    this.glow = false,
    this.opacity = 1.0,
    this.rimLight = 0.0,
  })  : _customGradient = gradient,
        _linearColors = null,
        _linearBegin = null,
        _linearEnd = null,
        _solidColor = null,
        isRainbow = false,
        assert(flow >= 0.0 && flow <= 5.0,
            "BlobColors: 'flow' must be in [0, 5]."),
        assert(shimmer >= 0.0 && shimmer <= 5.0,
            "BlobColors: 'shimmer' must be in [0, 5]."),
        assert(opacity >= 0.0 && opacity <= 1.0,
            "BlobColors: 'opacity' must be in [0, 1]."),
        assert(rimLight >= 0.0 && rimLight <= 2.0,
            "BlobColors: 'rimLight' must be in [0, 2].");

  /// A diagonal linear gradient through [colors].
  const BlobColors.linear(
    List<Color> colors, {
    AlignmentGeometry begin = Alignment.topLeft,
    AlignmentGeometry end = Alignment.bottomRight,
    this.flow = 1.0,
    this.shimmer = 1.0,
    this.blendMode = BlendMode.srcOver,
    this.glow = false,
    this.opacity = 1.0,
    this.rimLight = 0.0,
  })  : _customGradient = null,
        _linearColors = colors,
        _linearBegin = begin,
        _linearEnd = end,
        _solidColor = null,
        isRainbow = false,
        assert(flow >= 0.0 && flow <= 5.0,
            "BlobColors: 'flow' must be in [0, 5]."),
        assert(shimmer >= 0.0 && shimmer <= 5.0,
            "BlobColors: 'shimmer' must be in [0, 5]."),
        assert(opacity >= 0.0 && opacity <= 1.0,
            "BlobColors: 'opacity' must be in [0, 1]."),
        assert(rimLight >= 0.0 && rimLight <= 2.0,
            "BlobColors: 'rimLight' must be in [0, 2].");

  /// A radial gradient through [colors], from the center outward.
  BlobColors.radial(
    List<Color> colors, {
    double flow = 1.0,
    double shimmer = 1.0,
    BlendMode blendMode = BlendMode.srcOver,
    bool glow = false,
    double opacity = 1.0,
    double rimLight = 0.0,
  }) : this(
          gradient: RadialGradient(colors: colors),
          flow: flow,
          shimmer: shimmer,
          blendMode: blendMode,
          glow: glow,
          opacity: opacity,
          rimLight: rimLight,
        );

  /// A sweep gradient through [colors], around the vertical axis.
  BlobColors.sweep(
    List<Color> colors, {
    double flow = 1.0,
    double shimmer = 1.0,
    BlendMode blendMode = BlendMode.srcOver,
    bool glow = false,
    double opacity = 1.0,
    double rimLight = 0.0,
  }) : this(
          gradient: SweepGradient(colors: colors),
          flow: flow,
          shimmer: shimmer,
          blendMode: blendMode,
          glow: glow,
          opacity: opacity,
          rimLight: rimLight,
        );

  /// A single solid color.
  const BlobColors.solid(
    Color color, {
    this.blendMode = BlendMode.srcOver,
    this.glow = false,
    this.opacity = 1.0,
    this.rimLight = 0.0,
  })  : _customGradient = null,
        _linearColors = null,
        _linearBegin = null,
        _linearEnd = null,
        _solidColor = color,
        flow = 0.0,
        shimmer = 0.0,
        isRainbow = false,
        assert(opacity >= 0.0 && opacity <= 1.0,
            "BlobColors: 'opacity' must be in [0, 1]."),
        assert(rimLight >= 0.0 && rimLight <= 2.0,
            "BlobColors: 'rimLight' must be in [0, 2].");

  /// Colors dynamically cycling through the rainbow.
  const BlobColors.rainbow({
    this.flow = 1.0,
    this.shimmer = 1.0,
    this.blendMode = BlendMode.srcOver,
    this.glow = false,
    this.opacity = 1.0,
    this.rimLight = 0.0,
  })  : _customGradient = defaultGradient,
        _linearColors = null,
        _linearBegin = null,
        _linearEnd = null,
        _solidColor = null,
        isRainbow = true,
        assert(flow >= 0.0 && flow <= 5.0,
            "BlobColors: 'flow' must be in [0, 5]."),
        assert(shimmer >= 0.0 && shimmer <= 5.0,
            "BlobColors: 'shimmer' must be in [0, 5]."),
        assert(opacity >= 0.0 && opacity <= 1.0,
            "BlobColors: 'opacity' must be in [0, 1]."),
        assert(rimLight >= 0.0 && rimLight <= 2.0,
            "BlobColors: 'rimLight' must be in [0, 2].");

  /// Creates a copy with the given fields replaced.
  BlobColors copyWith({
    Gradient? gradient,
    double? flow,
    double? shimmer,
    BlendMode? blendMode,
    bool? glow,
    double? opacity,
    double? rimLight,
  }) {
    if (isRainbow && gradient == null) {
      return BlobColors.rainbow(
        flow: flow ?? this.flow,
        shimmer: shimmer ?? this.shimmer,
        blendMode: blendMode ?? this.blendMode,
        glow: glow ?? this.glow,
        opacity: opacity ?? this.opacity,
        rimLight: rimLight ?? this.rimLight,
      );
    }
    return BlobColors(
      gradient: gradient ?? this.gradient,
      flow: flow ?? this.flow,
      shimmer: shimmer ?? this.shimmer,
      blendMode: blendMode ?? this.blendMode,
      glow: glow ?? this.glow,
      opacity: opacity ?? this.opacity,
      rimLight: rimLight ?? this.rimLight,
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
        glow: _pick(a.glow, b.glow, t),
        opacity: _lerp(a.opacity, b.opacity, t),
        rimLight: _lerp(a.rimLight, b.rimLight, t),
      );
    }
    return BlobColors(
      gradient: Gradient.lerp(a.gradient, b.gradient, t) ?? b.gradient,
      flow: _lerp(a.flow, b.flow, t),
      shimmer: _lerp(a.shimmer, b.shimmer, t),
      blendMode: _pick(a.blendMode, b.blendMode, t),
      glow: _pick(a.glow, b.glow, t),
      opacity: _lerp(a.opacity, b.opacity, t),
      rimLight: _lerp(a.rimLight, b.rimLight, t),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! BlobColors) return false;
    if (flow != other.flow ||
        shimmer != other.shimmer ||
        isRainbow != other.isRainbow ||
        blendMode != other.blendMode ||
        glow != other.glow ||
        opacity != other.opacity ||
        rimLight != other.rimLight) {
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
      return Object.hash(_solidColor, blendMode, glow, opacity, rimLight);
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
        glow,
        opacity,
        rimLight,
      );
    }
    return Object.hash(
      gradient,
      flow,
      shimmer,
      isRainbow,
      blendMode,
      glow,
      opacity,
      rimLight,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<Gradient>('gradient', gradient))
      ..add(DoubleProperty('flow', flow))
      ..add(DoubleProperty('shimmer', shimmer))
      ..add(FlagProperty('isRainbow', value: isRainbow, ifTrue: 'rainbow'))
      ..add(EnumProperty<BlendMode>('blendMode', blendMode))
      ..add(FlagProperty('glow', value: glow, ifTrue: 'glow'))
      ..add(DoubleProperty('opacity', opacity))
      ..add(DoubleProperty('rimLight', rimLight));
  }
}
