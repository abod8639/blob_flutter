part of '../blob_flutter_widget.dart';

/// Computes the effective [BlobStyle] by layering legacy per-property parameters
/// on top of the base [style] (or default style).
BlobStyle _computeEffectiveStyle(
  BlobFlutter widget,
  BlobStyle? baseStyle,
) {
  final BlobStyle base = baseStyle ?? const BlobStyle();
  if (!_hasLegacyWidgetParameters(widget)) return base;
  final shape = base.shape;
  final motion = base.motion;
  final colors = base.colors;
  final interaction = base.interaction;
  final performance = base.performance;
  final bool cueing = widget._enableDepthCueing ?? shape.depthCueing > 0.0;
  final double depthStrength = widget._depthCueingFactor ??
      (shape.depthCueing > 0.0 ? shape.depthCueing : 0.4);
  final bool colorAnimated = widget._isColorAnimated ?? colors.flow > 0.0;
  final double flowSpeed =
      widget._colorAnimationSpeed ?? (colors.flow > 0.0 ? colors.flow : 1.0);

  final BlobSize size;
  if (widget._autoFit == true) {
    size = BlobSize.fit(factor: widget._radiusFactor ?? 0.85);
  } else if (widget._radius != null) {
    size = BlobSize.fixed(widget._radius);
  } else if (widget._radiusFactor != null && shape.size is BlobSizeFit) {
    size = BlobSize.fit(factor: widget._radiusFactor);
  } else {
    size = shape.size;
  }

  return BlobStyle(
    shape: shape.copyWith(
      size: size,
      particleCount: widget._particleCount,
      particleSize: widget._pointSize,
      noise: widget._noiseType != null || widget._customNoise != null
          ? BlobNoise.fromType(
              widget._noiseType ?? shape.noise.type,
              widget._customNoise ?? shape.noise.function,
            )
          : null,
      depthCueing: cueing ? depthStrength : 0.0,
      initialRotation: (widget._rotationX != null || widget._rotationY != null)
          ? BlobRotation(
              x: widget._rotationX ?? shape.initialRotation.x,
              y: widget._rotationY ?? shape.initialRotation.y,
            )
          : null,
    ),
    motion: motion.copyWith(speed: widget._speed),
    colors: colors.copyWith(
      gradient: widget._gradient,
      flow: colorAnimated ? flowSpeed : 0.0,
      shimmer: widget._waveIntensity,
      blendMode: widget._blendMode,
    ),
    interaction: interaction.copyWith(
      rotate: widget._dragRotation,
      zoom: widget._pinchToScale,
      hover: widget._hover,
      tilt: widget._hoverRotation,
      strength: widget._tapScaleFactor,
      reach: widget._touchRadiusFactor,
      hitTestBehavior: widget.hitTestBehavior ?? interaction.hitTestBehavior,
      enabled: widget.interactive ?? interaction.enabled,
    ),
    performance: performance.copyWith(
      maxFps: widget._maxFps,
      interleave: widget._isComplex,
      allowDepthCueing: widget._enableDepthSort,
      webMaxParticles: widget._maxWebParticles,
      webInterleave: widget._webTemporalInterleaving,
    ),
  );
}

/// Checks whether any legacy parameters were explicitly passed to [widget].
bool _hasLegacyWidgetParameters(BlobFlutter widget) =>
    widget._particleCount != null ||
    widget._radius != null ||
    widget._pointSize != null ||
    widget._speed != null ||
    widget._tapScaleFactor != null ||
    widget._touchRadiusFactor != null ||
    widget._gradient != null ||
    widget._isColorAnimated != null ||
    widget._colorAnimationSpeed != null ||
    widget._waveIntensity != null ||
    widget._hover != null ||
    widget._dragRotation != null ||
    widget._hoverRotation != null ||
    widget._pinchToScale != null ||
    widget._rotationX != null ||
    widget._rotationY != null ||
    widget._noiseType != null ||
    widget._customNoise != null ||
    widget._autoFit != null ||
    widget._radiusFactor != null ||
    widget._webTemporalInterleaving != null ||
    widget._maxWebParticles != null ||
    widget._isComplex != null ||
    widget._enableDepthSort != null ||
    widget._enableDepthCueing != null ||
    widget._depthCueingFactor != null ||
    widget._blendMode != null ||
    widget._maxFps != null;

/// Builds the map of deprecated parameters passed to [widget].
Map<String, Object?> _buildLegacyWidgetParametersMap(BlobFlutter widget) => {
      'particleCount': widget._particleCount,
      'radius': widget._radius,
      'pointSize': widget._pointSize,
      'speed': widget._speed,
      'tapScaleFactor': widget._tapScaleFactor,
      'touchRadiusFactor': widget._touchRadiusFactor,
      'gradient': widget._gradient,
      'isColorAnimated': widget._isColorAnimated,
      'colorAnimationSpeed': widget._colorAnimationSpeed,
      'waveIntensity': widget._waveIntensity,
      'hover': widget._hover,
      'dragRotation': widget._dragRotation,
      'hoverRotation': widget._hoverRotation,
      'pinchToScale': widget._pinchToScale,
      'rotationX': widget._rotationX,
      'rotationY': widget._rotationY,
      'noiseType': widget._noiseType,
      'customNoise': widget._customNoise,
      'autoFit': widget._autoFit,
      'radiusFactor': widget._radiusFactor,
      'webTemporalInterleaving': widget._webTemporalInterleaving,
      'maxWebParticles': widget._maxWebParticles,
      'isComplex': widget._isComplex,
      'enableDepthSort': widget._enableDepthSort,
      'enableDepthCueing': widget._enableDepthCueing,
      'depthCueingFactor': widget._depthCueingFactor,
      'blendMode': widget._blendMode,
      'maxFps': widget._maxFps,
    };

/// Resolves effective playback by layering legacy flat parameters.
BlobPlayback _resolveEffectivePlayback(
  BlobPlayback? playback,
  bool? autoPauseOffscreen,
  bool? autoPauseOnAppBackground,
  bool? autoPauseOnRouteChange,
  bool? autoPauseWhenIdle,
  bool? autoPlay,
  RouteObserver<ModalRoute<dynamic>>? routeObserver,
) {
  final base = playback ?? const BlobPlayback();
  final bool hasFlat = autoPauseOffscreen != null ||
      autoPauseOnAppBackground != null ||
      autoPauseOnRouteChange != null ||
      autoPauseWhenIdle != null ||
      autoPlay != null ||
      routeObserver != null;
  if (!hasFlat) return base;
  return base.copyWith(
    autoPlay: autoPlay ?? base.autoPlay,
    pauseWhen: {
      if (autoPauseOffscreen ??
          base.pauseWhen.contains(BlobPauseReason.offscreen))
        BlobPauseReason.offscreen,
      if (autoPauseOnAppBackground ??
          base.pauseWhen.contains(BlobPauseReason.appInBackground))
        BlobPauseReason.appInBackground,
      if (autoPauseOnRouteChange ??
          base.pauseWhen.contains(BlobPauseReason.routeCovered))
        BlobPauseReason.routeCovered,
      if (autoPauseWhenIdle ?? base.pauseWhen.contains(BlobPauseReason.idle))
        BlobPauseReason.idle,
    },
    routeObserver: routeObserver ?? base.routeObserver,
  );
}

/// Backwards compatibility extensions on [BlobFlutter] providing the
/// per-property getters from blob_flutter 1.1.0.
///
/// These getters will be removed in blob_flutter 2.0. Migrating code should
/// read `effectiveStyle` or inspect the controller instead.
extension BlobFlutterLegacy on BlobFlutter {
  /// Whether the blob automatically resizes its radius to fit parent bounds.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get autoFit => BlobFlutter._legacyGetter(
      'autoFit', effectiveStyle.shape.size is BlobSizeFit);

  /// Multiplier applied to half the minimum container dimension when autoFit is enabled.
  @Deprecated(_kLegacyGetterDeprecation)
  double get radiusFactor => BlobFlutter._legacyGetter(
      'radiusFactor',
      _radiusFactor ??
          switch (effectiveStyle.shape.size) {
            BlobSizeFit(:final factor) => factor,
            _ => 0.85,
          });

  /// Whether temporal interleaving is enabled on Flutter Web.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get webTemporalInterleaving => BlobFlutter._legacyGetter(
      'webTemporalInterleaving', effectiveStyle.performance.webInterleave);

  /// Maximum particle cap automatically enforced when running on Flutter Web.
  @Deprecated(_kLegacyGetterDeprecation)
  int? get maxWebParticles => BlobFlutter._legacyGetter(
      'maxWebParticles', effectiveStyle.performance.webMaxParticles);

  /// Whether temporal interleaving / striding across frames is enabled.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get isComplex => BlobFlutter._legacyGetter(
      'isComplex', effectiveStyle.performance.interleave);

  /// Whether depth sorting is enabled.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get enableDepthSort => BlobFlutter._legacyGetter(
      'enableDepthSort', effectiveStyle.performance.depthEffects);

  /// Whether depth-cueing is enabled.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get enableDepthCueing => BlobFlutter._legacyGetter(
      'enableDepthCueing', effectiveStyle.shape.depthCueing > 0.0);

  /// Intensity of depth-cueing perspective scaling.
  @Deprecated(_kLegacyGetterDeprecation)
  double get depthCueingFactor => BlobFlutter._legacyGetter(
      'depthCueingFactor',
      _depthCueingFactor ??
          (effectiveStyle.shape.depthCueing > 0.0
              ? effectiveStyle.shape.depthCueing
              : 0.4));

  /// Upper bound on animation frames computed per second.
  @Deprecated(_kLegacyGetterDeprecation)
  int? get maxFps =>
      BlobFlutter._legacyGetter('maxFps', effectiveStyle.performance.maxFps);

  /// Total number of particles.
  @Deprecated(_kLegacyGetterDeprecation)
  int get particleCount => BlobFlutter._legacyGetter(
      'particleCount', effectiveStyle.shape.particleCount);

  /// Base unscaled radius of the 3D particle sphere.
  @Deprecated(_kLegacyGetterDeprecation)
  double get radius => BlobFlutter._legacyGetter(
      'radius',
      switch (effectiveStyle.shape.size) {
        BlobSizeFixed(:final radius) => radius,
        _ => 150.0,
      });

  /// Visual diameter of each rendered particle point in logical pixels.
  @Deprecated(_kLegacyGetterDeprecation)
  double get pointSize => BlobFlutter._legacyGetter(
      'pointSize', effectiveStyle.shape.particleSize);

  /// Impulse intensity multiplier applied to particle dispersion upon touch/tap.
  @Deprecated(_kLegacyGetterDeprecation)
  double get tapScaleFactor => BlobFlutter._legacyGetter(
      'tapScaleFactor', effectiveStyle.interaction.strength);

  /// Area of influence multiplier for interactive pointer touches.
  @Deprecated(_kLegacyGetterDeprecation)
  double get touchRadiusFactor => BlobFlutter._legacyGetter(
      'touchRadiusFactor', effectiveStyle.interaction.reach);

  /// The color gradient applied to particles via the GPU fragment shader.
  @Deprecated(_kLegacyGetterDeprecation)
  Gradient get gradient =>
      BlobFlutter._legacyGetter('gradient', effectiveStyle.colors.gradient);

  /// The canvas blend mode applied when drawing particle points.
  @Deprecated(_kLegacyGetterDeprecation)
  BlendMode get blendMode =>
      BlobFlutter._legacyGetter('blendMode', effectiveStyle.colors.blendMode);

  /// Playback speed multiplier for procedural noise deformations.
  @Deprecated(_kLegacyGetterDeprecation)
  double get speed =>
      BlobFlutter._legacyGetter('speed', effectiveStyle.motion.speed);

  /// Whether the shader gradient dynamically flows across particles over time.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get isColorAnimated => BlobFlutter._legacyGetter(
      'isColorAnimated', effectiveStyle.colors.flow > 0.0);

  /// Speed multiplier for the GPU color gradient flow animation.
  @Deprecated(_kLegacyGetterDeprecation)
  double get colorAnimationSpeed => BlobFlutter._legacyGetter(
      'colorAnimationSpeed',
      _colorAnimationSpeed ??
          (effectiveStyle.colors.flow > 0.0
              ? effectiveStyle.colors.flow
              : 1.0));

  /// Intensity of wave distortion applied to the color shader.
  @Deprecated(_kLegacyGetterDeprecation)
  double get waveIntensity => BlobFlutter._legacyGetter(
      'waveIntensity', effectiveStyle.colors.shimmer);

  /// Whether particles disperse and react to mouse cursor hovering.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get hover =>
      BlobFlutter._legacyGetter('hover', effectiveStyle.interaction.hover);

  /// Whether mouse/touch drag gestures rotate the 3D object.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get dragRotation => BlobFlutter._legacyGetter(
      'dragRotation', effectiveStyle.interaction.rotate);

  /// Whether moving the mouse cursor applies subtle 3D tilt.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get hoverRotation => BlobFlutter._legacyGetter(
      'hoverRotation', effectiveStyle.interaction.tilt);

  /// Whether multi-touch pinch-to-scale zooming is enabled.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get pinchToScale => BlobFlutter._legacyGetter(
      'pinchToScale', effectiveStyle.interaction.zoom);

  /// Initial orientation angle around the X-axis in radians.
  @Deprecated(_kLegacyGetterDeprecation)
  double get rotationX => BlobFlutter._legacyGetter(
      'rotationX', effectiveStyle.shape.initialRotation.x);

  /// Initial orientation angle around the Y-axis in radians.
  @Deprecated(_kLegacyGetterDeprecation)
  double get rotationY => BlobFlutter._legacyGetter(
      'rotationY', effectiveStyle.shape.initialRotation.y);

  /// The procedural mathematical deformation algorithm used.
  @Deprecated(_kLegacyGetterDeprecation)
  BlobNoiseType get noiseType => BlobFlutter._legacyGetter(
      'noiseType', effectiveStyle.shape.noise.type);

  /// User-defined procedural noise algorithm.
  @Deprecated(_kLegacyGetterDeprecation)
  BlobCustomNoiseFunction? get customNoise => BlobFlutter._legacyGetter(
      'customNoise',
      _customNoise ?? effectiveStyle.shape.noise.function);
}

