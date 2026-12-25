part of '../blob_controller.dart';

/// Legacy parameter validation and deprecation reporting for [BlobController].
void _validateAndReportLegacyControllerParams({
  required BlobStyle? style,
  required bool isPaused,
  required double scale,
  required double dispersion,
  required double? radius,
  required double? pointSize,
  required int? particleCount,
  required double? speed,
  required double? minScale,
  required double? maxScale,
  required Offset? centerOffset,
  required Alignment? alignment,
  required double? dampingFactor,
  required double? tapScaleFactor,
  required double? touchRadiusFactor,
  required double? autoRotationSpeed,
  required double? blobiness,
  required double? noiseFrequency,
  required double? viewDistance,
  required double? rotationX,
  required double? rotationY,
  required bool? hover,
  required bool? isColorAnimated,
  required double? colorAnimationSpeed,
  required double? waveIntensity,
  required bool? pinchToScale,
  required bool? dragRotation,
  required bool? hoverRotation,
  required BlobNoiseType? noiseType,
  required BlobCustomNoiseFunction? customNoise,
  required Gradient? gradient,
  required BlendMode? blendMode,
  required bool? autoFit,
  required double? radiusFactor,
  required bool? webTemporalInterleaving,
  required int? maxWebParticles,
  required bool? isComplex,
  required bool? enableDepthSort,
  required bool? enableDepthCueing,
  required double? depthCueingFactor,
  required int? maxFps,
}) {
  assert(
    maxWebParticles == null || maxWebParticles > 0,
    "BlobController: 'maxWebParticles' must be positive or null (received $maxWebParticles). "
    'Example fix: BlobController(maxWebParticles: 3000).',
  );
  assert(
    maxFps == null || maxFps > 0,
    "BlobController: 'maxFps' must be positive or null (received $maxFps).",
  );
  assert(
    radiusFactor == null || (radiusFactor > 0.0 && radiusFactor <= 2.0),
    "BlobController: 'radiusFactor' must be between 0.0 and 2.0 (received $radiusFactor).",
  );
  assert(
    depthCueingFactor == null ||
        (depthCueingFactor >= 0.0 && depthCueingFactor <= 1.0),
    "BlobController: 'depthCueingFactor' must be between 0.0 and 1.0 (received $depthCueingFactor).",
  );
  assert(
    radius == null || radius > 0.0,
    "BlobController: 'radius' must be greater than 0.0 (received $radius).",
  );
  assert(
    pointSize == null || pointSize > 0.0,
    "BlobController: 'pointSize' must be greater than 0.0 (received $pointSize).",
  );
  assert(
    particleCount == null || particleCount > 0,
    "BlobController: 'particleCount' must be greater than 0 (received $particleCount).",
  );
  assert(
    speed == null || speed >= 0.0,
    "BlobController: 'speed' must be non-negative (received $speed).",
  );
  assert(
    scale > 0.0,
    "BlobController: 'scale' must be greater than 0.0 (received $scale).",
  );
  assert(
    dampingFactor == null || (dampingFactor >= 0.0 && dampingFactor <= 1.0),
    "BlobController: 'dampingFactor' must be between 0.0 and 1.0 (received $dampingFactor).",
  );
  assert(
    tapScaleFactor == null || tapScaleFactor >= 0.0,
    "BlobController: 'tapScaleFactor' must be non-negative (received $tapScaleFactor).",
  );
  assert(
    touchRadiusFactor == null || touchRadiusFactor >= 0.0,
    "BlobController: 'touchRadiusFactor' must be non-negative (received $touchRadiusFactor).",
  );
  assert(
    blobiness == null || blobiness >= 0.0,
    "BlobController: 'blobiness' must be non-negative (received $blobiness).",
  );
  assert(
    dispersion >= 0.0,
    "BlobController: 'dispersion' must be non-negative (received $dispersion).",
  );
  assert(
    noiseFrequency == null || noiseFrequency >= 0.0,
    "BlobController: 'noiseFrequency' must be non-negative (received $noiseFrequency).",
  );
  assert(
    viewDistance == null || viewDistance > 0.0,
    "BlobController: 'viewDistance' must be greater than 0.0 (received $viewDistance).",
  );
  assert(
    colorAnimationSpeed == null || colorAnimationSpeed >= 0.0,
    "BlobController: 'colorAnimationSpeed' must be non-negative (received $colorAnimationSpeed).",
  );
  assert(
    waveIntensity == null || waveIntensity >= 0.0,
    "BlobController: 'waveIntensity' must be non-negative (received $waveIntensity).",
  );
  final double effectiveMin =
      minScale ?? (style ?? BlobController._defaultStyle).interaction.minScale;
  final double effectiveMax =
      maxScale ?? (style ?? BlobController._defaultStyle).interaction.maxScale;
  assert(
    effectiveMin > 0.0 && effectiveMin <= effectiveMax,
    "BlobController: 'minScale' ($effectiveMin) must be greater than 0.0 and less than or equal to 'maxScale' ($effectiveMax).",
  );

  BlobDeprecation.parameters(
    'BlobController',
    {
      'radius': radius,
      'pointSize': pointSize,
      'particleCount': particleCount,
      'speed': speed,
      'minScale': minScale,
      'maxScale': maxScale,
      'centerOffset': centerOffset,
      'alignment': alignment,
      'dampingFactor': dampingFactor,
      'tapScaleFactor': tapScaleFactor,
      'touchRadiusFactor': touchRadiusFactor,
      'autoRotationSpeed': autoRotationSpeed,
      'blobiness': blobiness,
      'noiseFrequency': noiseFrequency,
      'viewDistance': viewDistance,
      'rotationX': rotationX,
      'rotationY': rotationY,
      'hover': hover,
      'isColorAnimated': isColorAnimated,
      'colorAnimationSpeed': colorAnimationSpeed,
      'waveIntensity': waveIntensity,
      'pinchToScale': pinchToScale,
      'dragRotation': dragRotation,
      'hoverRotation': hoverRotation,
      'noiseType': noiseType,
      'customNoise': customNoise,
      'gradient': gradient,
      'blendMode': blendMode,
      'autoFit': autoFit,
      'radiusFactor': radiusFactor,
      'webTemporalInterleaving': webTemporalInterleaving,
      'maxWebParticles': maxWebParticles,
      'isComplex': isComplex,
      'enableDepthSort': enableDepthSort,
      'enableDepthCueing': enableDepthCueing,
      'depthCueingFactor': depthCueingFactor,
      'maxFps': maxFps,
    },
    hasStyle: style != null,
  );
}

void _applyLegacyConstructorOverrides(
  BlobController controller, {
  required double? radius,
  required double? pointSize,
  required int? particleCount,
  required double? speed,
  required double? minScale,
  required double? maxScale,
  required Offset? centerOffset,
  required Alignment? alignment,
  required double? dampingFactor,
  required double? tapScaleFactor,
  required double? touchRadiusFactor,
  required double? autoRotationSpeed,
  required double? blobiness,
  required double? noiseFrequency,
  required double? viewDistance,
  required double? rotationX,
  required double? rotationY,
  required bool? hover,
  required bool? isColorAnimated,
  required double? colorAnimationSpeed,
  required double? waveIntensity,
  required bool? pinchToScale,
  required bool? dragRotation,
  required bool? hoverRotation,
  required BlobNoiseType? noiseType,
  required BlobCustomNoiseFunction? customNoise,
  required BlendMode? blendMode,
  required bool? autoFit,
  required double? radiusFactor,
  required bool? webTemporalInterleaving,
  required int? maxWebParticles,
  required bool? isComplex,
  required bool? enableDepthSort,
  required bool? enableDepthCueing,
  required double? depthCueingFactor,
  required int? maxFps,
}) {
  if (radius != null) controller._radius = radius;
  if (pointSize != null) controller._pointSize = pointSize;
  if (particleCount != null) controller._particleCount = particleCount;
  if (speed != null) controller._speed = speed;
  if (minScale != null) controller._minScale = minScale;
  if (maxScale != null) controller._maxScale = maxScale;
  if (centerOffset != null) controller._centerOffset = centerOffset;
  if (alignment != null) controller._alignment = alignment;
  if (dampingFactor != null) controller._dampingFactor = dampingFactor;
  if (tapScaleFactor != null) controller._tapScaleFactor = tapScaleFactor;
  if (touchRadiusFactor != null) {
    controller._touchRadiusFactor = touchRadiusFactor;
  }
  if (autoRotationSpeed != null) {
    controller._autoRotationSpeed = autoRotationSpeed;
  }
  if (blobiness != null) controller._blobiness = blobiness;
  if (noiseFrequency != null) controller._noiseFrequency = noiseFrequency;
  if (viewDistance != null) controller._viewDistance = viewDistance;
  if (rotationX != null) controller._baseRotationX = rotationX;
  if (rotationY != null) controller._baseRotationY = rotationY;
  if (hover != null) controller._hover = hover;
  if (isColorAnimated != null) controller._isColorAnimated = isColorAnimated;
  if (colorAnimationSpeed != null) {
    controller._colorAnimationSpeed = colorAnimationSpeed;
  }
  if (waveIntensity != null) controller._waveIntensity = waveIntensity;
  if (pinchToScale != null) controller._pinchToScale = pinchToScale;
  if (dragRotation != null) controller._dragRotation = dragRotation;
  if (hoverRotation != null) controller._hoverRotation = hoverRotation;
  if (noiseType != null) controller._noiseType = noiseType;
  if (customNoise != null) controller._customNoise = customNoise;
  if (blendMode != null) controller._blendMode = blendMode;
  if (autoFit != null) controller._autoFit = autoFit;
  if (radiusFactor != null) controller._radiusFactor = radiusFactor;
  if (webTemporalInterleaving != null) {
    controller._webTemporalInterleaving = webTemporalInterleaving;
  }
  if (maxWebParticles != null) {
    controller._maxWebParticles = maxWebParticles;
  }
  if (isComplex != null) controller._isComplex = isComplex;
  if (enableDepthSort != null) controller._enableDepthSort = enableDepthSort;
  if (enableDepthCueing != null)
    controller._enableDepthCueing = enableDepthCueing;
  if (depthCueingFactor != null)
    controller._depthCueingFactor = depthCueingFactor;
  if (maxFps != null) controller._maxFps = maxFps;
}
