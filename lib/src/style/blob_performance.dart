import 'package:flutter/foundation.dart';

/// Platform-specific overrides applied on Flutter Web.
///
/// Specify only the properties that differ on Flutter Web (such as particle cap
/// or temporal interleaving).
@immutable
class BlobPerformanceOverride with Diagnosticable {
  /// Maximum frames computed per second on Web (`> 0`, strictly positive), or `null` to inherit.
  final int? maxFrameRate;

  /// Whether temporal interleaving is enabled on Web, or null to inherit.
  final bool? temporalInterleaving;

  /// Whether depth sorting and perspective cueing are allowed on Web, or null to inherit.
  final bool? allowDepthCueing;

  /// Whether adaptive scaling is enabled on Web, or null to inherit.
  final bool? adaptive;

  /// Maximum particles allowed on Web (`> 0`, strictly positive), or `null` to inherit.
  final int? maxParticles;

  const BlobPerformanceOverride({
    this.maxFrameRate,
    this.temporalInterleaving,
    this.allowDepthCueing,
    this.adaptive,
    this.maxParticles,
  })  : assert(maxFrameRate == null || maxFrameRate > 0,
            "BlobPerformanceOverride: 'maxFrameRate' must be positive or null."),
        assert(maxParticles == null || maxParticles > 0,
            "BlobPerformanceOverride: 'maxParticles' must be positive or null.");

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BlobPerformanceOverride &&
          other.maxFrameRate == maxFrameRate &&
          other.temporalInterleaving == temporalInterleaving &&
          other.allowDepthCueing == allowDepthCueing &&
          other.maxParticles == maxParticles &&
          other.adaptive == adaptive;

  @override
  int get hashCode => Object.hash(
        maxFrameRate,
        temporalInterleaving,
        allowDepthCueing,
        adaptive,
        maxParticles,
      );

  /// Creates a copy with the given overrides replaced.
  BlobPerformanceOverride copyWith({
    int? maxFrameRate,
    bool? temporalInterleaving,
    bool? allowDepthCueing,
    bool? adaptive,
    int? maxParticles,
  }) {
    return BlobPerformanceOverride(
      maxFrameRate: maxFrameRate ?? this.maxFrameRate,
      temporalInterleaving: temporalInterleaving ?? this.temporalInterleaving,
      allowDepthCueing: allowDepthCueing ?? this.allowDepthCueing,
      adaptive: adaptive ?? this.adaptive,
      maxParticles: maxParticles ?? this.maxParticles,
    );
  }

  @override
  String toString({DiagnosticLevel minLevel = DiagnosticLevel.info}) =>
      'BlobPerformanceOverride('
      '${maxFrameRate != null ? 'maxFrameRate: $maxFrameRate, ' : ''}'
      '${temporalInterleaving != null ? 'temporalInterleaving: $temporalInterleaving, ' : ''}'
      '${allowDepthCueing != null ? 'allowDepthCueing: $allowDepthCueing, ' : ''}'
      '${maxParticles != null ? 'maxParticles: $maxParticles, ' : ''}'
      '${adaptive != null ? 'adaptive: $adaptive' : ''}'
      ')';

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(IntProperty('maxFrameRate', maxFrameRate, ifNull: 'inherit'))
      ..add(FlagProperty('temporalInterleaving',
          value: temporalInterleaving,
          ifTrue: 'interleaved',
          ifFalse: 'continuous'))
      ..add(FlagProperty('allowDepthCueing',
          value: allowDepthCueing, ifFalse: 'no depth cueing'))
      ..add(IntProperty('maxParticles', maxParticles, ifNull: 'inherit'))
      ..add(FlagProperty('adaptive', value: adaptive, ifTrue: 'adaptive'));
  }
}

/// Frame-rate, worker threading, and visual fidelity trade-offs.
@immutable
class BlobPerformance with Diagnosticable {
  /// Maximum frames computed per second (`> 0`, strictly positive), or `null` to follow the active display refresh rate.
  final int? maxFrameRate;

  /// Whether each frame refreshes the noise deformation of only half of the particles,
  /// alternating halves across odd/even frames.
  final bool temporalInterleaving;

  /// Whether depth sorting and perspective cueing calculations are permitted on GPU.
  ///
  /// **Master Toggle**: When `false` (such as in [BlobPerformance.battery]), GPU depth
  /// and shading computations are bypassed entirely for performance, rendering
  /// `BlobShape.depthCueing` inactive.
  ///
  /// To adjust the visual intensity of the 3D perspective while keeping depth enabled,
  /// configure `BlobShape.depthCueing` instead of toggling this flag.
  final bool allowDepthCueing;

  /// Optional overrides applied specifically when running on Flutter Web.
  final BlobPerformanceOverride? web;

  /// Number of back-to-front depth slices used for perspective cueing, in `[0, 32]` (non-negative).
  ///
  /// `0` draws all particles in a single draw call (lowest GPU cost).
  /// Higher values produce smoother size/opacity transitions with zero
  /// per-frame buffer view allocations.
  final int depthSliceCount;

  /// Maximum number of soft concentric glow passes rendered when
  /// `BlobColors.glow` is enabled (or softly applied in higher tiers), in `[0, 3]` (non-negative).
  ///
  /// - `0`: no glow aura (single crisp core pass).
  /// - `1`: single lightweight soft halo.
  /// - `2`: two-layer smooth Gaussian-like aura.
  /// - `3`: three-layer soft aura with bright core emphasis.
  final int glowPasses;

  /// GPU fragment-shader lighting fidelity level, in `[0, 3]` (non-negative):
  /// - `0`: ultra-light 2D shading (battery).
  /// - `1`: 3D object-space gradient with shimmer (low).
  /// - `2`: 3D gradient + smooth Fresnel rim light + soft specular (high).
  /// - `3`: 3D gradient + enhanced Fresnel + dual-tone specular + core depth (quality).
  final int lightingQuality;

  /// Whether the blob automatically steps down quality (interleaving, then 30 fps)
  /// when the device fails to meet its frame budget.
  ///
  /// When `true`, adaptive stepping takes precedence dynamically over manual
  /// [temporalInterleaving] (enabling it at level 1) and [maxFrameRate] (clamping
  /// to 30 fps at level 2) if consecutive frame render times exceed the budget.
  final bool adaptive;

  /// Resolves the final effective [BlobPerformance], applying [web] overrides
  /// when [isWeb] is true.
  BlobPerformance resolve({bool isWeb = kIsWeb}) {
    if (!isWeb || web == null) return this;
    final override = web!;
    return BlobPerformance(
      maxFrameRate: override.maxFrameRate ?? maxFrameRate,
      temporalInterleaving:
          override.temporalInterleaving ?? temporalInterleaving,
      allowDepthCueing: override.allowDepthCueing ?? allowDepthCueing,
      depthSliceCount: depthSliceCount,
      glowPasses: glowPasses,
      lightingQuality: lightingQuality,
      adaptive: override.adaptive ?? adaptive,
      web: override.maxParticles != null
          ? BlobPerformanceOverride(maxParticles: override.maxParticles)
          : null,
    );
  }

  /// Creates a performance description.
  ///
  /// [BlobPerformance] never overrides or caps `BlobShape.particleCount` unless
  /// an explicit web cap is provided via `web: BlobPerformanceOverride(maxParticles: ...)`.
  const BlobPerformance({
    this.maxFrameRate,
    this.temporalInterleaving = false,
    this.allowDepthCueing = true,
    this.depthSliceCount = 12,
    this.glowPasses = 2,
    this.lightingQuality = 2,
    this.adaptive = false,
    this.web,
  })  : assert(maxFrameRate == null || maxFrameRate > 0,
            "BlobPerformance: 'maxFrameRate' must be positive or null."),
        assert(depthSliceCount >= 0 && depthSliceCount <= 32,
            "BlobPerformance: 'depthSliceCount' must be in [0, 32]."),
        assert(glowPasses >= 0 && glowPasses <= 3,
            "BlobPerformance: 'glowPasses' must be in [0, 3]."),
        assert(lightingQuality >= 0 && lightingQuality <= 3,
            "BlobPerformance: 'lightingQuality' must be in [0, 3].");

  /// Creates a web-tailored performance configuration.
  BlobPerformance.web({
    int? maxFrameRate,
    bool temporalInterleaving = true,
    bool allowDepthCueing = true,
    int depthSliceCount = 4,
    int glowPasses = 1,
    int lightingQuality = 1,
    bool adaptive = false,
    int? maxParticles,
  }) : this(
          maxFrameRate: maxFrameRate,
          temporalInterleaving: temporalInterleaving,
          allowDepthCueing: allowDepthCueing,
          depthSliceCount: depthSliceCount,
          glowPasses: glowPasses,
          lightingQuality: lightingQuality,
          adaptive: adaptive,
          web: BlobPerformanceOverride(
            maxFrameRate: maxFrameRate,
            temporalInterleaving: temporalInterleaving,
            allowDepthCueing: allowDepthCueing,
            adaptive: adaptive,
            maxParticles: maxParticles,
          ),
        );

  /// Maximum battery savings: 30 fps, interleaved noise, flat 2D shading,
  /// single draw call (no depth slices), and no glow passes.
  ///
  /// Never caps or alters `BlobShape.particleCount`.
  static const BlobPerformance battery = BlobPerformance(
    maxFrameRate: 30,
    temporalInterleaving: true,
    allowDepthCueing: false,
    depthSliceCount: 0,
    glowPasses: 0,
    lightingQuality: 0,
    web: BlobPerformanceOverride(
      temporalInterleaving: true,
    ),
  );

  /// Lightweight fidelity: 60 fps cap, interleaved noise, 4 cached depth slices,
  /// single subtle glow pass, and basic 3D gradient shading.
  ///
  /// Never caps or alters `BlobShape.particleCount`.
  static const BlobPerformance low = BlobPerformance(
    maxFrameRate: 60,
    temporalInterleaving: true,
    allowDepthCueing: true,
    depthSliceCount: 4,
    glowPasses: 1,
    lightingQuality: 1,
    web: BlobPerformanceOverride(
      temporalInterleaving: true,
    ),
  );

  /// Default recommended tier: display refresh rate, full native particle updates,
  /// 12 smooth depth slices, 2-layer Gaussian-like glow, and Fresnel + Specular
  /// 3D lighting. Web enables temporal interleaving without capping particle count.
  ///
  /// Never caps or alters `BlobShape.particleCount`.
  static const BlobPerformance high = BlobPerformance(
    maxFrameRate: null,
    temporalInterleaving: false,
    allowDepthCueing: true,
    depthSliceCount: 12,
    glowPasses: 2,
    lightingQuality: 2,
    web: BlobPerformanceOverride(
      temporalInterleaving: true,
    ),
  );

  /// Highest visual fidelity on both native and web: display refresh rate,
  /// full particle updates every frame, 16 smooth depth slices, 3-layer soft
  /// glow aura, and dual-tone specular + enhanced Fresnel depth lighting.
  ///
  /// Never caps or alters `BlobShape.particleCount`.
  static const BlobPerformance quality = BlobPerformance(
    maxFrameRate: null,
    temporalInterleaving: false,
    allowDepthCueing: true,
    depthSliceCount: 16,
    glowPasses: 3,
    lightingQuality: 3,
    web: BlobPerformanceOverride(
      temporalInterleaving: false,
    ),
  );

  static const Object _unset = Object();

  /// Creates a copy with the given fields replaced.
  ///
  /// Pass `maxFrameRate: null` or `web: null` explicitly to clear them.
  BlobPerformance copyWith({
    Object? maxFrameRate = _unset,
    bool? temporalInterleaving,
    bool? allowDepthCueing,
    int? depthSliceCount,
    int? glowPasses,
    int? lightingQuality,
    Object? web = _unset,
    bool? adaptive,
  }) {
    return BlobPerformance(
      maxFrameRate: identical(maxFrameRate, _unset)
          ? this.maxFrameRate
          : maxFrameRate as int?,
      temporalInterleaving: temporalInterleaving ?? this.temporalInterleaving,
      allowDepthCueing: allowDepthCueing ?? this.allowDepthCueing,
      depthSliceCount: depthSliceCount ?? this.depthSliceCount,
      glowPasses: glowPasses ?? this.glowPasses,
      lightingQuality: lightingQuality ?? this.lightingQuality,
      web: identical(web, _unset)
          ? this.web
          : web as BlobPerformanceOverride?,
      adaptive: adaptive ?? this.adaptive,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BlobPerformance &&
          other.maxFrameRate == maxFrameRate &&
          other.temporalInterleaving == temporalInterleaving &&
          other.allowDepthCueing == allowDepthCueing &&
          other.depthSliceCount == depthSliceCount &&
          other.glowPasses == glowPasses &&
          other.lightingQuality == lightingQuality &&
          other.web == web &&
          other.adaptive == adaptive;

  @override
  int get hashCode => Object.hash(
        maxFrameRate,
        temporalInterleaving,
        allowDepthCueing,
        depthSliceCount,
        glowPasses,
        lightingQuality,
        web,
        adaptive,
      );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(IntProperty('maxFrameRate', maxFrameRate, ifNull: 'display rate'))
      ..add(FlagProperty('temporalInterleaving',
          value: temporalInterleaving, ifTrue: 'interleaved'))
      ..add(FlagProperty('allowDepthCueing',
          value: allowDepthCueing, ifFalse: 'no depth cueing'))
      ..add(IntProperty('depthSliceCount', depthSliceCount))
      ..add(IntProperty('glowPasses', glowPasses))
      ..add(IntProperty('lightingQuality', lightingQuality))
      ..add(FlagProperty('adaptive', value: adaptive, ifTrue: 'adaptive'));
  }
}
