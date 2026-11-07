import 'package:flutter/foundation.dart';

/// Platform-specific overrides applied on Flutter Web.
///
/// Specify only the properties that differ on Flutter Web (such as particle cap
/// or temporal interleaving).
@immutable
class BlobPerformanceOverride with Diagnosticable {
  /// Maximum frames computed per second on Web, or null to inherit.
  final int? maxFrameRate;

  /// Whether temporal interleaving is enabled on Web, or null to inherit.
  final bool? temporalInterleaving;

  /// Whether depth sorting and perspective cueing are allowed on Web, or null to inherit.
  final bool? allowDepthCueing;

  /// Deprecated alias for [allowDepthCueing].
  @Deprecated('Use allowDepthCueing instead. Will be removed in 2.0.')
  bool? get depthCueing => allowDepthCueing;

  /// Whether adaptive scaling is enabled on Web, or null to inherit.
  final bool? adaptive;

  const BlobPerformanceOverride({
    this.maxFrameRate,
    this.temporalInterleaving,
    bool? allowDepthCueing,
    this.adaptive,
    @Deprecated('Use allowDepthCueing instead. Will be removed in 2.0.')
    bool? depthCueing,
  })  : allowDepthCueing = allowDepthCueing ?? depthCueing,
        assert(maxFrameRate == null || maxFrameRate > 0,
            "BlobPerformanceOverride: 'maxFrameRate' must be positive or null.");

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BlobPerformanceOverride &&
          other.maxFrameRate == maxFrameRate &&
          other.temporalInterleaving == temporalInterleaving &&
          other.allowDepthCueing == allowDepthCueing &&
          other.adaptive == adaptive;

  @override
  int get hashCode => Object.hash(
        maxFrameRate,
        temporalInterleaving,
        allowDepthCueing,
        adaptive,
      );

  /// Creates a copy with the given overrides replaced.
  BlobPerformanceOverride copyWith({
    int? maxFrameRate,
    bool? temporalInterleaving,
    bool? allowDepthCueing,
    bool? adaptive,
    @Deprecated('Use allowDepthCueing instead. Will be removed in 2.0.')
    bool? depthCueing,
  }) {
    return BlobPerformanceOverride(
      maxFrameRate: maxFrameRate ?? this.maxFrameRate,
      temporalInterleaving: temporalInterleaving ?? this.temporalInterleaving,
      allowDepthCueing: allowDepthCueing ?? depthCueing ?? this.allowDepthCueing,
      adaptive: adaptive ?? this.adaptive,
    );
  }

  @override
  String toString({DiagnosticLevel minLevel = DiagnosticLevel.info}) =>
      'BlobPerformanceOverride('
      '${maxFrameRate != null ? 'maxFrameRate: $maxFrameRate, ' : ''}'
      '${temporalInterleaving != null ? 'temporalInterleaving: $temporalInterleaving, ' : ''}'
      '${allowDepthCueing != null ? 'allowDepthCueing: $allowDepthCueing, ' : ''}'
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
      ..add(FlagProperty('adaptive', value: adaptive, ifTrue: 'adaptive'));
  }
}

/// Frame-rate, worker threading, and visual fidelity trade-offs.
@immutable
class BlobPerformance with Diagnosticable {
  final int? _maxFrameRate;
  final bool _temporalInterleaving;
  final bool _allowDepthCueing;

  /// Optional overrides applied specifically when running on Flutter Web.
  final BlobPerformanceOverride? web;

  /// Whether the blob automatically steps down quality (interleaving, then 30 fps)
  /// when the device fails to meet its frame budget.
  ///
  /// When `true`, adaptive stepping takes precedence dynamically over manual
  /// [temporalInterleaving] (enabling it at level 1) and [maxFrameRate] (clamping
  /// to 30 fps at level 2) if consecutive frame render times exceed the budget.
  final bool adaptive;

  // ── Legacy storage fields for const backward compatibility ─────────────────
  final int? _legacyMaxFps;
  final bool? _legacyInterleave;
  final bool? _legacyDepthEffects;
  final int? _legacyWebMaxParticles;
  final bool? _legacyWebInterleave;

  /// Maximum frames computed per second, or `null` to follow the active display refresh rate.
  int? get maxFrameRate => _legacyMaxFps ?? _maxFrameRate;

  /// Whether each frame refreshes the noise deformation of only half of the particles,
  /// alternating halves across odd/even frames.
  bool get temporalInterleaving =>
      _legacyInterleave ?? _temporalInterleaving;

  /// Whether depth sorting and perspective cueing calculations are permitted on GPU.
  ///
  /// **Master Toggle**: When `false` (such as in [BlobPerformance.battery]), GPU depth
  /// and shading computations are bypassed entirely for performance, rendering
  /// `BlobShape.depthCueing` inactive.
  ///
  /// To adjust the visual intensity of the 3D perspective while keeping depth enabled,
  /// configure `BlobShape.depthCueing` instead of toggling this flag.
  bool get allowDepthCueing => _legacyDepthEffects ?? _allowDepthCueing;

  /// Deprecated alias for [allowDepthCueing].
  @Deprecated('Use allowDepthCueing instead. Will be removed in 2.0.')
  bool get depthCueing => allowDepthCueing;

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
      adaptive: override.adaptive ?? adaptive,
    );
  }

  // ── Backward Compatibility Getters ──────────────────────────────────────────

  /// Deprecated alias for [maxFrameRate].
  @Deprecated('Use maxFrameRate instead. Will be removed in 2.0.')
  int? get maxFps => maxFrameRate;

  /// Deprecated alias for [temporalInterleaving].
  @Deprecated('Use temporalInterleaving instead. Will be removed in 2.0.')
  bool get interleave => temporalInterleaving;

  /// Deprecated alias for [allowDepthCueing].
  @Deprecated('Use allowDepthCueing instead. Will be removed in 2.0.')
  bool get depthEffects => allowDepthCueing;

  /// Particle limit on Flutter Web (single-threaded), or `null` for none.
  @Deprecated('Will be removed in 2.0.')
  int? get webMaxParticles => _legacyWebMaxParticles ?? 3000;

  /// Whether [temporalInterleaving] is always forced on Flutter Web.
  @Deprecated('Use web?.temporalInterleaving instead. Will be removed in 2.0.')
  bool get webInterleave =>
      web?.temporalInterleaving ?? _legacyWebInterleave ?? temporalInterleaving;

  /// Creates a performance description.
  const BlobPerformance({
    int? maxFrameRate,
    bool temporalInterleaving = false,
    bool allowDepthCueing = true,
    this.adaptive = false,
    this.web,
    // Deprecated legacy aliases:
    @Deprecated('Use allowDepthCueing instead.') bool? depthCueing,
    @Deprecated('Use maxFrameRate instead.') int? maxFps,
    @Deprecated('Use temporalInterleaving instead.') bool? interleave,
    @Deprecated('Use allowDepthCueing instead.') bool? depthEffects,
    @Deprecated('Will be removed in 2.0.') int? webMaxParticles,
    @Deprecated('Use web: BlobPerformance(temporalInterleaving: ...) instead.')
    bool? webInterleave,
  })  : _maxFrameRate = maxFrameRate,
        _temporalInterleaving = temporalInterleaving,
        _allowDepthCueing = depthCueing ?? depthEffects ?? allowDepthCueing,
        _legacyMaxFps = maxFps,
        _legacyInterleave = interleave,
        _legacyDepthEffects = depthEffects,
        _legacyWebMaxParticles = webMaxParticles,
        _legacyWebInterleave = webInterleave,
        assert(maxFrameRate == null || maxFrameRate > 0,
            "BlobPerformance: 'maxFrameRate' must be positive or null."),
        assert(maxFps == null || maxFps > 0,
            "BlobPerformance: 'maxFps' must be positive or null."),
        assert(webMaxParticles == null || webMaxParticles > 0,
            "BlobPerformance: 'webMaxParticles' must be positive or null.");

  /// Creates a web-tailored performance configuration.
  BlobPerformance.web({
    int? maxFrameRate,
    bool temporalInterleaving = true,
    bool allowDepthCueing = true,
    bool adaptive = false,
    @Deprecated('Use allowDepthCueing instead.') bool? depthCueing,
  }) : this(
          maxFrameRate: maxFrameRate,
          temporalInterleaving: temporalInterleaving,
          allowDepthCueing: depthCueing ?? allowDepthCueing,
          adaptive: adaptive,
        );

  /// Full frame rate and detail; web interleaved by default (inheriting particle limit unless overridden).
  static const BlobPerformance balanced = BlobPerformance(
    web: BlobPerformanceOverride(
      temporalInterleaving: true,
    ),
  );

  /// 30 fps, interleaved noise, no depth effects.
  static const BlobPerformance battery = BlobPerformance(
    maxFrameRate: 30,
    temporalInterleaving: true,
    allowDepthCueing: false,
    maxFps: 30,
    interleave: true,
    depthEffects: false,
    webMaxParticles: 2000,
  );

  /// Highest fidelity, including on the web.
  static const BlobPerformance quality = BlobPerformance(
    webMaxParticles: 6000,
    web: BlobPerformanceOverride(
      temporalInterleaving: false,
    ),
  );

  /// Like [balanced], but automatically steps down fidelity when frame budgets are exceeded.
  static const BlobPerformance auto = BlobPerformance(
    adaptive: true,
    web: BlobPerformanceOverride(
      temporalInterleaving: true,
    ),
  );

  /// Creates a copy with the given fields replaced.
  BlobPerformance copyWith({
    int? maxFrameRate,
    bool? temporalInterleaving,
    bool? allowDepthCueing,
    BlobPerformanceOverride? web,
    bool? adaptive,
    // Deprecated overrides:
    @Deprecated('Use allowDepthCueing instead.') bool? depthCueing,
    @Deprecated('Use allowDepthCueing instead.') bool? depthEffects,
    int? maxFps,
    bool? interleave,
    int? webMaxParticles,
    bool? webInterleave,
  }) {
    return BlobPerformance(
      maxFrameRate: maxFrameRate ?? maxFps ?? this.maxFrameRate,
      temporalInterleaving:
          temporalInterleaving ?? interleave ?? this.temporalInterleaving,
      allowDepthCueing:
          allowDepthCueing ?? depthCueing ?? depthEffects ?? this.allowDepthCueing,
      web: web ??
          (webInterleave != null
              ? BlobPerformanceOverride(
                  temporalInterleaving: webInterleave,
                )
              : this.web),
      adaptive: adaptive ?? this.adaptive,
      webMaxParticles: webMaxParticles ?? _legacyWebMaxParticles,
      webInterleave: webInterleave ?? _legacyWebInterleave,
    );
  }
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BlobPerformance &&
          other.maxFrameRate == maxFrameRate &&
          other.temporalInterleaving == temporalInterleaving &&
          other.allowDepthCueing == allowDepthCueing &&
          other.web == web &&
          other.webMaxParticles == webMaxParticles &&
          other.webInterleave == webInterleave &&
          other.adaptive == adaptive;

  @override
  int get hashCode => Object.hash(
        maxFrameRate,
        temporalInterleaving,
        allowDepthCueing,
        web,
        webMaxParticles,
        webInterleave,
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
      ..add(FlagProperty('adaptive', value: adaptive, ifTrue: 'adaptive'))
      ..add(IntProperty('maxFps', maxFps, ifNull: 'display rate'))
      ..add(FlagProperty('interleave', value: interleave, ifTrue: 'interleave'))
      ..add(FlagProperty('depthEffects',
          value: depthEffects, ifFalse: 'no depth effects'));
  }
}
