import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../blob_math.dart';
import '../blob_noise_type.dart';

T _pick<T>(T a, T b, double t) => t < 0.5 ? a : b;
double _lerp(double a, double b, double t) => lerpDouble(a, b, t)!;

/// Specifies how the blob's radius is determined: a fixed pixel radius or dynamic fitting.
@immutable
abstract final class BlobSize {
  const BlobSize();

  /// A fixed logical pixel radius.
  const factory BlobSize.fixed(double radius) = _BlobSizeFixed;

  /// A dynamic radius that scales proportionally to the parent container bounds.
  const factory BlobSize.fit({double factor}) = _BlobSizeFit;

  /// Resolves the actual radius in logical pixels given the container's layout [containerSize].
  double resolve(Size containerSize);
}

final class _BlobSizeFixed extends BlobSize {
  final double radius;

  const _BlobSizeFixed(this.radius)
      : assert(radius > 0.0, "BlobSize.fixed: 'radius' must be > 0.");

  @override
  double resolve(Size containerSize) => radius;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _BlobSizeFixed && other.radius == radius;

  @override
  int get hashCode => radius.hashCode;

  @override
  String toString() => 'BlobSize.fixed($radius)';
}

final class _BlobSizeFit extends BlobSize {
  final double factor;

  const _BlobSizeFit({this.factor = 0.85})
      : assert(factor > 0.0 && factor <= 2.0,
            "BlobSize.fit: 'factor' must be in (0, 2].");

  @override
  double resolve(Size containerSize) {
    final double shortestSide =
        math.min(containerSize.width, containerSize.height);
    return (shortestSide / 2.0) * factor;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is _BlobSizeFit && other.factor == factor;

  @override
  int get hashCode => factor.hashCode;

  @override
  String toString() => 'BlobSize.fit(factor: $factor)';
}

/// 3D orientation angles of the blob in radians.
@immutable
class BlobRotation with Diagnosticable {
  /// Tilt around the horizontal X-axis in radians.
  final double x;

  /// Turn around the vertical Y-axis in radians.
  final double y;

  /// Creates a rotation value.
  const BlobRotation({this.x = 0.0, this.y = 0.0});

  /// No rotation.
  static const BlobRotation zero = BlobRotation();

  /// Creates a copy with the given angles replaced.
  BlobRotation copyWith({double? x, double? y}) =>
      BlobRotation(x: x ?? this.x, y: y ?? this.y);

  /// Linearly interpolates between two rotations.
  static BlobRotation lerp(BlobRotation a, BlobRotation b, double t) =>
      BlobRotation(
        x: lerpDouble(a.x, b.x, t)!,
        y: lerpDouble(a.y, b.y, t)!,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BlobRotation && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DoubleProperty('x', x))
      ..add(DoubleProperty('y', y));
  }

  @override
  String toString({DiagnosticLevel minLevel = DiagnosticLevel.info}) =>
      'BlobRotation(x: $x, y: $y)';
}

/// The deformation algorithm that sculpts the particle sphere.
@immutable
class BlobNoise {
  /// The underlying algorithm.
  final BlobNoiseType type;

  /// The user function for [BlobNoiseType.custom], otherwise `null`.
  final BlobCustomNoiseFunction? function;

  const BlobNoise._(this.type) : function = null;

  /// A user-defined deformation. Return a radial multiplier around `1.0`.
  const BlobNoise.custom(BlobCustomNoiseFunction this.function)
      : type = BlobNoiseType.custom;

  /// Creates the noise for [type]; [function] is required for custom noise.
  factory BlobNoise.fromType(
    BlobNoiseType type, [
    BlobCustomNoiseFunction? function,
  ]) {
    if (type == BlobNoiseType.custom && function != null) {
      return BlobNoise.custom(function);
    }
    return values.firstWhere((n) => n.type == type, orElse: () => harmonic);
  }

  /// Smooth, organic sine waves (default).
  static const BlobNoise harmonic = BlobNoise._(BlobNoiseType.harmonic);

  /// Sharp, crystalline spikes.
  static const BlobNoise spiky = BlobNoise._(BlobNoiseType.spiky);

  /// Layered multi-octave detail.
  static const BlobNoise fractal = BlobNoise._(BlobNoiseType.fractal);

  /// Bubbly cell-like structure.
  static const BlobNoise cellular = BlobNoise._(BlobNoiseType.cellular);

  /// Twisting swirl around the vertical axis.
  static const BlobNoise vortex = BlobNoise._(BlobNoiseType.vortex);

  /// Lobed, symmetric spherical harmonics.
  static const BlobNoise sphericalHarmonics =
      BlobNoise._(BlobNoiseType.sphericalHarmonics);

  /// Natural, non-repeating simplex noise.
  static const BlobNoise simplex = BlobNoise._(BlobNoiseType.simplex);

  /// A flat, tilted ocean-like surface.
  static const BlobNoise wave = BlobNoise._(BlobNoiseType.wave);

  /// All built-in algorithms.
  static const List<BlobNoise> values = [
    harmonic,
    spiky,
    fractal,
    cellular,
    vortex,
    sphericalHarmonics,
    simplex,
    wave,
  ];

  @override
  bool operator ==(Object other) =>
      other is BlobNoise && other.type == type && other.function == function;

  @override
  int get hashCode => Object.hash(type, function);

  @override
  String toString() => 'BlobNoise.${type.name}';
}

/// Geometry of the blob: particle count, size, dimensions, deformation algorithm, and placement.
@immutable
class BlobShape with Diagnosticable {
  final BlobSize _size;
  final int _particleCount;
  final double _particleSize;

  /// Deformation algorithm. Default: [BlobNoise.harmonic].
  final BlobNoise noise;

  final double _noiseFrequency;
  final double _perspectiveCueing;

  /// Perspective camera distance; smaller values exaggerate depth. Default: 2.0.
  final double cameraDistance;

  /// Position of the blob inside its bounding box. Default: center.
  final Alignment alignment;

  /// Pixel offset of the blob center. Default: [Offset.zero].
  final Offset offset;

  final BlobRotation _initialRotation;

  // ── Legacy storage fields for const backward compatibility ─────────────────
  final double? _legacyRadius;
  final bool? _legacyFitParent;
  final double? _legacyFitFactor;
  final int? _legacyParticles;
  final double? _legacyPointSize;
  final double? _legacyFrequency;
  final double? _legacyDepth;
  final double? _legacyRotationX;
  final double? _legacyRotationY;

  /// Sizing strategy: fixed logical pixels or fitting to the parent box.
  BlobSize get size {
    if (_legacyFitParent == true) {
      return BlobSize.fit(factor: _legacyFitFactor ?? 0.85);
    }
    if (_legacyRadius != null || _legacyFitParent == false) {
      return BlobSize.fixed(_legacyRadius ?? 150.0);
    }
    return _size;
  }

  /// Number of particles. Default: 5000.
  int get particleCount => _legacyParticles ?? _particleCount;

  /// Diameter of each particle in logical pixels. Default: 2.0.
  double get particleSize => _legacyPointSize ?? _particleSize;

  /// Density of the noise ripples. Default: 1.0.
  double get noiseFrequency => _legacyFrequency ?? _noiseFrequency;

  /// Perspective depth cueing factor in `[0, 1]`. Default: 0.4.
  ///
  /// Controls the intensity of 3D perspective shading and distance scaling of particles.
  /// `0.0` renders a flat 2D projection, while `1.0` maximally exaggerates depth.
  ///
  /// **Performance Dependency**: This visual effect is calculated in shaders only when
  /// [BlobPerformance.depthCueing] is enabled (`true`). If [BlobPerformance.depthCueing]
  /// is `false` (such as in `BlobPerformance.battery`), depth calculations are completely
  /// bypassed on the GPU for maximum efficiency, and this property has no visible effect.
  double get depthCueing => _legacyDepth ?? _perspectiveCueing;

  /// Deprecated alias for [depthCueing].
  @Deprecated('Use depthCueing instead. Will be removed in 2.0.')
  double get perspectiveCueing => depthCueing;

  /// Deprecated alias for [depthCueing].
  @Deprecated('Use depthCueing instead. Will be removed in 2.0.')
  double get depth => depthCueing;

  /// Initial orientation angles around X and Y axes.
  BlobRotation get initialRotation {
    if (_legacyRotationX != null || _legacyRotationY != null) {
      return BlobRotation(
        x: _legacyRotationX ?? _initialRotation.x,
        y: _legacyRotationY ?? _initialRotation.y,
      );
    }
    return _initialRotation;
  }

  // ── Backward Compatibility Getters ──────────────────────────────────────────

  /// Deprecated alias for [particleCount].
  @Deprecated('Use particleCount instead. Will be removed in 2.0.')
  int get particles => particleCount;

  /// Deprecated alias for the fixed radius, or fallback when fitting.
  @Deprecated('Use size instead. Will be removed in 2.0.')
  double get radius =>
      _legacyRadius ??
      (size is _BlobSizeFixed ? (size as _BlobSizeFixed).radius : 150.0);

  /// Deprecated alias indicating whether size is [BlobSize.fit].
  @Deprecated('Use size instead. Will be removed in 2.0.')
  bool get fitParent => _legacyFitParent ?? (size is _BlobSizeFit);

  /// Deprecated alias for the fit factor.
  @Deprecated('Use size instead. Will be removed in 2.0.')
  double get fitFactor =>
      _legacyFitFactor ??
      (size is _BlobSizeFit ? (size as _BlobSizeFit).factor : 0.85);

  /// Deprecated alias for [particleSize].
  @Deprecated('Use particleSize instead. Will be removed in 2.0.')
  double get pointSize => particleSize;

  /// Deprecated alias for [noiseFrequency].
  @Deprecated('Use noiseFrequency instead. Will be removed in 2.0.')
  double get frequency => noiseFrequency;

  /// Deprecated alias for [initialRotation.x].
  @Deprecated('Use initialRotation.x instead. Will be removed in 2.0.')
  double get rotationX => initialRotation.x;

  /// Deprecated alias for [initialRotation.y].
  @Deprecated('Use initialRotation.y instead. Will be removed in 2.0.')
  double get rotationY => initialRotation.y;

  /// Creates a shape.
  const BlobShape({
    BlobSize size = const BlobSize.fixed(150.0),
    int particleCount = 5000,
    double particleSize = 2.0,
    this.noise = BlobNoise.harmonic,
    double noiseFrequency = 1.0,
    double depthCueing = 0.4,
    this.cameraDistance = 2.0,
    this.alignment = Alignment.center,
    this.offset = Offset.zero,
    BlobRotation initialRotation = BlobRotation.zero,
    // Deprecated legacy aliases:
    @Deprecated('Use particleCount instead.') int? particles,
    @Deprecated('Use size: BlobSize.fixed(radius) instead.') double? radius,
    @Deprecated('Use size: BlobSize.fit() instead.') bool? fitParent,
    @Deprecated('Use size: BlobSize.fit(factor: ...) instead.')
    double? fitFactor,
    @Deprecated('Use particleSize instead.') double? pointSize,
    @Deprecated('Use noiseFrequency instead.') double? frequency,
    @Deprecated('Use depthCueing instead.') double? perspectiveCueing,
    @Deprecated('Use depthCueing instead.') double? depth,
    @Deprecated('Use initialRotation instead.') double? rotationX,
    @Deprecated('Use initialRotation instead.') double? rotationY,
  })  : _size = size,
        _particleCount = particleCount,
        _particleSize = particleSize,
        _noiseFrequency = noiseFrequency,
        _perspectiveCueing = depthCueing,
        _initialRotation = initialRotation,
        _legacyRadius = radius,
        _legacyFitParent = fitParent,
        _legacyFitFactor = fitFactor,
        _legacyParticles = particles,
        _legacyPointSize = pointSize,
        _legacyFrequency = frequency,
        _legacyDepth = depth ?? perspectiveCueing,
        _legacyRotationX = rotationX,
        _legacyRotationY = rotationY,
        assert((particles ?? particleCount) > 0,
            "BlobShape: 'particleCount' must be > 0."),
        assert(radius == null || radius > 0.0,
            "BlobShape: 'radius' must be > 0."),
        assert(fitFactor == null || (fitFactor > 0.0 && fitFactor <= 2.0),
            "BlobShape: 'fitFactor' must be in (0, 2]."),
        assert((pointSize ?? particleSize) > 0.0,
            "BlobShape: 'particleSize' must be > 0."),
        assert((frequency ?? noiseFrequency) >= 0.0 &&
                (frequency ?? noiseFrequency) <= 10.0,
            "BlobShape: 'noiseFrequency' must be in [0.0, 10.0]."),
        assert(
            (depth ?? perspectiveCueing ?? depthCueing) >= 0.0 &&
                (depth ?? perspectiveCueing ?? depthCueing) <= 1.0,
            "BlobShape: 'depthCueing' must be in [0, 1]."),
        assert(
            cameraDistance > 0.0, "BlobShape: 'cameraDistance' must be > 0.");

  /// A shape that dynamically fits its container bounds.
  const BlobShape.fill({
    double fitFactor = 0.85,
    int particleCount = 5000,
    double particleSize = 2.0,
    BlobNoise noise = BlobNoise.harmonic,
    @Deprecated('Use particleCount instead. Will be removed in 2.0.')
    int? particles,
    @Deprecated('Use particleSize instead. Will be removed in 2.0.')
    double? pointSize,
  }) : this(
          fitParent: true,
          fitFactor: fitFactor,
          particleCount: particles ?? particleCount,
          particleSize: pointSize ?? particleSize,
          noise: noise,
        );

  /// Creates a copy with the given fields replaced.
  BlobShape copyWith({
    BlobSize? size,
    int? particleCount,
    double? particleSize,
    BlobNoise? noise,
    double? noiseFrequency,
    double? depthCueing,
    double? cameraDistance,
    Alignment? alignment,
    Offset? offset,
    BlobRotation? initialRotation,
    // Legacy overrides:
    @Deprecated('Use depthCueing instead.') double? perspectiveCueing,
    int? particles,
    double? radius,
    bool? fitParent,
    double? fitFactor,
    double? pointSize,
    double? frequency,
    double? depth,
    double? rotationX,
    double? rotationY,
  }) {
    BlobSize? effectiveSize = size;
    if (effectiveSize == null) {
      if (fitParent == true) {
        effectiveSize = BlobSize.fit(
            factor: fitFactor ??
                (this.size is _BlobSizeFit
                    ? (this.size as _BlobSizeFit).factor
                    : 0.85));
      } else if (fitParent == false || radius != null) {
        effectiveSize = BlobSize.fixed(radius ?? this.radius);
      } else if (fitFactor != null) {
        effectiveSize = BlobSize.fit(factor: fitFactor);
      }
    }

    BlobRotation? effectiveRotation = initialRotation;
    if (effectiveRotation == null && (rotationX != null || rotationY != null)) {
      effectiveRotation = BlobRotation(
        x: rotationX ?? this.initialRotation.x,
        y: rotationY ?? this.initialRotation.y,
      );
    }

    return BlobShape(
      size: effectiveSize ?? this.size,
      particleCount: particleCount ?? particles ?? this.particleCount,
      particleSize: particleSize ?? pointSize ?? this.particleSize,
      noise: noise ?? this.noise,
      noiseFrequency: noiseFrequency ?? frequency ?? this.noiseFrequency,
      depthCueing:
          depthCueing ?? depth ?? perspectiveCueing ?? this.depthCueing,
      cameraDistance: cameraDistance ?? this.cameraDistance,
      alignment: alignment ?? this.alignment,
      offset: offset ?? this.offset,
      initialRotation: effectiveRotation ?? this.initialRotation,
      particles: particles ?? _legacyParticles,
      radius: radius ?? _legacyRadius,
      fitParent: fitParent ?? _legacyFitParent,
      fitFactor: fitFactor ?? _legacyFitFactor,
      pointSize: pointSize ?? _legacyPointSize,
      frequency: frequency ?? _legacyFrequency,
      depth: depth ?? _legacyDepth,
      rotationX: rotationX ?? _legacyRotationX,
      rotationY: rotationY ?? _legacyRotationY,
    );
  }

  /// Interpolates between two shapes.
  static BlobShape lerp(BlobShape a, BlobShape b, double t) {
    if (identical(a, b)) return a;

    final BlobSize lerpedSize;
    if (a.size is _BlobSizeFixed && b.size is _BlobSizeFixed) {
      lerpedSize = BlobSize.fixed(
        _lerp((a.size as _BlobSizeFixed).radius,
            (b.size as _BlobSizeFixed).radius, t),
      );
    } else if (a.size is _BlobSizeFit && b.size is _BlobSizeFit) {
      lerpedSize = BlobSize.fit(
        factor: _lerp((a.size as _BlobSizeFit).factor,
            (b.size as _BlobSizeFit).factor, t),
      );
    } else {
      lerpedSize = _pick(a.size, b.size, t);
    }

    return BlobShape(
      size: lerpedSize,
      particleCount: _pick(a.particleCount, b.particleCount, t),
      particleSize: _lerp(a.particleSize, b.particleSize, t),
      noise: _pick(a.noise, b.noise, t),
      noiseFrequency: _lerp(a.noiseFrequency, b.noiseFrequency, t),
      perspectiveCueing: _lerp(a.perspectiveCueing, b.perspectiveCueing, t),
      cameraDistance: _lerp(a.cameraDistance, b.cameraDistance, t),
      alignment: Alignment.lerp(a.alignment, b.alignment, t)!,
      offset: Offset.lerp(a.offset, b.offset, t)!,
      initialRotation: BlobRotation.lerp(a.initialRotation, b.initialRotation, t),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BlobShape &&
          other.size == size &&
          other.particleCount == particleCount &&
          other.particleSize == particleSize &&
          other.noise == noise &&
          other.noiseFrequency == noiseFrequency &&
          other.perspectiveCueing == perspectiveCueing &&
          other.cameraDistance == cameraDistance &&
          other.alignment == alignment &&
          other.offset == offset &&
          other.initialRotation == initialRotation;

  @override
  int get hashCode => Object.hash(
        size,
        particleCount,
        particleSize,
        noise,
        noiseFrequency,
        perspectiveCueing,
        cameraDistance,
        alignment,
        offset,
        initialRotation,
      );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<BlobSize>('size', size))
      ..add(IntProperty('particleCount', particleCount))
      ..add(DoubleProperty('particleSize', particleSize))
      ..add(DiagnosticsProperty<BlobNoise>('noise', noise))
      ..add(DoubleProperty('noiseFrequency', noiseFrequency))
      ..add(DoubleProperty('perspectiveCueing', perspectiveCueing))
      ..add(DoubleProperty('cameraDistance', cameraDistance))
      ..add(DiagnosticsProperty<BlobRotation>('initialRotation', initialRotation))
      ..add(IntProperty('particles', particles))
      ..add(DoubleProperty('radius', radius))
      ..add(FlagProperty('fitParent', value: fitParent, ifTrue: 'fitParent'))
      ..add(DoubleProperty('pointSize', pointSize))
      ..add(DoubleProperty('depth', depth));
  }
}
