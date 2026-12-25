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
  final radius = widget._radius;
  final radiusFactor = widget._radiusFactor;
  if (widget._autoFit == true) {
    size = BlobSize.fit(factor: radiusFactor ?? 0.85);
  } else if (radius != null) {
    size = BlobSize.fixed(radius);
  } else if (radiusFactor != null && shape.size is BlobSizeFit) {
    size = BlobSize.fit(factor: radiusFactor);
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
    interaction: () {
      final bool isEnabled = widget._interactive ??
          (interaction.gestures.isNotEmpty || interaction.sensitivity > 0.0);
      if (!isEnabled) {
        return interaction.copyWith(
          gestures: const {},
          sensitivity: 0.0,
          hitTestBehavior:
              widget._hitTestBehavior ?? interaction.hitTestBehavior,
        );
      }
      final Set<BlobGesture> nextGestures = {
        if (widget._dragRotation ??
            interaction.gestures.contains(BlobGesture.rotate))
          BlobGesture.rotate,
        if (widget._pinchToScale ??
            interaction.gestures.contains(BlobGesture.zoom))
          BlobGesture.zoom,
        if (widget._hover ?? interaction.gestures.contains(BlobGesture.hover))
          BlobGesture.hover,
        if (widget._hoverRotation ??
            interaction.gestures.contains(BlobGesture.tilt))
          BlobGesture.tilt,
      };
      return interaction.copyWith(
        gestures: nextGestures,
        sensitivity: widget._tapScaleFactor,
        hoverRadius: widget._touchRadiusFactor,
        hitTestBehavior: widget._hitTestBehavior ?? interaction.hitTestBehavior,
      );
    }(),
    performance: performance.copyWith(
      maxFrameRate: widget._maxFps ?? performance.maxFrameRate,
      temporalInterleaving: widget._isComplex,
      allowDepthCueing: widget._enableDepthSort,
      web: (widget._webTemporalInterleaving != null ||
              widget._maxWebParticles != null)
          ? (performance.web?.copyWith(
                temporalInterleaving: widget._webTemporalInterleaving,
                maxParticles: widget._maxWebParticles,
              ) ??
              BlobPerformanceOverride(
                temporalInterleaving: widget._webTemporalInterleaving,
                maxParticles: widget._maxWebParticles,
              ))
          : performance.web,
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
    widget._interactive != null ||
    widget._hitTestBehavior != null ||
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
      'interactive': widget._interactive,
      'hitTestBehavior': widget._hitTestBehavior,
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
