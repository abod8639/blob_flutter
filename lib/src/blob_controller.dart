import 'dart:async';
import 'dart:math' as math;
import 'package:blob_flutter/blob_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'blob_audio.dart';
import 'legacy/blob_deprecation.dart';

part 'legacy/blob_controller_legacy.dart';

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
    _validateAndReportLegacyControllerParams(
      style: style,
      isPaused: isPaused,
      scale: scale,
      dispersion: dispersion,
      radius: radius,
      pointSize: pointSize,
      particleCount: particleCount,
      speed: speed,
      minScale: minScale,
      maxScale: maxScale,
      centerOffset: centerOffset,
      alignment: alignment,
      dampingFactor: dampingFactor,
      tapScaleFactor: tapScaleFactor,
      touchRadiusFactor: touchRadiusFactor,
      autoRotationSpeed: autoRotationSpeed,
      blobiness: blobiness,
      noiseFrequency: noiseFrequency,
      viewDistance: viewDistance,
      rotationX: rotationX,
      rotationY: rotationY,
      hover: hover,
      isColorAnimated: isColorAnimated,
      colorAnimationSpeed: colorAnimationSpeed,
      waveIntensity: waveIntensity,
      pinchToScale: pinchToScale,
      dragRotation: dragRotation,
      hoverRotation: hoverRotation,
      noiseType: noiseType,
      customNoise: customNoise,
      gradient: gradient,
      blendMode: blendMode,
      autoFit: autoFit,
      radiusFactor: radiusFactor,
      webTemporalInterleaving: webTemporalInterleaving,
      isComplex: isComplex,
      enableDepthSort: enableDepthSort,
      enableDepthCueing: enableDepthCueing,
      depthCueingFactor: depthCueingFactor,
      maxFps: maxFps,
      maxWebParticles: maxWebParticles,
    );

    _assignStyle(style ?? _defaultStyle);
    // Without a style, a missing gradient means "use the widget's gradient".
    _gradient = gradient ?? style?.colors.gradient;
    _applyLegacyConstructorOverrides(
      this,
      radius: radius,
      pointSize: pointSize,
      particleCount: particleCount,
      speed: speed,
      minScale: minScale,
      maxScale: maxScale,
      centerOffset: centerOffset,
      alignment: alignment,
      dampingFactor: dampingFactor,
      tapScaleFactor: tapScaleFactor,
      touchRadiusFactor: touchRadiusFactor,
      autoRotationSpeed: autoRotationSpeed,
      blobiness: blobiness,
      noiseFrequency: noiseFrequency,
      viewDistance: viewDistance,
      rotationX: rotationX,
      rotationY: rotationY,
      hover: hover,
      isColorAnimated: isColorAnimated,
      colorAnimationSpeed: colorAnimationSpeed,
      waveIntensity: waveIntensity,
      pinchToScale: pinchToScale,
      dragRotation: dragRotation,
      hoverRotation: hoverRotation,
      noiseType: noiseType,
      customNoise: customNoise,
      blendMode: blendMode,
      autoFit: autoFit,
      radiusFactor: radiusFactor,
      webTemporalInterleaving: webTemporalInterleaving,
      isComplex: isComplex,
      enableDepthSort: enableDepthSort,
      enableDepthCueing: enableDepthCueing,
      depthCueingFactor: depthCueingFactor,
      maxFps: maxFps,
      maxWebParticles: maxWebParticles,
    );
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

  // ── Runtime Scale & Zoom Controls ──────────────────────────────────────────

  /// Current zoom/scale multiplier applied to the blob radius. Default: 1.0.
  double get scale => _scale;

  /// Minimum allowable scale limit for pinch gestures and setters.
  double get minScale => _minScale;

  /// Maximum allowable scale limit for pinch gestures and setters.
  double get maxScale => _maxScale;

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

  // ── Runtime Dynamics & Touch State ────────────────────────────────────────

  /// Radial dispersion. 0.0 = default shape, 1.0 = particles pushed far out.
  double get dispersion => _dispersion;

  /// Sets the dispersion level. Clamped to `[0.0, 3.0]`.
  void setDispersion(double value) {
    final clamped = value.clamp(0.0, 3.0);
    if (_dispersion != clamped) {
      _dispersion = clamped;
      notifyListeners();
    }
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


  /// Allows tests to disable debug assertions in setScaleLimits to verify the error fallback.
  @visibleForTesting
  static bool debugEnableAssertsInSetScaleLimits = true;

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
