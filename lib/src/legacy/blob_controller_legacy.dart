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
  required bool? isComplex,
  required bool? enableDepthSort,
  required bool? enableDepthCueing,
  required double? depthCueingFactor,
  required int? maxFps,
  required int? maxWebParticles,
}) {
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
  assert(
    maxWebParticles == null ||
        maxWebParticles == _kUnsetInt ||
        maxWebParticles > 0,
    "BlobController: 'maxWebParticles' must be positive or null (received $maxWebParticles).",
  );
  final double effectiveMin =
      minScale ?? (style ?? BlobController._defaultStyle).interaction.minZoom;
  final double effectiveMax =
      maxScale ?? (style ?? BlobController._defaultStyle).interaction.maxZoom;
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
      'isComplex': isComplex,
      'enableDepthSort': enableDepthSort,
      'enableDepthCueing': enableDepthCueing,
      'depthCueingFactor': depthCueingFactor,
      'maxFps': maxFps,
      'maxWebParticles':
          maxWebParticles == _kUnsetInt ? null : maxWebParticles,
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
  required bool? isComplex,
  required bool? enableDepthSort,
  required bool? enableDepthCueing,
  required double? depthCueingFactor,
  required int? maxFps,
  required int? maxWebParticles,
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
  if (touchRadiusFactor != null) controller._touchRadiusFactor = touchRadiusFactor;
  if (autoRotationSpeed != null) controller._autoRotationSpeed = autoRotationSpeed;
  if (blobiness != null) controller._blobiness = blobiness;
  if (noiseFrequency != null) controller._noiseFrequency = noiseFrequency;
  if (viewDistance != null) controller._viewDistance = viewDistance;
  if (rotationX != null) controller._baseRotationX = rotationX;
  if (rotationY != null) controller._baseRotationY = rotationY;
  if (hover != null) controller._hover = hover;
  if (isColorAnimated != null) controller._isColorAnimated = isColorAnimated;
  if (colorAnimationSpeed != null) controller._colorAnimationSpeed = colorAnimationSpeed;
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
  if (isComplex != null) controller._isComplex = isComplex;
  if (enableDepthSort != null) controller._enableDepthSort = enableDepthSort;
  if (enableDepthCueing != null) controller._enableDepthCueing = enableDepthCueing;
  if (depthCueingFactor != null) controller._depthCueingFactor = depthCueingFactor;
  if (maxFps != null) controller._maxFps = maxFps;
  if (maxWebParticles != _kUnsetInt) controller._maxWebParticles = maxWebParticles;
}

/// Backwards compatibility extensions on [BlobController] providing the
/// per-property getters and setters from blob_flutter 1.1.0.
///
/// These APIs will be removed in blob_flutter 2.0. Migrating code should
/// configure the controller via [BlobStyle] or the [style] property instead.
extension BlobControllerLegacy on BlobController {
  // ── Legacy Geometry Getters ───────────────────────────────────────────────

  /// Base sphere radius in logical pixels.
  @Deprecated('Use style.shape.size instead. Will be removed in 2.0.')
  double get radius => _radius;

  /// Rendered size of each particle point in logical pixels.
  @Deprecated('Use style.shape.particleSize instead. Will be removed in 2.0.')
  double get pointSize => _pointSize;

  /// Total number of 3D particles distributed on the sphere.
  @Deprecated('Use style.shape.particleCount instead. Will be removed in 2.0.')
  int get particleCount => _particleCount;

  /// Effective particle count taking into account web budget constraints.
  @Deprecated('Use effectiveParticleCount on controller instead.')
  int get effectiveParticleCount {
    int count = _particleCount;
    if ((kIsWeb || BlobController.debugOverrideIsWeb) &&
        _maxWebParticles != null &&
        _maxWebParticles! > 0) {
      count = math.min(count, _maxWebParticles!);
    }
    return count;
  }

  /// Whether the blob steps down quality on slow devices.
  @Deprecated('Use style.performance.adaptive instead. Will be removed in 2.0.')
  bool get adaptive => _adaptive;

  /// Whether the blob reacts to pointers.
  @Deprecated('Use style.interaction.enabled instead. Will be removed in 2.0.')
  bool get interactive => _interactive;

  /// Whether temporal interleaving is enabled on Flutter Web.
  @Deprecated('Use style.performance.web instead. Will be removed in 2.0.')
  bool get webTemporalInterleaving => _webTemporalInterleaving;

  /// Maximum particle cap automatically enforced when running on Flutter Web.
  @Deprecated('Use style.performance.web instead. Will be removed in 2.0.')
  int? get maxWebParticles => _maxWebParticles;

  /// Whether temporal interleaving / striding across frames is enabled.
  @Deprecated('Use style.performance.temporalInterleaving instead. Will be removed in 2.0.')
  bool get isComplex => _isComplex;

  /// Whether depth sorting is enabled.
  @Deprecated('Use style.performance.allowDepthCueing instead. Will be removed in 2.0.')
  bool get enableDepthSort => _enableDepthSort;

  /// Whether depth-cueing is enabled.
  @Deprecated('Use style.shape.depthCueing instead. Will be removed in 2.0.')
  bool get enableDepthCueing => _enableDepthCueing;

  /// Intensity of depth-cueing perspective scaling.
  @Deprecated('Use style.shape.depthCueing instead. Will be removed in 2.0.')
  double get depthCueingFactor => _depthCueingFactor;

  /// Whether depth sorting actually runs each frame.
  @Deprecated('Internal optimization flag.')
  bool get effectiveDepthSort => _enableDepthSort && _enableDepthCueing;

  /// Whether depth-cueing is actually applied when painting.
  @Deprecated('Internal optimization flag.')
  bool get effectiveDepthCueing => _enableDepthCueing && _enableDepthSort;

  /// Upper bound on animation frames computed per second, or `null` for no limit.
  @Deprecated('Use style.performance.maxFrameRate instead. Will be removed in 2.0.')
  int? get maxFps => _maxFps;

  /// Pixel offset translation applied to the center of the blob projection.
  @Deprecated('Use style.shape.offset instead. Will be removed in 2.0.')
  Offset get centerOffset => _centerOffset;

  /// Alignment of the blob within its parent viewport box.
  @Deprecated('Use style.shape.alignment instead. Will be removed in 2.0.')
  Alignment get alignment => _alignment;

  /// Effective radius after scale factor is applied (`radius * scale`).
  @Deprecated('Read radius * scale instead. Will be removed in 2.0.')
  double get effectiveRadius => _radius * _scale;

  /// Whether the blob automatically resizes its radius to fit its container viewport.
  @Deprecated('Use style.shape.size is BlobSizeFit instead. Will be removed in 2.0.')
  bool get autoFit => _autoFit;

  /// Multiplier applied to half the minimum container dimension when [autoFit] is enabled.
  @Deprecated('Use style.shape.size instead. Will be removed in 2.0.')
  double get radiusFactor => _radiusFactor;

  // ── Legacy Dynamics & Physics Getters ─────────────────────────────────────

  /// Noise amplitude: how much the sphere surface is displaced.
  @Deprecated('Use style.motion.intensity instead. Will be removed in 2.0.')
  double get blobiness => _blobiness;

  /// Animation speed multiplier.
  @Deprecated('Use style.motion.speed instead. Will be removed in 2.0.')
  double get speed => _speed;

  /// Scale multiplier applied to particle dispersion on touch/tap.
  @Deprecated('Use style.interaction.sensitivity instead. Will be removed in 2.0.')
  double get tapScaleFactor => _tapScaleFactor;

  /// Multiplier for the touch interaction radius.
  @Deprecated('Use style.interaction.hoverRadius instead. Will be removed in 2.0.')
  double get touchRadiusFactor => _touchRadiusFactor;

  /// Damping factor applied each frame.
  @Deprecated('Use style.motion.inertia instead. Will be removed in 2.0.')
  double get dampingFactor => _dampingFactor;

  /// Constant background auto-rotation speed (Y-axis spin).
  @Deprecated('Use style.motion.spin instead. Will be removed in 2.0.')
  double get autoRotationSpeed => _autoRotationSpeed;

  /// Noise frequency multiplier.
  @Deprecated('Use style.shape.noiseFrequency instead. Will be removed in 2.0.')
  double get noiseFrequency => _noiseFrequency;

  /// The procedural noise deformation algorithm used to shape the blob.
  @Deprecated('Use style.shape.noise instead. Will be removed in 2.0.')
  BlobNoiseType get noiseType => _noiseType;

  /// User-defined procedural noise algorithm when [noiseType] is [BlobNoiseType.custom].
  @Deprecated('Use style.shape.noise instead. Will be removed in 2.0.')
  BlobCustomNoiseFunction? get customNoise => _customNoise;

  /// Perspective/3D depth camera distance.
  @Deprecated('Use style.shape.cameraDistance instead. Will be removed in 2.0.')
  double get viewDistance => _viewDistance;

  /// Whether hover interaction is enabled on mouse movement without clicking.
  @Deprecated('Use style.interaction.gestures instead. Will be removed in 2.0.')
  bool get hover => _hover;

  /// Whether pinch-to-scale two-finger zoom interaction is enabled.
  @Deprecated('Use style.interaction.gestures instead. Will be removed in 2.0.')
  bool get pinchToScale => _pinchToScale;

  /// Whether dragging/swiping rotates the blob in 3D.
  @Deprecated('Use style.interaction.gestures instead. Will be removed in 2.0.')
  bool get dragRotation => _dragRotation;

  /// Whether moving the mouse cursor without clicking rotates the blob in 3D.
  @Deprecated('Use style.interaction.gestures instead. Will be removed in 2.0.')
  bool get hoverRotation => _hoverRotation;

  // ── Legacy Color & Shader Getters ─────────────────────────────────────────

  /// Whether the color gradient cycles through a rainbow sequence.
  @Deprecated('Use BlobColors instead. Will be removed in 2.0.')
  bool get isRainbowMode => _isRainbowMode;

  /// Whether the colors animate dynamically across the blob or stay static.
  @Deprecated('Use style.colors.flow instead. Will be removed in 2.0.')
  bool get isColorAnimated => _isColorAnimated;

  /// Speed of color animation/wave motion.
  @Deprecated('Use style.colors.flow instead. Will be removed in 2.0.')
  double get colorAnimationSpeed => _colorAnimationSpeed;

  /// Wave distortion intensity applied to the color gradient.
  @Deprecated('Use style.colors.shimmer instead. Will be removed in 2.0.')
  double get waveIntensity => _waveIntensity;

  /// Optional runtime gradient override.
  @Deprecated('Use style.colors.gradient instead. Will be removed in 2.0.')
  Gradient? get gradient => _gradient;

  /// The canvas blend mode applied when drawing particle points.
  @Deprecated('Use style.colors.blendMode instead. Will be removed in 2.0.')
  BlendMode get blendMode => _blendMode;

  /// Current total X-axis rotation angle (pitch/tilt) in radians.
  @Deprecated('Read baseRotationX + dragRotationX instead.')
  double get rotationX => _baseRotationX + _dragRotationX;

  /// Current total Y-axis rotation angle (yaw/turn) in radians.
  @Deprecated('Read baseRotationY + dragRotationY instead.')
  double get rotationY => _baseRotationY + _dragRotationY;

  /// Base persistent X-axis rotation angle (pitch/tilt) in radians.
  @Deprecated('Use style.shape.initialRotation.x instead. Will be removed in 2.0.')
  double get baseRotationX => _baseRotationX;

  /// Base persistent Y-axis rotation angle (yaw/turn) in radians.
  @Deprecated('Use style.shape.initialRotation.y instead. Will be removed in 2.0.')
  double get baseRotationY => _baseRotationY;

  // ── Legacy Orientation Setters ────────────────────────────────────────────

  /// Dynamically sets the base orientation pitch angle (X-axis) in radians.
  @Deprecated(
      'Use `controller.shape = controller.shape.copyWith(...)` instead. Will be removed in 2.0.')
  void setRotationX(double value) {
    BlobDeprecation.method('setRotationX');
    if (_baseRotationX != value) {
      _baseRotationX = value;
      notifyListeners();
    }
  }

  /// Dynamically sets the base orientation yaw angle (Y-axis) in radians.
  @Deprecated(
      'Use `controller.shape = controller.shape.copyWith(...)` instead. Will be removed in 2.0.')
  void setRotationY(double value) {
    BlobDeprecation.method('setRotationY');
    if (_baseRotationY != value) {
      _baseRotationY = value;
      notifyListeners();
    }
  }

  /// Dynamically sets both orientation angles (pitch and yaw) in radians.
  @Deprecated(
      'Use `controller.shape = controller.shape.copyWith(...)` instead. Will be removed in 2.0.')
  void setRotation({double? x, double? y}) {
    BlobDeprecation.method('setRotation');
    bool changed = false;
    if (x != null && _baseRotationX != x) {
      _baseRotationX = x;
      changed = true;
    }
    if (y != null && _baseRotationY != y) {
      _baseRotationY = y;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  // ── Legacy Geometry Setters ───────────────────────────────────────────────

  /// Dynamically sets the sphere radius. Clamped to `[1.0, 5000.0]`.
  @Deprecated(
      'Use `controller.shape = controller.shape.copyWith(...)` instead. Will be removed in 2.0.')
  void setRadius(double value) {
    BlobDeprecation.method('setRadius');
    final clamped = value.clamp(1.0, 5000.0);
    if (_radius != clamped) {
      _radius = clamped;
      notifyListeners();
    }
  }

  /// Dynamically sets the point size of rendered particles. Clamped to `[0.1, 100.0]`.
  @Deprecated(
      'Use `controller.shape = controller.shape.copyWith(...)` instead. Will be removed in 2.0.')
  void setPointSize(double value) {
    BlobDeprecation.method('setPointSize');
    final clamped = value.clamp(0.1, 100.0);
    if (_pointSize != clamped) {
      _pointSize = clamped;
      notifyListeners();
    }
  }

  /// Dynamically sets the particle count. Clamped to `[10, 100000]`.
  @Deprecated(
      'Use `controller.shape = controller.shape.copyWith(...)` instead. Will be removed in 2.0.')
  void setParticleCount(int value) {
    BlobDeprecation.method('setParticleCount');
    final clamped = value.clamp(10, 100000);
    if (_particleCount != clamped) {
      _particleCount = clamped;
      notifyListeners();
    }
  }

  /// Sets whether temporal interleaving is enabled on Flutter Web.
  @Deprecated(
      'Use `controller.performance = controller.performance.copyWith(...)` instead. Will be removed in 2.0.')
  void setWebTemporalInterleaving(bool value) {
    BlobDeprecation.method('setWebTemporalInterleaving');
    if (_webTemporalInterleaving != value) {
      _webTemporalInterleaving = value;
      notifyListeners();
    }
  }

  /// Sets the maximum particle cap for Flutter Web.
  @Deprecated(
      'Use `controller.performance = controller.performance.copyWith(...)` instead. Will be removed in 2.0.')
  void setMaxWebParticles(int? value) {
    BlobDeprecation.method('setMaxWebParticles');
    assert(
      value == null || value > 0,
      "BlobController: 'maxWebParticles' must be positive or null (received $value). "
      'Example fix: controller.setMaxWebParticles(3000).',
    );
    if (_maxWebParticles != value) {
      _maxWebParticles = value;
      notifyListeners();
    }
  }

  /// Sets whether temporal interleaving is enabled.
  @Deprecated(
      'Use `controller.performance = controller.performance.copyWith(...)` instead. Will be removed in 2.0.')
  void setIsComplex(bool value) {
    BlobDeprecation.method('setIsComplex');
    if (_isComplex != value) {
      _isComplex = value;
      notifyListeners();
    }
  }

  /// Sets whether depth sorting is enabled.
  @Deprecated(
      'Use `controller.performance = controller.performance.copyWith(...)` instead. Will be removed in 2.0.')
  void setEnableDepthSort(bool value) {
    BlobDeprecation.method('setEnableDepthSort');
    if (_enableDepthSort != value) {
      _enableDepthSort = value;
      notifyListeners();
    }
  }

  /// Sets whether depth-cueing is enabled.
  @Deprecated(
      'Use `controller.shape = controller.shape.copyWith(...)` instead. Will be removed in 2.0.')
  void setEnableDepthCueing(bool value) {
    BlobDeprecation.method('setEnableDepthCueing');
    if (_enableDepthCueing != value) {
      _enableDepthCueing = value;
      notifyListeners();
    }
  }

  /// Sets the depth-cueing factor. Clamped to `[0.0, 1.0]`.
  @Deprecated(
      'Use `controller.shape = controller.shape.copyWith(...)` instead. Will be removed in 2.0.')
  void setDepthCueingFactor(double value) {
    BlobDeprecation.method('setDepthCueingFactor');
    final clamped = value.clamp(0.0, 1.0);
    if (_depthCueingFactor != clamped) {
      _depthCueingFactor = clamped;
      notifyListeners();
    }
  }

  /// Sets the frame rate ceiling.
  @Deprecated(
      'Use `controller.performance = controller.performance.copyWith(...)` instead. Will be removed in 2.0.')
  void setMaxFps(int? value) {
    BlobDeprecation.method('setMaxFps');
    assert(
      value == null || value > 0,
      "BlobController: 'maxFps' must be positive or null (received $value). "
      'Example fix: controller.setMaxFps(30).',
    );
    if (_maxFps != value) {
      _maxFps = value;
      notifyListeners();
    }
  }

  /// Dynamically sets the scale multiplier. Clamped within `[minScale, maxScale]`.
  @Deprecated('Use zoomTo instead. Will be removed in 2.0.')
  void setScale(double value) {
    BlobDeprecation.method('setScale');
    final clamped = value.clamp(_minScale, _maxScale);
    if (_scale != clamped) {
      _scale = clamped;
      notifyListeners();
    }
  }

  /// Configures the minimum and maximum allowable scale limits.
  @Deprecated(
      'Use `controller.interaction = controller.interaction.copyWith(...)` instead. Will be removed in 2.0.')
  void setScaleLimits({double? minScale, double? maxScale}) {
    BlobDeprecation.method('setScaleLimits');
    final double effectiveMin = minScale ?? _minScale;
    final double effectiveMax = maxScale ?? _maxScale;

    assert(() {
      if (!BlobController.debugEnableAssertsInSetScaleLimits) return true;
      assert(
        effectiveMin > 0.0,
        "BlobController.setScaleLimits: 'minScale' must be > 0.0 (received $effectiveMin). "
        'Example fix: setScaleLimits(minScale: 0.1, maxScale: 10.0).',
      );
      assert(
        effectiveMin <= effectiveMax,
        "BlobController.setScaleLimits: 'minScale' ($effectiveMin) must be <= 'maxScale' ($effectiveMax). "
        'Example fix: setScaleLimits(minScale: 0.1, maxScale: 10.0).',
      );
      return true;
    }());

    if (effectiveMin <= 0.0 || effectiveMin > effectiveMax) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: ArgumentError(
          "BlobController.setScaleLimits received invalid arguments: "
          "minScale=$effectiveMin, maxScale=$effectiveMax. "
          "Requires minScale > 0.0 and minScale <= maxScale. "
          "Call was ignored.",
        ),
        library: 'blob_flutter',
        context:
            ErrorDescription('while calling BlobController.setScaleLimits'),
      ));
      return;
    }

    bool changed = false;
    if (minScale != null && minScale != _minScale) {
      _minScale = minScale;
      changed = true;
    }
    if (maxScale != null && maxScale >= _minScale && maxScale != _maxScale) {
      _maxScale = maxScale;
      changed = true;
    }
    if (changed) {
      _scale = _scale.clamp(_minScale, _maxScale);
      notifyListeners();
    }
  }

  /// Dynamically sets the center pixel offset translation.
  @Deprecated(
      'Use `controller.shape = controller.shape.copyWith(...)` instead. Will be removed in 2.0.')
  void setCenterOffset(Offset value) {
    BlobDeprecation.method('setCenterOffset');
    if (_centerOffset != value) {
      _centerOffset = value;
      notifyListeners();
    }
  }

  /// Dynamically sets the viewport alignment.
  @Deprecated(
      'Use `controller.shape = controller.shape.copyWith(...)` instead. Will be removed in 2.0.')
  void setAlignment(Alignment value) {
    BlobDeprecation.method('setAlignment');
    if (_alignment != value) {
      _alignment = value;
      notifyListeners();
    }
  }

  /// Enables or disables pinch-to-scale gesture handling.
  @Deprecated(
      'Use `controller.interaction = controller.interaction.copyWith(...)` instead. Will be removed in 2.0.')
  void setPinchToScale(bool value) {
    BlobDeprecation.method('setPinchToScale');
    if (_pinchToScale != value) {
      _pinchToScale = value;
      notifyListeners();
    }
  }

  /// Enables or disables automatic responsive radius calculation based on container bounds.
  @Deprecated(
      'Use `controller.shape = controller.shape.copyWith(...)` instead. Will be removed in 2.0.')
  void setAutoFit(bool value) {
    BlobDeprecation.method('setAutoFit');
    if (_autoFit != value) {
      _autoFit = value;
      notifyListeners();
    }
  }

  /// Sets the responsive radius multiplier when [autoFit] is enabled. Clamped to `[0.05, 2.0]`.
  @Deprecated(
      'Use `controller.shape = controller.shape.copyWith(...)` instead. Will be removed in 2.0.')
  void setRadiusFactor(double value) {
    BlobDeprecation.method('setRadiusFactor');
    final clamped = value.clamp(0.05, 2.0);
    if (_radiusFactor != clamped) {
      _radiusFactor = clamped;
      notifyListeners();
    }
  }

  // ── Legacy Dynamics & Physics Setters ─────────────────────────────────────

  /// Sets the noise amplitude. Clamped to `[0.0, 5.0]`.
  @Deprecated(
      'Use `controller.motion = controller.motion.copyWith(...)` instead. Will be removed in 2.0.')
  void setBlobiness(double value) {
    BlobDeprecation.method('setBlobiness');
    final clamped = value.clamp(0.0, 5.0);
    if (_blobiness != clamped) {
      _blobiness = clamped;
      notifyListeners();
    }
  }

  /// Sets the animation speed multiplier. Clamped to `[0.0, 10.0]`.
  @Deprecated(
      'Use `controller.motion = controller.motion.copyWith(...)` instead. Will be removed in 2.0.')
  void setSpeed(double value) {
    BlobDeprecation.method('setSpeed');
    final clamped = value.clamp(0.0, 10.0);
    if (_speed != clamped) {
      _speed = clamped;
      notifyListeners();
    }
  }

  /// Sets the tap scale factor. Clamped to be non-negative.
  @Deprecated(
      'Use `controller.interaction = controller.interaction.copyWith(...)` instead. Will be removed in 2.0.')
  void setTapScaleFactor(double value) {
    BlobDeprecation.method('setTapScaleFactor');
    final clamped = value.clamp(0.0, double.infinity);
    if (_tapScaleFactor != clamped) {
      _tapScaleFactor = clamped;
      notifyListeners();
    }
  }

  /// Sets the touch interaction radius multiplier. Clamped to `[0.1, 10.0]`.
  @Deprecated(
      'Use `controller.interaction = controller.interaction.copyWith(...)` instead. Will be removed in 2.0.')
  void setTouchRadiusFactor(double value) {
    BlobDeprecation.method('setTouchRadiusFactor');
    final clamped = value.clamp(0.1, 10.0);
    if (_touchRadiusFactor != clamped) {
      _touchRadiusFactor = clamped;
      notifyListeners();
    }
  }

  /// Sets the damping factor dynamically. Clamped to `[0.0, 1.0]`.
  @Deprecated(
      'Use `controller.motion = controller.motion.copyWith(...)` instead. Will be removed in 2.0.')
  void setDampingFactor(double value) {
    BlobDeprecation.method('setDampingFactor');
    final clamped = value.clamp(0.0, 1.0);
    if (_dampingFactor != clamped) {
      _dampingFactor = clamped;
      notifyListeners();
    }
  }

  /// Sets the background auto-rotation speed. Clamped to `[-3.0, 3.0]`.
  @Deprecated(
      'Use `controller.motion = controller.motion.copyWith(...)` instead. Will be removed in 2.0.')
  void setAutoRotationSpeed(double value) {
    BlobDeprecation.method('setAutoRotationSpeed');
    final clamped = value.clamp(-3.0, 3.0);
    if (_autoRotationSpeed != clamped) {
      _autoRotationSpeed = clamped;
      notifyListeners();
    }
  }

  /// Sets the noise frequency multiplier. Clamped to `[0.1, 5.0]`.
  @Deprecated(
      'Use `controller.shape = controller.shape.copyWith(...)` instead. Will be removed in 2.0.')
  void setNoiseFrequency(double value) {
    BlobDeprecation.method('setNoiseFrequency');
    final clamped = value.clamp(0.1, 5.0);
    if (_noiseFrequency != clamped) {
      _noiseFrequency = clamped;
      notifyListeners();
    }
  }

  /// Sets the procedural noise deformation algorithm used to shape the blob.
  @Deprecated(
      'Use `controller.shape = controller.shape.copyWith(...)` instead. Will be removed in 2.0.')
  void setNoiseType(BlobNoiseType value) {
    BlobDeprecation.method('setNoiseType');
    if (_noiseType != value) {
      _noiseType = value;
      notifyListeners();
    }
  }

  /// Sets the custom procedural noise function and optionally switches [noiseType]
  /// to [BlobNoiseType.custom].
  @Deprecated(
      'Use `controller.shape = controller.shape.copyWith(...)` instead. Will be removed in 2.0.')
  void setCustomNoise(BlobCustomNoiseFunction? value,
      {bool switchToCustom = true}) {
    BlobDeprecation.method('setCustomNoise');
    if (_customNoise != value ||
        (switchToCustom && _noiseType != BlobNoiseType.custom)) {
      _customNoise = value;
      if (switchToCustom && value != null) {
        _noiseType = BlobNoiseType.custom;
      }
      notifyListeners();
    }
  }

  /// Sets the perspective camera distance. Clamped to `[0.8, 5.0]`.
  @Deprecated(
      'Use `controller.shape = controller.shape.copyWith(...)` instead. Will be removed in 2.0.')
  void setViewDistance(double value) {
    BlobDeprecation.method('setViewDistance');
    final clamped = value.clamp(0.8, 5.0);
    if (_viewDistance != clamped) {
      _viewDistance = clamped;
      notifyListeners();
    }
  }

  /// Sets whether the color gradient cycles through a rainbow sequence.
  @Deprecated(
      'Use `controller.colors = controller.colors.copyWith(...)` instead. Will be removed in 2.0.')
  void setIsRainbowMode(bool value) {
    BlobDeprecation.method('setIsRainbowMode');
    if (_isRainbowMode != value) {
      _isRainbowMode = value;
      notifyListeners();
    }
  }

  /// Sets whether the color gradient is animated or static.
  @Deprecated(
      'Use `controller.colors = controller.colors.copyWith(...)` instead. Will be removed in 2.0.')
  void setIsColorAnimated(bool value) {
    BlobDeprecation.method('setIsColorAnimated');
    if (_isColorAnimated != value) {
      _isColorAnimated = value;
      notifyListeners();
    }
  }

  /// Sets the color animation speed. Clamped to `[0.0, 10.0]`.
  @Deprecated(
      'Use `controller.colors = controller.colors.copyWith(...)` instead. Will be removed in 2.0.')
  void setColorAnimationSpeed(double value) {
    BlobDeprecation.method('setColorAnimationSpeed');
    final clamped = value.clamp(0.0, 10.0);
    if (_colorAnimationSpeed != clamped) {
      _colorAnimationSpeed = clamped;
      notifyListeners();
    }
  }

  /// Sets the wave distortion intensity. Clamped to `[0.0, 5.0]`.
  @Deprecated(
      'Use `controller.colors = controller.colors.copyWith(...)` instead. Will be removed in 2.0.')
  void setWaveIntensity(double value) {
    BlobDeprecation.method('setWaveIntensity');
    final clamped = value.clamp(0.0, 5.0);
    if (_waveIntensity != clamped) {
      _waveIntensity = clamped;
      notifyListeners();
    }
  }

  /// Dynamically changes the gradient at runtime.
  @Deprecated(
      'Use `controller.colors = controller.colors.copyWith(...)` instead. Will be removed in 2.0.')
  void setGradient(Gradient? value) {
    BlobDeprecation.method('setGradient');
    if (_gradient != value) {
      _gradient = value;
      notifyListeners();
    }
  }

  /// Sets the canvas blend mode applied when rendering particles.
  @Deprecated(
      'Use `controller.colors = controller.colors.copyWith(...)` instead. Will be removed in 2.0.')
  void setBlendMode(BlendMode value) {
    BlobDeprecation.method('setBlendMode');
    if (_blendMode != value) {
      _blendMode = value;
      notifyListeners();
    }
  }

  /// Sets whether hover interaction is enabled on mouse movement without clicking.
  @Deprecated(
      'Use `controller.interaction = controller.interaction.copyWith(...)` instead. Will be removed in 2.0.')
  void setHover(bool value) {
    BlobDeprecation.method('setHover');
    if (_hover != value) {
      _hover = value;
      notifyListeners();
    }
  }

  /// Alias for [setHover].
  @Deprecated(
      'Use `controller.interaction = controller.interaction.copyWith(...)` instead. Will be removed in 2.0.')
  void setIsHoverEnabled(bool value) {
    BlobDeprecation.method('setIsHoverEnabled');
    BlobDeprecation.silently(() => setHover(value));
  }

  /// Sets whether dragging/swiping rotates the blob in 3D.
  @Deprecated(
      'Use `controller.interaction = controller.interaction.copyWith(...)` instead. Will be removed in 2.0.')
  void setDragRotation(bool value) {
    BlobDeprecation.method('setDragRotation');
    if (_dragRotation != value) {
      _dragRotation = value;
      notifyListeners();
    }
  }

  /// Sets whether moving the mouse cursor without clicking rotates the blob in 3D.
  @Deprecated(
      'Use `controller.interaction = controller.interaction.copyWith(...)` instead. Will be removed in 2.0.')
  void setHoverRotation(bool value) {
    BlobDeprecation.method('setHoverRotation');
    if (_hoverRotation != value) {
      _hoverRotation = value;
      notifyListeners();
    }
  }
}
