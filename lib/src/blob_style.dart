import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'blob_math.dart';
import 'blob_noise_type.dart';

T _pick<T>(T a, T b, double t) => t < 0.5 ? a : b;
double _lerp(double a, double b, double t) => lerpDouble(a, b, t)!;

/// How a [BlobFlutter] looks and behaves, organized in five groups.
///
/// Start simple and add detail only where you need it:
///
/// ```dart
/// BlobFlutter()                                    // defaults
/// BlobFlutter(style: BlobStyle.neon)               // a preset
/// BlobFlutter(
///   style: BlobStyle(
///     shape: BlobShape(particles: 4000, noise: BlobNoise.vortex),
///     motion: BlobMotion(speed: 0.6, intensity: 1.2),
///     colors: BlobColors.linear([Colors.cyan, Colors.purple]),
///     interaction: BlobInteraction.full,
///     performance: BlobPerformance.battery,
///   ),
/// )
/// ```
///
/// Every group is immutable, `const`-friendly, comparable with `==`, and has
/// `copyWith` and `lerp`, so a style can be tweaked, stored, or animated with
/// [BlobController.animateTo].
@immutable
class BlobStyle with Diagnosticable {
  /// Geometry: particle count, size, noise algorithm, depth and placement.
  final BlobShape shape;

  /// Animation: speed, deformation intensity, spin and drag inertia.
  final BlobMotion motion;

  /// Gradient, color flow, shimmer, rainbow mode and blending.
  final BlobColors colors;

  /// Which gestures the blob reacts to and how strongly.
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
    shape: BlobShape(pointSize: 1.6, noise: BlobNoise.simplex),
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

  /// Slow, gentle and battery-friendly; suited to decorative backgrounds.
  static const BlobStyle calm = BlobStyle(
    shape: BlobShape(particles: 2500),
    motion: BlobMotion(speed: 0.4, intensity: 0.6, spin: 0.2),
    colors: BlobColors(
      gradient: LinearGradient(colors: [Color(0xFF7B2CBF), Color(0xFF4ECDC4)]),
      flow: 0.5,
    ),
    performance: BlobPerformance(maxFps: 30),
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
  ///
  /// Numbers, offsets, alignments and gradients blend smoothly. Discrete values
  /// (noise, particle count, booleans, [performance]) switch at `t = 0.5`, so
  /// particle buffers are rebuilt only once during an animation.
  static BlobStyle lerp(BlobStyle a, BlobStyle b, double t) {
    // Endpoints are returned as-is: Gradient.lerp would add explicit stops,
    // breaking equality with the original styles.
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

/// The deformation algorithm that sculpts the particle sphere.
///
/// Pick a built-in algorithm (`BlobNoise.harmonic`, `.spiky`, `.vortex`, …)
/// or supply your own math with [BlobNoise.custom].
@immutable
class BlobNoise {
  /// The underlying algorithm.
  final BlobNoiseType type;

  /// The user function for [BlobNoiseType.custom], otherwise `null`.
  final BlobCustomNoiseFunction? function;

  const BlobNoise._(this.type) : function = null;

  /// A user-defined deformation. Return a radial multiplier around `1.0`:
  ///
  /// ```dart
  /// BlobNoise.custom((x, y, z, frequency, time, intensity) =>
  ///     1.0 + 0.3 * intensity * sin(y * 6 * frequency + time));
  /// ```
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

/// Geometry of the blob: how many particles, how big, which deformation.
@immutable
class BlobShape with Diagnosticable {
  /// Number of particles. Default: 5000.
  final int particles;

  /// Radius in logical pixels. Ignored while [fitParent] is on. Default: 150.
  final double radius;

  /// Whether the radius follows the parent size (see [fitFactor]).
  final bool fitParent;

  /// Fraction of half the smaller parent side used when [fitParent] is on.
  final double fitFactor;

  /// Diameter of each particle in logical pixels. Default: 2.
  final double pointSize;

  /// Deformation algorithm. Default: [BlobNoise.harmonic].
  final BlobNoise noise;

  /// Density of the noise ripples. Default: 1.
  final double frequency;

  /// Depth realism in `[0, 1]`: far particles are drawn smaller (following
  /// the camera perspective of [cameraDistance]) and fade into the
  /// background. `1` is physically correct perspective; `0` turns the effect
  /// (and its per-frame depth sort) off. Default: 0.4.
  final double depth;

  /// Perspective camera distance; smaller exaggerates depth. Default: 2.
  final double cameraDistance;

  /// Position of the blob inside its box. Default: center.
  final Alignment alignment;

  /// Extra pixel offset of the blob center.
  final Offset offset;

  /// Initial tilt around the horizontal axis, in radians.
  final double rotationX;

  /// Initial turn around the vertical axis, in radians.
  final double rotationY;

  /// Creates a shape.
  const BlobShape({
    this.particles = 5000,
    this.radius = 150.0,
    this.fitParent = false,
    this.fitFactor = 0.85,
    this.pointSize = 2.0,
    this.noise = BlobNoise.harmonic,
    this.frequency = 1.0,
    this.depth = 0.4,
    this.cameraDistance = 2.0,
    this.alignment = Alignment.center,
    this.offset = Offset.zero,
    this.rotationX = 0.0,
    this.rotationY = 0.0,
  })  : assert(particles > 0, "BlobShape: 'particles' must be > 0."),
        assert(radius > 0.0, "BlobShape: 'radius' must be > 0."),
        assert(fitFactor > 0.0 && fitFactor <= 2.0,
            "BlobShape: 'fitFactor' must be in (0, 2]."),
        assert(pointSize > 0.0, "BlobShape: 'pointSize' must be > 0."),
        assert(frequency >= 0.0, "BlobShape: 'frequency' must be >= 0."),
        assert(depth >= 0.0 && depth <= 1.0,
            "BlobShape: 'depth' must be in [0, 1]."),
        assert(
            cameraDistance > 0.0, "BlobShape: 'cameraDistance' must be > 0.");

  /// A shape that fills its parent, keeping [fitFactor] of the space.
  const BlobShape.fill({
    double fitFactor = 0.85,
    int particles = 5000,
    double pointSize = 2.0,
    BlobNoise noise = BlobNoise.harmonic,
  }) : this(
          fitParent: true,
          fitFactor: fitFactor,
          particles: particles,
          pointSize: pointSize,
          noise: noise,
        );

  /// Creates a copy with the given fields replaced.
  BlobShape copyWith({
    int? particles,
    double? radius,
    bool? fitParent,
    double? fitFactor,
    double? pointSize,
    BlobNoise? noise,
    double? frequency,
    double? depth,
    double? cameraDistance,
    Alignment? alignment,
    Offset? offset,
    double? rotationX,
    double? rotationY,
  }) {
    return BlobShape(
      particles: particles ?? this.particles,
      radius: radius ?? this.radius,
      fitParent: fitParent ?? this.fitParent,
      fitFactor: fitFactor ?? this.fitFactor,
      pointSize: pointSize ?? this.pointSize,
      noise: noise ?? this.noise,
      frequency: frequency ?? this.frequency,
      depth: depth ?? this.depth,
      cameraDistance: cameraDistance ?? this.cameraDistance,
      alignment: alignment ?? this.alignment,
      offset: offset ?? this.offset,
      rotationX: rotationX ?? this.rotationX,
      rotationY: rotationY ?? this.rotationY,
    );
  }

  /// Interpolates between two shapes ([particles], [noise], [fitParent]
  /// switch at `t = 0.5`).
  static BlobShape lerp(BlobShape a, BlobShape b, double t) {
    if (identical(a, b)) return a;
    return BlobShape(
      particles: _pick(a.particles, b.particles, t),
      radius: _lerp(a.radius, b.radius, t),
      fitParent: _pick(a.fitParent, b.fitParent, t),
      fitFactor: _lerp(a.fitFactor, b.fitFactor, t),
      pointSize: _lerp(a.pointSize, b.pointSize, t),
      noise: _pick(a.noise, b.noise, t),
      frequency: _lerp(a.frequency, b.frequency, t),
      depth: _lerp(a.depth, b.depth, t),
      cameraDistance: _lerp(a.cameraDistance, b.cameraDistance, t),
      alignment: Alignment.lerp(a.alignment, b.alignment, t)!,
      offset: Offset.lerp(a.offset, b.offset, t)!,
      rotationX: _lerp(a.rotationX, b.rotationX, t),
      rotationY: _lerp(a.rotationY, b.rotationY, t),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BlobShape &&
          other.particles == particles &&
          other.radius == radius &&
          other.fitParent == fitParent &&
          other.fitFactor == fitFactor &&
          other.pointSize == pointSize &&
          other.noise == noise &&
          other.frequency == frequency &&
          other.depth == depth &&
          other.cameraDistance == cameraDistance &&
          other.alignment == alignment &&
          other.offset == offset &&
          other.rotationX == rotationX &&
          other.rotationY == rotationY;

  @override
  int get hashCode => Object.hash(
        particles,
        radius,
        fitParent,
        fitFactor,
        pointSize,
        noise,
        frequency,
        depth,
        cameraDistance,
        alignment,
        offset,
        rotationX,
        rotationY,
      );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    const d = BlobShape();
    properties
      ..add(IntProperty('particles', particles, defaultValue: d.particles))
      ..add(DoubleProperty('radius', radius, defaultValue: d.radius))
      ..add(FlagProperty('fitParent', value: fitParent, ifTrue: 'fitParent'))
      ..add(DoubleProperty('pointSize', pointSize, defaultValue: d.pointSize))
      ..add(
          DiagnosticsProperty<BlobNoise>('noise', noise, defaultValue: d.noise))
      ..add(DoubleProperty('depth', depth, defaultValue: d.depth));
  }
}

/// How the blob moves over time.
@immutable
class BlobMotion with Diagnosticable {
  /// Playback speed of deformation, spin and color flow. `0` freezes the blob
  /// (and lets it stop rendering while idle). Default: 1.
  final double speed;

  /// How strongly the surface deforms. `0` is a perfect sphere. Default: 1.
  final double intensity;

  /// Continuous turn around the vertical axis (ignored by [BlobNoise.wave]).
  /// Default: 0.5.
  final double spin;

  /// How long drag rotation keeps going after release, in `[0, 1]`
  /// (`1` never stops). Default: 0.92.
  final double inertia;

  /// Creates a motion description.
  const BlobMotion({
    this.speed = 1.0,
    this.intensity = 1.0,
    this.spin = 0.5,
    this.inertia = 0.92,
  })  : assert(speed >= 0.0, "BlobMotion: 'speed' must be >= 0."),
        assert(intensity >= 0.0, "BlobMotion: 'intensity' must be >= 0."),
        assert(inertia >= 0.0 && inertia <= 1.0,
            "BlobMotion: 'inertia' must be in [0, 1].");

  /// A motionless blob; rendering stops once nothing changes.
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
      speed: _lerp(a.speed, b.speed, t),
      intensity: _lerp(a.intensity, b.intensity, t),
      spin: _lerp(a.spin, b.spin, t),
      inertia: _lerp(a.inertia, b.inertia, t),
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

/// Coloring of the particles.
@immutable
class BlobColors with Diagnosticable {
  /// The gradient used when none is specified.
  static const Gradient defaultGradient = LinearGradient(
    colors: [Colors.blueAccent, Colors.purpleAccent],
  );

  /// Linear, radial or sweep gradient with up to 8 colors, wrapped around the
  /// 3D surface.
  final Gradient gradient;

  /// Speed at which colors flow over the surface. `0` keeps them static.
  /// Default: 1.
  final double flow;

  /// Strength of the liquid shimmer on the gradient. Default: 1.
  final double shimmer;

  /// Whether colors cycle through the rainbow instead of [gradient].
  final bool isRainbow;

  /// Canvas blend mode; [BlendMode.plus] or [BlendMode.screen] give a neon glow.
  final BlendMode blendMode;

  /// Creates a color description.
  const BlobColors({
    this.gradient = defaultGradient,
    this.flow = 1.0,
    this.shimmer = 1.0,
    this.isRainbow = false,
    this.blendMode = BlendMode.srcOver,
  })  : assert(flow >= 0.0, "BlobColors: 'flow' must be >= 0."),
        assert(shimmer >= 0.0, "BlobColors: 'shimmer' must be >= 0.");

  /// A diagonal linear gradient through [colors].
  BlobColors.linear(
    List<Color> colors, {
    Alignment begin = Alignment.topLeft,
    Alignment end = Alignment.bottomRight,
    double flow = 1.0,
    double shimmer = 1.0,
    BlendMode blendMode = BlendMode.srcOver,
  }) : this(
          gradient: LinearGradient(colors: colors, begin: begin, end: end),
          flow: flow,
          shimmer: shimmer,
          blendMode: blendMode,
        );

  /// A radial gradient through [colors], from the center outwards.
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

  /// A single flat color.
  BlobColors.solid(Color color, {BlendMode blendMode = BlendMode.srcOver})
      : this(
          gradient: LinearGradient(colors: [color, color]),
          flow: 0.0,
          shimmer: 0.0,
          blendMode: blendMode,
        );

  /// Colors cycling through the rainbow.
  const BlobColors.rainbow({BlendMode blendMode = BlendMode.srcOver})
      : this(isRainbow: true, blendMode: blendMode);

  /// Creates a copy with the given fields replaced.
  BlobColors copyWith({
    Gradient? gradient,
    double? flow,
    double? shimmer,
    bool? isRainbow,
    BlendMode? blendMode,
  }) {
    return BlobColors(
      gradient: gradient ?? this.gradient,
      flow: flow ?? this.flow,
      shimmer: shimmer ?? this.shimmer,
      isRainbow: isRainbow ?? this.isRainbow,
      blendMode: blendMode ?? this.blendMode,
    );
  }

  /// Interpolates between two color descriptions (gradients cross-fade).
  static BlobColors lerp(BlobColors a, BlobColors b, double t) {
    if (identical(a, b)) return a;
    return BlobColors(
      gradient: Gradient.lerp(a.gradient, b.gradient, t) ?? b.gradient,
      flow: _lerp(a.flow, b.flow, t),
      shimmer: _lerp(a.shimmer, b.shimmer, t),
      isRainbow: _pick(a.isRainbow, b.isRainbow, t),
      blendMode: _pick(a.blendMode, b.blendMode, t),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BlobColors &&
          other.gradient == gradient &&
          other.flow == flow &&
          other.shimmer == shimmer &&
          other.isRainbow == isRainbow &&
          other.blendMode == blendMode;

  @override
  int get hashCode =>
      Object.hash(gradient, flow, shimmer, isRainbow, blendMode);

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

/// Which gestures the blob reacts to.
///
/// Use a preset — [none], [touch] (default) or [full] — or pick exactly what
/// you need:
///
/// ```dart
/// BlobInteraction(rotate: true, hover: true, strength: 0.8)
/// ```
@immutable
class BlobInteraction with Diagnosticable {
  /// Whether the blob reacts to pointers at all. When `false`, touches pass
  /// through to widgets below (ideal for backgrounds).
  final bool enabled;

  /// Dragging rotates the blob.
  final bool rotate;

  /// Two-finger pinch zooms the blob between [minZoom] and [maxZoom].
  final bool zoom;

  /// Hovering the mouse pushes particles away from the cursor.
  final bool hover;

  /// Hovering the mouse tilts the blob towards the cursor.
  final bool tilt;

  /// How far touched particles are pushed. `0` disables the push. Default: 0.4.
  final double strength;

  /// Size of the touched area relative to the blob radius. Default: 0.3.
  final double reach;

  /// Smallest pinch zoom.
  final double minZoom;

  /// Largest pinch zoom.
  final double maxZoom;

  /// Creates an interaction description.
  const BlobInteraction({
    this.enabled = true,
    this.rotate = false,
    this.zoom = false,
    this.hover = false,
    this.tilt = false,
    this.strength = 0.4,
    this.reach = 0.3,
    this.minZoom = 0.1,
    this.maxZoom = 10.0,
  })  : assert(strength >= 0.0, "BlobInteraction: 'strength' must be >= 0."),
        assert(reach >= 0.0, "BlobInteraction: 'reach' must be >= 0."),
        assert(minZoom > 0.0 && minZoom <= maxZoom,
            "BlobInteraction: 'minZoom' must be > 0 and <= 'maxZoom'.");

  /// Ignores all pointers; touches pass through to widgets below.
  static const BlobInteraction none = BlobInteraction(enabled: false);

  /// Tapping pushes particles away (default).
  static const BlobInteraction touch = BlobInteraction();

  /// Tap push, drag rotation, pinch zoom and mouse hover.
  static const BlobInteraction full =
      BlobInteraction(rotate: true, zoom: true, hover: true);

  /// Creates a copy with the given fields replaced.
  BlobInteraction copyWith({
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
    return BlobInteraction(
      enabled: enabled ?? this.enabled,
      rotate: rotate ?? this.rotate,
      zoom: zoom ?? this.zoom,
      hover: hover ?? this.hover,
      tilt: tilt ?? this.tilt,
      strength: strength ?? this.strength,
      reach: reach ?? this.reach,
      minZoom: minZoom ?? this.minZoom,
      maxZoom: maxZoom ?? this.maxZoom,
    );
  }

  /// Interpolates between two interaction descriptions.
  static BlobInteraction lerp(BlobInteraction a, BlobInteraction b, double t) {
    if (identical(a, b)) return a;
    return BlobInteraction(
      enabled: _pick(a.enabled, b.enabled, t),
      rotate: _pick(a.rotate, b.rotate, t),
      zoom: _pick(a.zoom, b.zoom, t),
      hover: _pick(a.hover, b.hover, t),
      tilt: _pick(a.tilt, b.tilt, t),
      strength: _lerp(a.strength, b.strength, t),
      reach: _lerp(a.reach, b.reach, t),
      minZoom: _lerp(a.minZoom, b.minZoom, t),
      maxZoom: _lerp(a.maxZoom, b.maxZoom, t),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BlobInteraction &&
          other.enabled == enabled &&
          other.rotate == rotate &&
          other.zoom == zoom &&
          other.hover == hover &&
          other.tilt == tilt &&
          other.strength == strength &&
          other.reach == reach &&
          other.minZoom == minZoom &&
          other.maxZoom == maxZoom;

  @override
  int get hashCode => Object.hash(
      enabled, rotate, zoom, hover, tilt, strength, reach, minZoom, maxZoom);

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(FlagProperty('enabled', value: enabled, ifFalse: 'disabled'))
      ..add(FlagProperty('rotate', value: rotate, ifTrue: 'rotate'))
      ..add(FlagProperty('zoom', value: zoom, ifTrue: 'zoom'))
      ..add(FlagProperty('hover', value: hover, ifTrue: 'hover'))
      ..add(FlagProperty('tilt', value: tilt, ifTrue: 'tilt'))
      ..add(DoubleProperty('strength', strength))
      ..add(DoubleProperty('reach', reach));
  }
}

/// Frame-rate and fidelity trade-offs.
///
/// Pick a preset — [balanced] (default), [battery], [quality] or [auto] — or
/// tune individual limits:
///
/// ```dart
/// BlobPerformance(maxFps: 45, maxParticles: 3000)
/// ```
@immutable
class BlobPerformance with Diagnosticable {
  /// Maximum frames computed per second, or `null` to follow the display.
  final int? maxFps;

  /// Upper limit on particles on every platform, or `null` for no limit.
  final int? maxParticles;

  /// Whether each frame refreshes the noise of only half of the particles,
  /// alternating halves. Every particle is still rotated and projected each
  /// frame, so the shape stays intact while CPU work drops sharply.
  final bool interleave;

  /// Whether far particles may be drawn smaller and dimmer (see
  /// [BlobShape.depth]).
  /// Turning it off saves one sorting pass per frame.
  final bool depthEffects;

  /// Particle limit on Flutter Web (single-threaded), or `null` for none.
  final int? webMaxParticles;

  /// Whether [interleave] is always on for Flutter Web.
  final bool webInterleave;

  /// Whether the blob measures its own frame cost and steps down (interleave,
  /// then 30 fps) when a device cannot keep up.
  final bool adaptive;

  /// Creates a performance description.
  const BlobPerformance({
    this.maxFps,
    this.maxParticles,
    this.interleave = false,
    this.depthEffects = true,
    this.webMaxParticles = 3000,
    this.webInterleave = true,
    this.adaptive = false,
  })  : assert(maxFps == null || maxFps > 0,
            "BlobPerformance: 'maxFps' must be positive or null."),
        assert(maxParticles == null || maxParticles > 0,
            "BlobPerformance: 'maxParticles' must be positive or null."),
        assert(webMaxParticles == null || webMaxParticles > 0,
            "BlobPerformance: 'webMaxParticles' must be positive or null.");

  /// Full frame rate and detail; web capped at 3000 particles (default).
  static const BlobPerformance balanced = BlobPerformance();

  /// 30 fps, at most 2500 particles, interleaved, no depth effects.
  static const BlobPerformance battery = BlobPerformance(
    maxFps: 30,
    maxParticles: 2500,
    interleave: true,
    depthEffects: false,
  );

  /// Highest fidelity, including on the web (up to 6000 particles).
  static const BlobPerformance quality = BlobPerformance(
    webMaxParticles: 6000,
    webInterleave: false,
  );

  /// Like [balanced], but steps down automatically on slow devices.
  static const BlobPerformance auto = BlobPerformance(adaptive: true);

  /// Creates a copy with the given fields replaced. `null` keeps a value; use
  /// the constructor to clear [maxFps], [maxParticles] or [webMaxParticles].
  BlobPerformance copyWith({
    int? maxFps,
    int? maxParticles,
    bool? interleave,
    bool? depthEffects,
    int? webMaxParticles,
    bool? webInterleave,
    bool? adaptive,
  }) {
    return BlobPerformance(
      maxFps: maxFps ?? this.maxFps,
      maxParticles: maxParticles ?? this.maxParticles,
      interleave: interleave ?? this.interleave,
      depthEffects: depthEffects ?? this.depthEffects,
      webMaxParticles: webMaxParticles ?? this.webMaxParticles,
      webInterleave: webInterleave ?? this.webInterleave,
      adaptive: adaptive ?? this.adaptive,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BlobPerformance &&
          other.maxFps == maxFps &&
          other.maxParticles == maxParticles &&
          other.interleave == interleave &&
          other.depthEffects == depthEffects &&
          other.webMaxParticles == webMaxParticles &&
          other.webInterleave == webInterleave &&
          other.adaptive == adaptive;

  @override
  int get hashCode => Object.hash(maxFps, maxParticles, interleave,
      depthEffects, webMaxParticles, webInterleave, adaptive);

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(IntProperty('maxFps', maxFps, ifNull: 'display rate'))
      ..add(IntProperty('maxParticles', maxParticles, ifNull: 'unlimited'))
      ..add(FlagProperty('interleave', value: interleave, ifTrue: 'interleave'))
      ..add(FlagProperty('depthEffects',
          value: depthEffects, ifFalse: 'no depth effects'))
      ..add(FlagProperty('adaptive', value: adaptive, ifTrue: 'adaptive'));
  }
}

/// Rendering statistics reported periodically through [BlobFlutter.onStats].
@immutable
class BlobFrameStats {
  /// Frames rendered per second over the last reporting window.
  final double fps;

  /// Average time to compute one frame's particle positions.
  ///
  /// On the background isolate this is the round trip from request to result.
  final Duration averageComputeTime;

  /// Number of particles being simulated.
  final int particleCount;

  /// Whether frames were computed on the background isolate rather than the
  /// UI thread (custom noise and Flutter Web compute on the UI thread).
  final bool isUsingWorker;

  /// How far [BlobPerformance.adaptive] has stepped quality down:
  /// 0 = full, 1 = interleaved frames, 2 = interleaved and capped to 30 fps.
  final int adaptiveLevel;

  /// Creates a statistics snapshot.
  const BlobFrameStats({
    required this.fps,
    required this.averageComputeTime,
    required this.particleCount,
    required this.isUsingWorker,
    this.adaptiveLevel = 0,
  });

  @override
  String toString() => 'BlobFrameStats(fps: ${fps.toStringAsFixed(1)}, '
      'compute: ${(averageComputeTime.inMicroseconds / 1000).toStringAsFixed(2)} ms, '
      'particles: $particleCount, worker: $isUsingWorker'
      '${adaptiveLevel > 0 ? ', adaptive level: $adaptiveLevel' : ''})';
}
