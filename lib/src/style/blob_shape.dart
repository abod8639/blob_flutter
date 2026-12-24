import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../blob_math.dart';
import '../blob_noise_type.dart';

T _pick<T>(T a, T b, double t) => t < 0.5 ? a : b;
double _lerp(double a, double b, double t) => lerpDouble(a, b, t)!;

/// Visual primitive shape used to draw particles on the canvas.
enum BlobParticleShape {
  /// Smooth round points (`StrokeCap.round`, default).
  circle,

  /// Crisp square / pixel points (`StrokeCap.square`).
  square,

  /// Connected line segments joining consecutive particles (`PointMode.lines`).
  lines,
}

/// Base 3D particle geometry topology for [BlobShape].
enum BlobTopology {
  /// Uniform Fibonacci lattice on a 3D sphere (default).
  sphere,

  /// Smooth 3D doughnut / torus surface.
  torus,

  /// Orbital band / Saturn-like particle ring.
  ring,

  /// Six-faced 3D cube distribution.
  cube,

  /// Intertwined double-helix spiral along the vertical axis.
  helix,
}

/// Specifies how the blob's radius is determined: a fixed pixel radius or dynamic fitting.
@immutable
sealed class BlobSize {
  const BlobSize();

  /// A fixed logical pixel radius.
  const factory BlobSize.fixed(double radius) = BlobSizeFixed;

  /// A dynamic radius that scales proportionally to the parent container bounds.
  const factory BlobSize.fit({double factor}) = BlobSizeFit;

  /// Resolves the actual radius in logical pixels given the container's layout [containerSize].
  double resolve(Size containerSize);
}

/// A fixed radius sizing strategy for [BlobShape].
final class BlobSizeFixed extends BlobSize {
  /// The fixed radius in logical pixels.
  final double radius;

  const BlobSizeFixed(this.radius)
      : assert(radius > 0.0, "BlobSize.fixed: 'radius' must be > 0.");

  @override
  double resolve(Size containerSize) => radius;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BlobSizeFixed && other.radius == radius;

  @override
  int get hashCode => radius.hashCode;

  @override
  String toString() => 'BlobSize.fixed($radius)';
}

/// A dynamic container-fitting sizing strategy for [BlobShape].
final class BlobSizeFit extends BlobSize {
  /// Scale factor applied to half of the container's shortest side.
  final double factor;

  const BlobSizeFit({this.factor = 0.85})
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
      identical(this, other) || other is BlobSizeFit && other.factor == factor;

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

  /// Faceted crystalline ridges with low per-particle cost.
  static const BlobNoise crystalline = BlobNoise._(BlobNoiseType.crystalline);

  /// Soft, layered cloud-like spherical surface.
  static const BlobNoise nebula = BlobNoise._(BlobNoiseType.nebula);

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
    crystalline,
    nebula,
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
  final double? _fitFactor;

  /// Sizing strategy: fixed logical pixels or fitting to the parent box.
  BlobSize get size {
    final fitFactor = _fitFactor;
    return fitFactor != null ? BlobSize.fit(factor: fitFactor) : _size;
  }

  /// Number of particles. Default: 5000.
  final int particleCount;

  /// Diameter of each particle in logical pixels. Default: 2.0.
  final double particleSize;

  /// Visual primitive shape used to draw each particle. Default: [BlobParticleShape.circle].
  final BlobParticleShape particleShape;

  /// Deformation algorithm. Default: [BlobNoise.harmonic].
  final BlobNoise noise;

  /// Base 3D particle geometry topology. Default: [BlobTopology.sphere].
  final BlobTopology topology;

  /// Density of the noise ripples. Default: 1.0.
  final double noiseFrequency;

  /// Perspective depth cueing factor in `[0, 1]`. Default: 0.4.
  ///
  /// Controls the intensity of 3D perspective shading and distance scaling of particles.
  /// `0.0` renders a flat 2D projection, while `1.0` maximally exaggerates depth.
  ///
  /// **Performance Dependency**: This visual effect is calculated in shaders only when
  /// [BlobPerformance.depthCueing] is enabled (`true`). If [BlobPerformance.depthCueing]
  /// is `false` (such as in `BlobPerformance.battery`), depth calculations are completely
  /// bypassed on the GPU for maximum efficiency, and this property has no visible effect.
  final double depthCueing;

  /// Perspective camera distance; smaller values exaggerate depth. Default: 2.0.
  final double cameraDistance;

  /// Position of the blob inside its bounding box. Default: center.
  final Alignment alignment;

  /// Pixel offset of the blob center. Default: [Offset.zero].
  final Offset offset;

  /// Initial orientation angles around X and Y axes.
  final BlobRotation initialRotation;

  /// Creates a shape.
  const BlobShape({
    BlobSize size = const BlobSize.fixed(150.0),
    this.particleCount = 5000,
    this.particleSize = 2.0,
    this.particleShape = BlobParticleShape.circle,
    this.topology = BlobTopology.sphere,
    this.noise = BlobNoise.harmonic,
    this.noiseFrequency = 1.0,
    this.depthCueing = 0.4,
    this.cameraDistance = 2.0,
    this.alignment = Alignment.center,
    this.offset = Offset.zero,
    this.initialRotation = BlobRotation.zero,
  })  : _size = size,
        _fitFactor = null,
        assert(particleCount > 0, "BlobShape: 'particleCount' must be > 0."),
        assert(particleSize > 0.0, "BlobShape: 'particleSize' must be > 0."),
        assert(noiseFrequency >= 0.0 && noiseFrequency <= 10.0,
            "BlobShape: 'noiseFrequency' must be in [0.0, 10.0]."),
        assert(depthCueing >= 0.0 && depthCueing <= 1.0,
            "BlobShape: 'depthCueing' must be in [0, 1]."),
        assert(
            cameraDistance > 0.0, "BlobShape: 'cameraDistance' must be > 0.");

  /// A shape that dynamically fits its container bounds.
  const BlobShape.fill({
    double fitFactor = 0.85,
    this.particleCount = 5000,
    this.particleSize = 2.0,
    this.particleShape = BlobParticleShape.circle,
    this.topology = BlobTopology.sphere,
    this.noise = BlobNoise.harmonic,
    this.noiseFrequency = 1.0,
    this.depthCueing = 0.4,
    this.cameraDistance = 2.0,
    this.alignment = Alignment.center,
    this.offset = Offset.zero,
    this.initialRotation = BlobRotation.zero,
  })  : _size = const BlobSize.fit(),
        _fitFactor = fitFactor,
        assert(fitFactor > 0.0 && fitFactor <= 2.0,
            "BlobShape.fill: 'fitFactor' must be in (0, 2]."),
        assert(particleCount > 0, "BlobShape: 'particleCount' must be > 0."),
        assert(particleSize > 0.0, "BlobShape: 'particleSize' must be > 0."),
        assert(noiseFrequency >= 0.0 && noiseFrequency <= 10.0,
            "BlobShape: 'noiseFrequency' must be in [0.0, 10.0]."),
        assert(depthCueing >= 0.0 && depthCueing <= 1.0,
            "BlobShape: 'depthCueing' must be in [0, 1]."),
        assert(
            cameraDistance > 0.0, "BlobShape: 'cameraDistance' must be > 0.");

  /// Creates a copy with the given fields replaced.
  BlobShape copyWith({
    BlobSize? size,
    int? particleCount,
    double? particleSize,
    BlobParticleShape? particleShape,
    BlobTopology? topology,
    BlobNoise? noise,
    double? noiseFrequency,
    double? depthCueing,
    double? cameraDistance,
    Alignment? alignment,
    Offset? offset,
    BlobRotation? initialRotation,
  }) {
    return BlobShape(
      size: size ?? this.size,
      particleCount: particleCount ?? this.particleCount,
      particleSize: particleSize ?? this.particleSize,
      particleShape: particleShape ?? this.particleShape,
      topology: topology ?? this.topology,
      noise: noise ?? this.noise,
      noiseFrequency: noiseFrequency ?? this.noiseFrequency,
      depthCueing: depthCueing ?? this.depthCueing,
      cameraDistance: cameraDistance ?? this.cameraDistance,
      alignment: alignment ?? this.alignment,
      offset: offset ?? this.offset,
      initialRotation: initialRotation ?? this.initialRotation,
    );
  }

  /// Interpolates between two shapes.
  static BlobShape lerp(BlobShape a, BlobShape b, double t) {
    if (identical(a, b)) return a;

    final BlobSize lerpedSize;
    if (a.size is BlobSizeFixed && b.size is BlobSizeFixed) {
      lerpedSize = BlobSize.fixed(
        _lerp((a.size as BlobSizeFixed).radius,
                (b.size as BlobSizeFixed).radius, t)
            .clamp(1e-4, double.infinity),
      );
    } else if (a.size is BlobSizeFit && b.size is BlobSizeFit) {
      lerpedSize = BlobSize.fit(
        factor: _lerp(
                (a.size as BlobSizeFit).factor, (b.size as BlobSizeFit).factor, t)
            .clamp(1e-4, 2.0),
      );
    } else {
      lerpedSize = _pick(a.size, b.size, t);
    }

    return BlobShape(
      size: lerpedSize,
      particleCount: _pick(a.particleCount, b.particleCount, t),
      particleSize:
          _lerp(a.particleSize, b.particleSize, t).clamp(0.1, double.infinity),
      particleShape: _pick(a.particleShape, b.particleShape, t),
      topology: _pick(a.topology, b.topology, t),
      noise: _pick(a.noise, b.noise, t),
      noiseFrequency:
          _lerp(a.noiseFrequency, b.noiseFrequency, t).clamp(0.0, 10.0),
      depthCueing: _lerp(a.depthCueing, b.depthCueing, t).clamp(0.0, 1.0),
      cameraDistance:
          _lerp(a.cameraDistance, b.cameraDistance, t).clamp(0.01, double.infinity),
      alignment: Alignment.lerp(a.alignment, b.alignment, t)!,
      offset: Offset.lerp(a.offset, b.offset, t)!,
      initialRotation:
          BlobRotation.lerp(a.initialRotation, b.initialRotation, t),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BlobShape &&
          other.size == size &&
          other.particleCount == particleCount &&
          other.particleSize == particleSize &&
          other.particleShape == particleShape &&
          other.topology == topology &&
          other.noise == noise &&
          other.noiseFrequency == noiseFrequency &&
          other.depthCueing == depthCueing &&
          other.cameraDistance == cameraDistance &&
          other.alignment == alignment &&
          other.offset == offset &&
          other.initialRotation == initialRotation;

  @override
  int get hashCode => Object.hash(
        size,
        particleCount,
        particleSize,
        particleShape,
        topology,
        noise,
        noiseFrequency,
        depthCueing,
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
      ..add(EnumProperty<BlobParticleShape>('particleShape', particleShape))
      ..add(EnumProperty<BlobTopology>('topology', topology))
      ..add(DiagnosticsProperty<BlobNoise>('noise', noise))
      ..add(DoubleProperty('noiseFrequency', noiseFrequency))
      ..add(DoubleProperty('depthCueing', depthCueing))
      ..add(DoubleProperty('cameraDistance', cameraDistance))
      ..add(DiagnosticsProperty<BlobRotation>(
          'initialRotation', initialRotation));
  }
}
