import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'blob_audio.dart';
import 'blob_deprecation.dart';
import 'blob_math.dart';
import 'blob_noise_type.dart';
import 'blob_style.dart';

const String _kLegacyParam =
    'Pass `style: BlobStyle(...)` instead. Will be removed in 2.0.';

/// Marks a `maxWebParticles` argument that was not passed (null means "no cap").
const int _kUnsetInt = -1;

/// Drives a [BlobFlutter] from code: its style, playback, zoom and audio.
///
/// The configuration is an immutable [BlobStyle] that can be read, replaced
/// group by group, or animated:
///
/// ```dart
/// final blob = BlobController(style: BlobStyle.calm);
/// blob.motion = blob.motion.copyWith(speed: 2.0);   // change one group
/// blob.performance = BlobPerformance.battery;
/// await blob.animateTo(BlobStyle.neon);             // smooth transition
/// blob.pause();                                     // runtime control
/// ```
///
/// Pass it to the widget with `BlobFlutter(controller: blob)`; the controller
/// is then the single source of truth for the configuration. Follows the
/// [ChangeNotifier] contract: call [dispose] when a controller you created is
/// no longer needed.
class BlobController extends ChangeNotifier {
  // ── Geometry & Topology ───────────────────────────────────────────────────
  double _radius = 150.0;
  double _pointSize = 2.0;
  int _particleCount = 5000;
  double _scale = 1.0;
  double _minScale = 0.1;
  double _maxScale = 10.0;
  Offset _centerOffset = Offset.zero;
  Alignment _alignment = Alignment.center;
  bool _autoFit = false;
  double _radiusFactor = 0.85;
  bool _webTemporalInterleaving = true;
  int? _maxWebParticles = 3000;
  bool _isComplex = false;
  bool _enableDepthSort = true;
  bool _enableDepthCueing = true;
  double _depthCueingFactor = 0.4;
  int? _maxFps;
  BlobPerformanceOverride? _web;
  bool _adaptive = false;
  bool _interactive = true;

  /// Test hook to simulate Flutter Web environment in unit tests.
  @visibleForTesting
  static bool debugOverrideIsWeb = false;

  // ── Dynamics & Noise ──────────────────────────────────────────────────────
  double _blobiness = 1.0;
  double _speed = 1.0;
  double _dispersion = 0.0;
  final BlobAudioState _audio = BlobAudioState(clock: debugAudioClock);
  double _dampingFactor = 0.92;
  double _autoRotationSpeed = 0.5;
  double _noiseFrequency = 1.0;
  BlobNoiseType _noiseType = BlobNoiseType.harmonic;
  BlobCustomNoiseFunction? _customNoise;
  double _viewDistance = 2.0;

  // ── Touch & Interaction ───────────────────────────────────────────────────
  double _tapScaleFactor = 0.4;
  double _touchRadiusFactor = 0.3;
  bool _hover = false;
  bool _pinchToScale = true;
  bool _dragRotation = false;
  bool _hoverRotation = false;

  // ── Color & Shaders ───────────────────────────────────────────────────────
  bool _isRainbowMode = false;
  bool _isColorAnimated = true;
  double _colorAnimationSpeed = 1.0;
  double _waveIntensity = 1.0;
  Gradient? _gradient;
  BlendMode _blendMode = BlendMode.srcOver;

  // ── Playback State ────────────────────────────────────────────────────────
  bool _isPaused = false;
  final ValueNotifier<BlobStats> _statsNotifier =
      ValueNotifier<BlobStats>(BlobStats.empty);

  /// Listenable stream of real-time rendering statistics.
  ValueListenable<BlobStats> get stats => _statsNotifier;

  /// Whether any listeners are actively observing [stats].
  bool get hasStatsListeners => _statsNotifier.hasListeners;

  /// Internal hook for [BlobFlutter] to update the stats listenable.
  @internal
  void updateStats(BlobStats value) {
    _statsNotifier.value = value;
  }

  // ── Orientation / Rotation Angles ──────────────────────────────────────────
  double _baseRotationX = 0.0;
  double _baseRotationY = 0.0;
  double _dragRotationX = 0.0;
  double _dragRotationY = 0.0;

  /// The configuration a plain `BlobController()` starts with: the library
  /// defaults, with pinch-to-zoom enabled as in earlier releases.
  static const BlobStyle _defaultStyle =
      BlobStyle(interaction: BlobInteraction(zoom: true));

  /// Creates a controller for a [BlobFlutter].
  ///
  /// Pass the configuration as a [style]; runtime state ([isPaused], [scale],
  /// [dispersion]) is set separately:
  ///
  /// ```dart
  /// final blob = BlobController(style: BlobStyle.calm);
  /// ```
  ///
  /// The per-property parameters are deprecated; when given, they override
  /// the matching part of [style].
  BlobController({
    BlobStyle? style,
    bool isPaused = false,
    double scale = 1.0,
    double dispersion = 0.0,
    @Deprecated(_kLegacyParam) double? radius,
    @Deprecated(_kLegacyParam) double? pointSize,
    @Deprecated(_kLegacyParam) int? particleCount,
    @Deprecated(_kLegacyParam) double? speed,
    @Deprecated(_kLegacyParam) double? minScale,
    @Deprecated(_kLegacyParam) double? maxScale,
    @Deprecated(_kLegacyParam) Offset? centerOffset,
    @Deprecated(_kLegacyParam) Alignment? alignment,
    @Deprecated(_kLegacyParam) double? dampingFactor,
    @Deprecated(_kLegacyParam) double? tapScaleFactor,
    @Deprecated(_kLegacyParam) double? touchRadiusFactor,
    @Deprecated(_kLegacyParam) double? autoRotationSpeed,
    @Deprecated(_kLegacyParam) double? blobiness,
    @Deprecated(_kLegacyParam) double? noiseFrequency,
    @Deprecated(_kLegacyParam) double? viewDistance,
    @Deprecated(_kLegacyParam) double? rotationX,
    @Deprecated(_kLegacyParam) double? rotationY,
    @Deprecated(_kLegacyParam) bool? hover,
    @Deprecated(_kLegacyParam) bool? isColorAnimated,
    @Deprecated(_kLegacyParam) double? colorAnimationSpeed,
    @Deprecated(_kLegacyParam) double? waveIntensity,
    @Deprecated(_kLegacyParam) bool? pinchToScale,
    @Deprecated(_kLegacyParam) bool? dragRotation,
    @Deprecated(_kLegacyParam) bool? hoverRotation,
    @Deprecated(_kLegacyParam) BlobNoiseType? noiseType,
    @Deprecated(_kLegacyParam) BlobCustomNoiseFunction? customNoise,
    @Deprecated(_kLegacyParam) Gradient? gradient,
    @Deprecated(_kLegacyParam) BlendMode? blendMode,
    @Deprecated(_kLegacyParam) bool? autoFit,
    @Deprecated(_kLegacyParam) double? radiusFactor,
    @Deprecated(_kLegacyParam) bool? webTemporalInterleaving,
    @Deprecated(_kLegacyParam) bool? isComplex,
    @Deprecated(_kLegacyParam) bool? enableDepthSort,
    @Deprecated(_kLegacyParam) bool? enableDepthCueing,
    @Deprecated(_kLegacyParam) double? depthCueingFactor,
    @Deprecated(_kLegacyParam) int? maxFps,
    @Deprecated(_kLegacyParam) int? maxWebParticles = _kUnsetInt,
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
        minScale ?? (style ?? _defaultStyle).interaction.minZoom;
    final double effectiveMax =
        maxScale ?? (style ?? _defaultStyle).interaction.maxZoom;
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

    _assignStyle(style ?? _defaultStyle);
    // Without a style, a missing gradient means "use the widget's gradient".
    _gradient = gradient ?? style?.colors.gradient;
    if (radius != null) _radius = radius;
    if (pointSize != null) _pointSize = pointSize;
    if (particleCount != null) _particleCount = particleCount;
    if (speed != null) _speed = speed;
    if (minScale != null) _minScale = minScale;
    if (maxScale != null) _maxScale = maxScale;
    if (centerOffset != null) _centerOffset = centerOffset;
    if (alignment != null) _alignment = alignment;
    if (dampingFactor != null) _dampingFactor = dampingFactor;
    if (tapScaleFactor != null) _tapScaleFactor = tapScaleFactor;
    if (touchRadiusFactor != null) _touchRadiusFactor = touchRadiusFactor;
    if (autoRotationSpeed != null) _autoRotationSpeed = autoRotationSpeed;
    if (blobiness != null) _blobiness = blobiness;
    if (noiseFrequency != null) _noiseFrequency = noiseFrequency;
    if (viewDistance != null) _viewDistance = viewDistance;
    if (rotationX != null) _baseRotationX = rotationX;
    if (rotationY != null) _baseRotationY = rotationY;
    if (hover != null) _hover = hover;
    if (isColorAnimated != null) _isColorAnimated = isColorAnimated;
    if (colorAnimationSpeed != null) _colorAnimationSpeed = colorAnimationSpeed;
    if (waveIntensity != null) _waveIntensity = waveIntensity;
    if (pinchToScale != null) _pinchToScale = pinchToScale;
    if (dragRotation != null) _dragRotation = dragRotation;
    if (hoverRotation != null) _hoverRotation = hoverRotation;
    if (noiseType != null) _noiseType = noiseType;
    if (customNoise != null) _customNoise = customNoise;
    if (blendMode != null) _blendMode = blendMode;
    if (autoFit != null) _autoFit = autoFit;
    if (radiusFactor != null) _radiusFactor = radiusFactor;
    if (webTemporalInterleaving != null) {
      _webTemporalInterleaving = webTemporalInterleaving;
    }
    if (isComplex != null) _isComplex = isComplex;
    if (enableDepthSort != null) _enableDepthSort = enableDepthSort;
    if (enableDepthCueing != null) _enableDepthCueing = enableDepthCueing;
    if (depthCueingFactor != null) _depthCueingFactor = depthCueingFactor;
    if (maxFps != null) _maxFps = maxFps;
    if (maxWebParticles != _kUnsetInt) _maxWebParticles = maxWebParticles;
    _isPaused = isPaused;
    _scale = scale;
    _dispersion = dispersion;
  }

  // ── Style, Batching & Animation ───────────────────────────────────────────

  BlobStyle? _styleCache;
  int _batchDepth = 0;
  bool _hasPendingNotification = false;
  Ticker? _animationTicker;
  _BlobStyleAnimation? _animation;

  /// The current configuration as an immutable [BlobStyle].
  ///
  /// Runtime state ([isPaused], [scale], drag inertia and [dispersion]) is not
  /// part of the style.
  BlobStyle get style => _styleCache ??= BlobStyle(
        shape: BlobShape(
          size: _autoFit
              ? BlobSize.fit(factor: _radiusFactor)
              : BlobSize.fixed(_radius),
          particleCount: _particleCount,
          particleSize: _pointSize,
          noise: BlobNoise.fromType(_noiseType, _customNoise),
          noiseFrequency: _noiseFrequency,
          depthCueing: _enableDepthCueing ? _depthCueingFactor : 0.0,
          cameraDistance: _viewDistance,
          alignment: _alignment,
          offset: _centerOffset,
          initialRotation: BlobRotation(x: _baseRotationX, y: _baseRotationY),
        ),
        motion: BlobMotion(
          speed: _speed,
          intensity: _blobiness,
          spin: _autoRotationSpeed,
          inertia: _dampingFactor,
        ),
        colors: BlobColors(
          gradient: _gradient ?? BlobColors.defaultGradient,
          flow: _isColorAnimated ? _colorAnimationSpeed : 0.0,
          shimmer: _waveIntensity,
          isRainbow: _isRainbowMode,
          blendMode: _blendMode,
        ),
        interaction: BlobInteraction(
          enabled: _interactive,
          rotate: _dragRotation,
          zoom: _pinchToScale,
          hover: _hover,
          tilt: _hoverRotation,
          strength: _tapScaleFactor,
          reach: _touchRadiusFactor,
          minZoom: _minScale,
          maxZoom: _maxScale,
        ),
        performance: BlobPerformance(
          maxFps: _maxFps,
          interleave: _isComplex,
          depthEffects: _enableDepthSort,
          web: _web,
          webMaxParticles: _maxWebParticles,
          webInterleave: _webTemporalInterleaving,
          adaptive: _adaptive,
        ),
      );

  /// Replaces the whole configuration, notifying listeners once.
  ///
  /// Stops a running [animateTo]. The current [scale] is re-clamped to the new
  /// zoom limits.
  set style(BlobStyle value) {
    stopAnimation();
    _applyStyle(value);
  }

  /// Geometry of the blob. Assigning replaces only this group:
  /// `blob.shape = blob.shape.copyWith(particleCount: 3000)`.
  BlobShape get shape => style.shape;
  set shape(BlobShape value) => style = style.copyWith(shape: value);

  /// Animation of the blob: `blob.motion = blob.motion.copyWith(speed: 2)`.
  BlobMotion get motion => style.motion;
  set motion(BlobMotion value) => style = style.copyWith(motion: value);

  /// Coloring of the blob: `blob.colors = BlobColors.linear([a, b])`.
  BlobColors get colors => style.colors;
  set colors(BlobColors value) => style = style.copyWith(colors: value);

  /// Gestures the blob reacts to: `blob.interaction = BlobInteraction.full`.
  BlobInteraction get interaction => style.interaction;
  set interaction(BlobInteraction value) =>
      style = style.copyWith(interaction: value);

  /// Performance trade-offs: `blob.performance = BlobPerformance.battery`.
  BlobPerformance get performance => style.performance;
  set performance(BlobPerformance value) =>
      style = style.copyWith(performance: value);

  void _applyStyle(BlobStyle value) {
    if (value == style) return;
    _assignStyle(value);
    notifyListeners();
  }

  void _assignStyle(BlobStyle value) {
    final shape = value.shape;
    _particleCount = shape.particleCount;
    switch (shape.size) {
      case BlobSizeFixed(:final radius):
        _autoFit = false;
        _radius = radius;
      case BlobSizeFit(:final factor):
        _autoFit = true;
        _radiusFactor = factor;
    }
    _pointSize = shape.particleSize;
    _noiseType = shape.noise.type;
    // A function kept for a later switch to custom noise survives styles that
    // use a built-in algorithm.
    if (shape.noise.function != null) _customNoise = shape.noise.function;
    _noiseFrequency = shape.noiseFrequency;
    _enableDepthCueing = shape.depthCueing > 0.0;
    if (shape.depthCueing > 0.0) _depthCueingFactor = shape.depthCueing;
    _viewDistance = shape.cameraDistance;
    _alignment = shape.alignment;
    _centerOffset = shape.offset;
    _baseRotationX = shape.initialRotation.x;
    _baseRotationY = shape.initialRotation.y;

    final motion = value.motion;
    _speed = motion.speed;
    _blobiness = motion.intensity;
    _autoRotationSpeed = motion.spin;
    _dampingFactor = motion.inertia;

    final colors = value.colors;
    _gradient = colors.gradient;
    _isColorAnimated = colors.flow > 0.0;
    if (colors.flow > 0.0) _colorAnimationSpeed = colors.flow;
    _waveIntensity = colors.shimmer;
    _isRainbowMode = colors.isRainbow;
    _blendMode = colors.blendMode;

    final interaction = value.interaction;
    _interactive = interaction.enabled;
    _dragRotation = interaction.rotate;
    _pinchToScale = interaction.zoom;
    _hover = interaction.hover;
    _hoverRotation = interaction.tilt;
    _tapScaleFactor = interaction.strength;
    _touchRadiusFactor = interaction.reach;
    _minScale = interaction.minZoom;
    _maxScale = interaction.maxZoom;
    _scale = _scale.clamp(_minScale, _maxScale);

    final performance = value.performance;
    _maxFps = performance.maxFps;
    _isComplex = performance.interleave;
    _enableDepthSort = performance.depthEffects;
    _web = performance.web;
    _maxWebParticles = performance.webMaxParticles;
    _webTemporalInterleaving = performance.webInterleave;
    _adaptive = performance.adaptive;
  }

  /// Runs [changes] and notifies listeners at most once afterwards.
  ///
  /// Use it to change several groups together, e.g. so a paused blob renders
  /// one static frame instead of one per change:
  ///
  /// ```dart
  /// blob.update((b) {
  ///   b.motion = b.motion.copyWith(speed: 2.0);
  ///   b.colors = BlobColors.linear([Colors.orange, Colors.pink]);
  /// });
  /// ```
  void update(void Function(BlobController controller) changes) {
    _batchDepth++;
    try {
      changes(this);
    } finally {
      _batchDepth--;
      if (_batchDepth == 0 && _hasPendingNotification) {
        _hasPendingNotification = false;
        super.notifyListeners();
      }
    }
  }

  @override
  void notifyListeners() {
    _styleCache = null;
    if (_batchDepth > 0) {
      _hasPendingNotification = true;
      return;
    }
    super.notifyListeners();
  }

  /// Whether an [animateTo] transition is running.
  bool get isAnimating => _animation != null;

  /// Smoothly transitions the configuration to [target].
  ///
  /// Numeric values, colors and gradients are interpolated with [curve];
  /// discrete values switch halfway (see [BlobStyle.lerp]). The returned
  /// future completes when the transition finishes or is interrupted by
  /// another [animateTo], [stopAnimation], assigning [style], or [dispose].
  ///
  /// Requires the Flutter bindings (always available inside an app).
  Future<void> animateTo(
    BlobStyle target, {
    Duration duration = const Duration(milliseconds: 400),
    Curve curve = Curves.easeInOut,
  }) {
    stopAnimation();
    if (duration <= Duration.zero) {
      _applyStyle(target);
      return Future<void>.value();
    }
    final animation = _BlobStyleAnimation(style, target, duration, curve);
    _animation = animation;
    final ticker = _animationTicker ??=
        Ticker(_onAnimationTick, debugLabel: 'BlobController.animateTo');
    ticker.start();
    return animation.completer.future;
  }

  void _onAnimationTick(Duration elapsed) {
    final animation = _animation;
    if (animation == null) return;
    final double progress =
        elapsed.inMicroseconds / animation.duration.inMicroseconds;
    if (progress >= 1.0) {
      _applyStyle(animation.to);
      stopAnimation();
      return;
    }
    _applyStyle(BlobStyle.lerp(
      animation.from,
      animation.to,
      animation.curve.transform(progress),
    ));
  }

  /// Test hook to invoke the animation tick callback directly.
  @visibleForTesting
  void debugOnAnimationTick(Duration elapsed) => _onAnimationTick(elapsed);

  /// Stops a running [animateTo], leaving the configuration where it is.
  void stopAnimation() {
    final animation = _animation;
    if (animation == null) return;
    _animation = null;
    _animationTicker?.stop();
    if (!animation.completer.isCompleted) animation.completer.complete();
  }

  @override
  void dispose() {
    stopAnimation();
    _animationTicker?.dispose();
    _animationTicker = null;
    _statsNotifier.dispose();
    super.dispose();
  }

  // ── Geometry Getters ──────────────────────────────────────────────────────

  /// Base sphere radius in logical pixels.
  double get radius => _radius;

  /// Rendered size of each particle point in logical pixels.
  double get pointSize => _pointSize;

  /// Total number of 3D particles distributed on the sphere.
  int get particleCount => _particleCount;

  /// Effective particle count taking into account web budget constraints.
  ///
  /// On Flutter Web (`kIsWeb`), returns `min(particleCount, maxWebParticles)`
  /// if [maxWebParticles] is non-null. On Native platforms, returns [particleCount].
  int get effectiveParticleCount {
    int count = _particleCount;
    if ((kIsWeb || debugOverrideIsWeb) &&
        _maxWebParticles != null &&
        _maxWebParticles! > 0) {
      count = math.min(count, _maxWebParticles!);
    }
    return count;
  }

  /// Whether the blob steps down quality on slow devices
  /// ([BlobPerformance.adaptive]).
  bool get adaptive => _adaptive;

  /// Whether the blob reacts to pointers ([BlobInteraction.enabled]).
  bool get interactive => _interactive;

  /// Whether temporal interleaving is enabled on Flutter Web to alternate particle updates
  /// across successive frames for smooth 60 FPS performance on single-threaded JavaScript.
  bool get webTemporalInterleaving => _webTemporalInterleaving;

  /// Maximum particle cap automatically enforced when running on Flutter Web.
  ///
  /// Prevents single-threaded JavaScript main event loop lockups when high particle counts
  /// (e.g. 5,000 to 10,000) are configured for native platforms. Set to `null` to disable capping.
  int? get maxWebParticles => _maxWebParticles;

  /// Whether temporal interleaving / striding across frames is enabled.
  ///
  /// When `true`, particle projection is interleaved across alternating frames
  /// (even and odd strides) to cut CPU computation time in half.
  /// When `false` (default), all particles are computed fully on every frame.
  bool get isComplex => _isComplex;

  /// Whether depth sorting (Painter's algorithm: back-to-front rendering) is enabled.
  /// When `true` (default), particles are sorted by their 3D depth (Z) so that
  /// foreground particles properly occlude background particles.
  bool get enableDepthSort => _enableDepthSort;

  /// Whether depth-cueing (size attenuation across depth slices) is enabled.
  /// When `true` (default), distant particles appear smaller and nearer particles appear larger.
  bool get enableDepthCueing => _enableDepthCueing;

  /// Intensity of depth-cueing perspective scaling. Range: `[0.0, 1.0]`. Default: 0.4.
  double get depthCueingFactor => _depthCueingFactor;

  /// Whether depth sorting actually runs each frame.
  ///
  /// Particle colors are derived from screen position by the shader, so the
  /// draw order is only visible when depth-cueing varies point sizes. Sorting
  /// is therefore skipped unless both [enableDepthSort] and [enableDepthCueing]
  /// are enabled, saving a full pass over the particle buffer per frame.
  bool get effectiveDepthSort => _enableDepthSort && _enableDepthCueing;

  /// Whether depth-cueing is actually applied when painting.
  ///
  /// Depth-cueing slices the particle buffer into depth layers, which is only
  /// correct when the buffer is depth-sorted. Without sorting the slices would
  /// follow latitude bands instead of depth, so cueing is disabled too.
  bool get effectiveDepthCueing => _enableDepthCueing && _enableDepthSort;

  /// Upper bound on animation frames computed per second, or `null` for no limit.
  ///
  /// By default the blob animates at the display refresh rate (60, 90 or 120 Hz).
  /// Decorative backgrounds usually look the same at 30 fps while using roughly
  /// half the CPU, GPU and battery.
  int? get maxFps => _maxFps;

  /// Current zoom/scale multiplier applied to the blob radius. Default: 1.0.
  double get scale => _scale;

  /// Minimum allowable scale limit for pinch gestures and setters.
  double get minScale => _minScale;

  /// Maximum allowable scale limit for pinch gestures and setters.
  double get maxScale => _maxScale;

  /// Pixel offset translation applied to the center of the blob projection.
  Offset get centerOffset => _centerOffset;

  /// Alignment of the blob within its parent viewport box.
  Alignment get alignment => _alignment;

  /// Effective radius after scale factor is applied (`radius * scale`).
  double get effectiveRadius => _radius * _scale;

  /// Whether the blob automatically resizes its radius to fit its container viewport.
  bool get autoFit => _autoFit;

  /// Multiplier applied to half the minimum container dimension when [autoFit] is enabled.
  /// Default: 0.85 (leaves 15% breathing room for wave undulations and particle displacement).
  double get radiusFactor => _radiusFactor;

  // ── Dynamics & Physics Getters ────────────────────────────────────────────

  /// Noise amplitude: how much the sphere surface is displaced.
  /// 0.0 = perfect sphere, higher = more distorted.
  double get blobiness => _blobiness;

  /// Animation speed multiplier. 1.0 = normal, 2.0 = double, 0.5 = half.
  double get speed => _speed;

  /// Radial dispersion. 0.0 = default shape, 1.0 = particles pushed far out.
  double get dispersion => _dispersion;

  /// Scale multiplier applied to particle dispersion on touch/tap.
  /// Range: `[0.0, 5.0]`. Default: 0.4.
  double get tapScaleFactor => _tapScaleFactor;

  /// Multiplier for the touch interaction radius.
  /// Range: `[0.1, 5.0]`. Default: 0.3.
  double get touchRadiusFactor => _touchRadiusFactor;

  /// Damping factor applied each frame: 1.0 = no decay, 0.0 = instant stop.
  /// Range: `[0.0, 1.0]`.
  double get dampingFactor => _dampingFactor;

  /// Constant background auto-rotation speed (Y-axis spin).
  double get autoRotationSpeed => _autoRotationSpeed;

  /// Noise frequency multiplier: controls how dense/spiky the waves are.
  double get noiseFrequency => _noiseFrequency;

  /// The procedural noise deformation algorithm used to shape the blob.
  BlobNoiseType get noiseType => _noiseType;

  /// User-defined procedural noise algorithm when [noiseType] is [BlobNoiseType.custom].
  BlobCustomNoiseFunction? get customNoise => _customNoise;

  /// Perspective/3D depth camera distance.
  double get viewDistance => _viewDistance;

  /// Whether hover interaction is enabled on mouse movement without clicking.
  bool get hover => _hover;

  /// Whether pinch-to-scale two-finger zoom interaction is enabled.
  bool get pinchToScale => _pinchToScale;

  /// Whether dragging/swiping rotates the blob in 3D.
  bool get dragRotation => _dragRotation;

  /// Whether moving the mouse cursor without clicking rotates the blob in 3D.
  bool get hoverRotation => _hoverRotation;

  // ── Color & Shader Getters ────────────────────────────────────────────────

  /// Whether the color gradient cycles through a rainbow sequence.
  bool get isRainbowMode => _isRainbowMode;

  /// Whether the colors animate dynamically across the blob or stay static.
  bool get isColorAnimated => _isColorAnimated;

  /// Speed of color animation/wave motion. 0.0 = static/fixed colors.
  double get colorAnimationSpeed => _colorAnimationSpeed;

  /// Wave distortion intensity applied to the color gradient.
  /// 0.0 = clean geometric gradient, 1.0 = liquid/organic wave shimmer.
  double get waveIntensity => _waveIntensity;

  /// Optional runtime gradient override.
  Gradient? get gradient => _gradient;

  /// The canvas blend mode applied when drawing particle points.
  ///
  /// Defaults to [BlendMode.srcOver]. Using additive blend modes such as
  /// [BlendMode.plus] or [BlendMode.screen] creates luminous neon and glowing cyberpunk
  /// visuals as overlapping particles accumulate brightness.
  BlendMode get blendMode => _blendMode;

  /// Current total X-axis rotation angle (pitch/tilt) in radians.
  /// Combines persistent orientation ([baseRotationX]) with active drag inertia.
  double get rotationX => _baseRotationX + _dragRotationX;

  /// Current total Y-axis rotation angle (yaw/turn) in radians.
  /// Combines persistent orientation ([baseRotationY]) with active drag inertia.
  double get rotationY => _baseRotationY + _dragRotationY;

  /// Base persistent X-axis rotation angle (pitch/tilt) in radians.
  double get baseRotationX => _baseRotationX;

  /// Base persistent Y-axis rotation angle (yaw/turn) in radians.
  double get baseRotationY => _baseRotationY;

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

  // ── Playback State & Controls ─────────────────────────────────────────────

  /// Whether the animation loop is currently paused.
  bool get isPaused => _isPaused;

  /// Whether the animation loop is currently actively playing.
  bool get isPlaying => !_isPaused;

  /// Starts or resumes the animation loop.
  void play() {
    if (_isPaused) resume();
  }

  /// Pauses the rendering and calculation loop, stopping the ticker completely
  /// and reducing CPU and battery consumption to zero.
  void pause() {
    if (_isPaused) return;
    _isPaused = true;
    notifyListeners();
  }

  /// Resumes the animation loop if it was paused.
  void resume() {
    if (!_isPaused) return;
    _isPaused = false;
    notifyListeners();
  }

  /// Toggles between playing and paused states.
  void toggle() => isPlaying ? pause() : play();

  /// Resets scale, drag rotation, and center offset back to their initial base values.
  void resetView() {
    resetRotation();
    resetScale();
    resetCenterOffset();
  }

  /// Sets the paused state explicitly.
  void setIsPaused(bool paused) {
    if (_isPaused == paused) return;
    _isPaused = paused;
    notifyListeners();
  }

  // ── Geometry Setters ──────────────────────────────────────────────────────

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
  /// This will trigger buffer reallocation and worker restart in the widget.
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

  /// Sets the maximum animation frame rate, or `null` to follow the display refresh rate.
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

  /// Sets whether temporal interleaving / striding across frames is enabled.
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

  /// Sets whether depth-cueing size attenuation is enabled.
  @Deprecated(
      'Use `controller.shape = controller.shape.copyWith(...)` instead. Will be removed in 2.0.')
  void setEnableDepthCueing(bool value) {
    BlobDeprecation.method('setEnableDepthCueing');
    if (_enableDepthCueing != value) {
      _enableDepthCueing = value;
      notifyListeners();
    }
  }

  /// Sets the intensity of depth-cueing perspective scaling. Clamped to `[0.0, 1.0]`.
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
  ///
  /// Allows tests to disable debug assertions to verify the [FlutterError.reportError] fallback.
  @visibleForTesting
  static bool debugEnableAssertsInSetScaleLimits = true;

  /// In debug mode, asserts are raised immediately for invalid inputs.
  /// In profile/release mode, invalid values are reported via
  /// [FlutterError.reportError] and silently ignored.
  @Deprecated(
      'Use `controller.interaction = controller.interaction.copyWith(...)` instead. Will be removed in 2.0.')
  void setScaleLimits({double? minScale, double? maxScale}) {
    BlobDeprecation.method('setScaleLimits');
    final double effectiveMin = minScale ?? _minScale;
    final double effectiveMax = maxScale ?? _maxScale;

    // Validate: minScale must be > 0 and <= effectiveMax.
    assert(() {
      if (!debugEnableAssertsInSetScaleLimits) return true;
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

  /// Applies a relative scale factor multiplier (useful for pinch gestures).
  void applyScaleFactor(double factor) {
    if (factor <= 0.0) return;
    zoomTo(_scale * factor);
  }

  /// Zooms to [scale], clamped to the interaction's zoom limits.
  void zoomTo(double scale) {
    final clamped = scale.clamp(_minScale, _maxScale);
    if (_scale != clamped) {
      _scale = clamped;
      notifyListeners();
    }
  }

  /// Zooms in by the given step amount (default +0.1).
  void zoomIn([double step = 0.1]) => zoomTo(_scale + step);

  /// Zooms out by the given step amount (default -0.1).
  void zoomOut([double step = 0.1]) => zoomTo(_scale - step);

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

  // ── Dynamics & Physics Setters ────────────────────────────────────────────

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

  /// Sets the dispersion level. Clamped to `[0.0, 3.0]`.
  void setDispersion(double value) {
    final clamped = value.clamp(0.0, 3.0);
    if (_dispersion != clamped) {
      _dispersion = clamped;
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
  ///
  /// Setting this to [BlendMode.plus] or [BlendMode.screen] produces vibrant
  /// glowing and neon visuals as overlapping particles accumulate brightness.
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

  // ── Drag Rotation & Damping ───────────────────────────────────────────────

  /// Adds an angular velocity impulse from a drag gesture.
  /// Delta is in screen pixels — sensitivity is applied internally.
  void addRotationImpulse(Offset delta) {
    _dragRotationX += delta.dy * 0.005;
    _dragRotationY += delta.dx * 0.005;
    notifyListeners();
  }

  /// LOGIC-02: Called every tick from the widget's animation loop.
  /// Applies exponential decay to the rotation so it naturally comes to rest.
  /// Returns true if the rotation is still non-negligible (needs repaint).
  ///
  /// [dt] is the elapsed frame time in seconds. [dampingFactor] is defined per
  /// 60 Hz frame, so the decay is scaled to keep the same feel on 90/120 Hz
  /// displays or when [maxFps] is set. When omitted, one 60 Hz frame is assumed.
  bool applyDamping([double? dt]) {
    final double factor = dt == null
        ? _dampingFactor
        : math.pow(_dampingFactor, dt * 60.0).toDouble();
    _dragRotationX *= factor;
    _dragRotationY *= factor;

    // Snap to zero below threshold to prevent infinite tiny values
    if (_dragRotationX.abs() < 0.0001) _dragRotationX = 0.0;
    if (_dragRotationY.abs() < 0.0001) _dragRotationY = 0.0;

    return _dragRotationX != 0.0 || _dragRotationY != 0.0;
  }

  // ── Resets ────────────────────────────────────────────────────────────────

  /// Resets accumulated rotation to zero immediately.
  void resetRotation() {
    if (_baseRotationX != 0.0 ||
        _baseRotationY != 0.0 ||
        _dragRotationX != 0.0 ||
        _dragRotationY != 0.0) {
      _baseRotationX = 0.0;
      _baseRotationY = 0.0;
      _dragRotationX = 0.0;
      _dragRotationY = 0.0;
      notifyListeners();
    }
  }

  /// Resets scale factor back to 1.0.
  void resetScale() => zoomTo(1.0);

  /// Resets center offset translation back to [Offset.zero].
  void resetCenterOffset() =>
      BlobDeprecation.silently(() => setCenterOffset(Offset.zero));

  /// Resets scale, center offset, and rotation.
  void resetGeometry() {
    bool changed = false;
    if (_scale != 1.0) {
      _scale = 1.0;
      changed = true;
    }
    if (_centerOffset != Offset.zero) {
      _centerOffset = Offset.zero;
      changed = true;
    }
    if (_baseRotationX != 0.0 ||
        _baseRotationY != 0.0 ||
        _dragRotationX != 0.0 ||
        _dragRotationY != 0.0) {
      _baseRotationX = 0.0;
      _baseRotationY = 0.0;
      _dragRotationX = 0.0;
      _dragRotationY = 0.0;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  /// Resets all transform properties (rotation, scale, centerOffset, dispersion).
  void resetAll() {
    bool changed = false;
    if (_scale != 1.0) {
      _scale = 1.0;
      changed = true;
    }
    if (_centerOffset != Offset.zero) {
      _centerOffset = Offset.zero;
      changed = true;
    }
    if (_baseRotationX != 0.0 ||
        _baseRotationY != 0.0 ||
        _dragRotationX != 0.0 ||
        _dragRotationY != 0.0) {
      _baseRotationX = 0.0;
      _baseRotationY = 0.0;
      _dragRotationX = 0.0;
      _dragRotationY = 0.0;
      changed = true;
    }
    if (_dispersion != 0.0) {
      _dispersion = 0.0;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  // ── Audio Reactivity ──────────────────────────────────────────────────────

  /// Test hook replacing the real-time clock that ages [audioPulse] ripples.
  /// Read when a controller is created.
  @visibleForTesting
  static double Function()? debugAudioClock;

  /// Makes the surface react to sound. Call it every frame with the current
  /// band levels, where `0.0` is silence and `1.0` is loud (up to `2.0`).
  ///
  /// Each band moves the blob at its own scale, like a vibrating membrane:
  /// [bass] swells the body in broad, slowly drifting lobes, [mid] raises
  /// medium ripples and [treble] a fine, fast shimmer. The motion runs on its
  /// own clock, so it does not change `motion.speed` or the rotation. Smooth
  /// the levels before passing them (a fast attack and a ~150 ms release
  /// work well); combine with [audioPulse] on beats.
  ///
  /// ```dart
  /// blob.setAudioLevels(bass: bands.low, mid: bands.mid, treble: bands.high);
  /// if (beatDetected) blob.audioPulse(beatStrength);
  /// ```
  void setAudioLevels({
    double bass = 0.0,
    double mid = 0.0,
    double treble = 0.0,
  }) {
    final bool wasActive = _audio.isActive;
    _audio
      ..bass = _clampLevel(bass)
      ..mid = _clampLevel(mid)
      ..treble = _clampLevel(treble);
    // Wake an idle blob (zero speed) once; later frames are picked up by the
    // running ticker without notifying listeners every frame.
    if (!wasActive && _audio.isActive) notifyListeners();
  }

  /// Sends a ripple across the surface, starting near the point facing the
  /// camera, like a drop landing on water. Call it on beats or onsets;
  /// [strength] (`0.0` to `2.0`) scales its height. Up to four ripples
  /// travel at once; each fades out within about a second.
  void audioPulse([double strength = 1.0]) {
    final double clamped = _clampLevel(strength);
    if (clamped <= 0.0) return;
    final bool wasActive = _audio.isActive;
    _audio.pulse(clamped);
    if (!wasActive) notifyListeners();
  }

  /// Removes all sound-driven deformation at once (levels and ripples).
  void clearAudio() {
    if (!_audio.isActive) return;
    _audio.clear();
    notifyListeners();
  }

  /// Whether sound levels or ripples are currently shaping the surface.
  bool get isAudioActive => _audio.isActive;

  /// The sound-reactive input for the current frame, read by [BlobFlutter]
  /// (empty when nothing is audible).
  Float32List audioBuffer() => _audio.encode();

  static double _clampLevel(double value) =>
      value.isNaN ? 0.0 : value.clamp(0.0, 2.0).toDouble();
}

class _BlobStyleAnimation {
  _BlobStyleAnimation(this.from, this.to, this.duration, this.curve);

  final BlobStyle from;
  final BlobStyle to;
  final Duration duration;
  final Curve curve;
  final Completer<void> completer = Completer<void>();
}
