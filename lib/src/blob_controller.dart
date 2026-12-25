import 'dart:async';
import 'dart:math' as math;
import 'package:blob_flutter/blob_flutter.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/rendering.dart' show HitTestBehavior;
import 'package:flutter/scheduler.dart';

import 'blob_audio.dart';
import 'legacy/blob_deprecation.dart';

part 'legacy/blob_controller_legacy.dart';

const String _kLegacyParam =
    'Pass `style: BlobStyle(...)` instead. will be removed in 1.5.';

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
  BlobTopology _topology = BlobTopology.sphere;
  double _scale = 1.0;
  double _minScale = 0.1;
  double _maxScale = 10.0;
  Offset _centerOffset = Offset.zero;
  Alignment _alignment = Alignment.center;
  bool _autoFit = false;
  double _radiusFactor = 0.85;
  bool _webTemporalInterleaving = true;
  bool _isComplex = false;
  bool _enableDepthSort = true;
  bool _enableDepthCueing = true;
  double _depthCueingFactor = 0.4;
  int? _maxFps;
  int? _maxWebParticles;
  int _depthSliceCount = 12;
  int _glowPasses = 2;
  int _lightingQuality = 2;
  BlobPerformanceOverride? _web;
  bool _adaptive = false;
  bool _interactive = true;

  /// Incremented only on configuration/style changes (never on high-frequency
  /// runtime updates like `dispersion`, `scale`, or drag impulses), so widgets
  /// can skip expensive static shader uniform uploads during gestures.
  int _configRevision = 0;

  /// Monotonic counter incremented when configuration or style properties change.
  int get configRevision => _configRevision;

  /// Test hook to simulate Flutter Web environment in unit tests.
  @visibleForTesting
  static bool debugOverrideIsWeb = false;

  /// Effective web platform check honoring [debugOverrideIsWeb] in tests.
  @internal
  static bool get isWebEnvironment => kIsWeb || debugOverrideIsWeb;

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
  BlobTouchMode _touchMode = BlobTouchMode.repel;
  bool _stickyDrag = false;
  HitTestBehavior _hitTestBehavior = HitTestBehavior.translucent;

  // ── Color & Shaders ───────────────────────────────────────────────────────
  bool _isRainbowMode = false;
  bool _isColorAnimated = true;
  double _colorAnimationSpeed = 1.0;
  double _waveIntensity = 1.0;
  Gradient? _gradient;
  BlendMode _blendMode = BlendMode.srcOver;
  bool _glow = false;
  double _opacity = 1.0;
  double _rimLight = 0.0;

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
  double _styleInitialRotationX = 0.0;
  double _styleInitialRotationY = 0.0;
  double _baseRotationX = 0.0;
  double _baseRotationY = 0.0;
  double _dragRotationX = 0.0;
  double _dragRotationY = 0.0;
  double _stickyVelX = 0.0;
  double _stickyVelY = 0.0;

  /// Matches `BlobFlutter()` default style so upgrading to
  /// `BlobFlutter.controlled(controller: BlobController())` never unexpectedly
  /// changes gesture behavior.
  static const BlobStyle _defaultStyle = BlobStyle();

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
    @Deprecated(_kLegacyParam) int? maxWebParticles,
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
      maxWebParticles: maxWebParticles,
      isComplex: isComplex,
      enableDepthSort: enableDepthSort,
      enableDepthCueing: enableDepthCueing,
      depthCueingFactor: depthCueingFactor,
      maxFps: maxFps,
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
      maxWebParticles: maxWebParticles,
      isComplex: isComplex,
      enableDepthSort: enableDepthSort,
      enableDepthCueing: enableDepthCueing,
      depthCueingFactor: depthCueingFactor,
      maxFps: maxFps,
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
          topology: _topology,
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
        colors: _isRainbowMode
            ? BlobColors.rainbow(
                flow: _isColorAnimated ? _colorAnimationSpeed : 0.0,
                shimmer: _waveIntensity,
                blendMode: _blendMode,
                glow: _glow,
                opacity: _opacity,
                rimLight: _rimLight,
              )
            : BlobColors(
                gradient: _gradient ?? BlobColors.defaultGradient,
                flow: _isColorAnimated ? _colorAnimationSpeed : 0.0,
                shimmer: _waveIntensity,
                blendMode: _blendMode,
                glow: _glow,
                opacity: _opacity,
                rimLight: _rimLight,
              ),
        interaction: BlobInteraction(
          gestures: _interactive
              ? {
                  if (_dragRotation) BlobGesture.rotate,
                  if (_pinchToScale) BlobGesture.zoom,
                  if (_hover) BlobGesture.hover,
                  if (_hoverRotation) BlobGesture.tilt,
                }
              : const {},
          sensitivity: _interactive ? _tapScaleFactor : 0.0,
          hoverRadius: _touchRadiusFactor,
          minScale: _minScale,
          maxScale: _maxScale,
          touchMode: _touchMode,
          stickyDrag: _stickyDrag,
          hitTestBehavior: _hitTestBehavior,
        ),
        performance: BlobPerformance(
          maxFrameRate: _maxFps,
          temporalInterleaving: _isComplex,
          allowDepthCueing: _enableDepthSort,
          depthSliceCount: _depthSliceCount,
          glowPasses: _glowPasses,
          lightingQuality: _lightingQuality,
          web: _web ??
              ((_webTemporalInterleaving || _maxWebParticles != null)
                  ? BlobPerformanceOverride(
                      temporalInterleaving: _webTemporalInterleaving,
                      maxParticles: _maxWebParticles,
                    )
                  : null),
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
    _topology = shape.topology;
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
    _styleInitialRotationX = shape.initialRotation.x;
    _styleInitialRotationY = shape.initialRotation.y;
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
    _glow = colors.glow;
    _opacity = colors.opacity;
    _rimLight = colors.rimLight;

    final interaction = value.interaction;
    final gestures = interaction.gestures;
    _interactive = gestures.isNotEmpty || interaction.sensitivity > 0.0;
    _dragRotation = gestures.contains(BlobGesture.rotate);
    _pinchToScale = gestures.contains(BlobGesture.zoom);
    _hover = gestures.contains(BlobGesture.hover);
    _hoverRotation = gestures.contains(BlobGesture.tilt);
    _tapScaleFactor = interaction.sensitivity;
    _touchRadiusFactor = interaction.hoverRadius;
    _minScale = interaction.minScale;
    _maxScale = interaction.maxScale;
    _touchMode = interaction.touchMode;
    _stickyDrag = interaction.stickyDrag;
    _hitTestBehavior = interaction.hitTestBehavior;
    _scale = _scale.clamp(_minScale, _maxScale);

    final performance = value.performance;
    _maxFps = performance.maxFrameRate;
    _isComplex = performance.temporalInterleaving;
    _enableDepthSort = performance.allowDepthCueing;
    _depthSliceCount = performance.depthSliceCount;
    _glowPasses = performance.glowPasses;
    _lightingQuality = performance.lightingQuality;
    _web = performance.web;
    _webTemporalInterleaving = performance.web?.temporalInterleaving ??
        performance.temporalInterleaving;
    _adaptive = performance.adaptive;
    _maxWebParticles = performance.web?.maxParticles;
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
    _configRevision++;
    if (_batchDepth > 0) {
      _hasPendingNotification = true;
      return;
    }
    super.notifyListeners();
  }

  /// Notifies listeners for high-frequency runtime gesture updates
  /// (`dispersion`, `scale`, `rotationImpulse`) without invalidating the
  /// cached [style] or bumping [configRevision] (avoids static shader re-uploads).
  void _notifyRuntimeOnly() {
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

  /// Smoothly transitions the blob to the preset matching an AI assistant [state].
  Future<void> setAssistantState(
    BlobAssistantState state, {
    Duration duration = const Duration(milliseconds: 450),
    Curve curve = Curves.easeInOutCubic,
  }) =>
      animateTo(
        BlobStyle.fromAssistantState(state),
        duration: duration,
        curve: curve,
      );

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
  ///
  /// Values `<= 0.0` (including negative values) are ignored.
  void applyScaleFactor(double factor) {
    if (factor <= 0.0) return;
    zoomTo(_scale * factor);
  }

  /// Zooms to [scale], clamped to `[minScale, maxScale]` (non-negative).
  void zoomTo(double scale) {
    final clamped = scale.clamp(_minScale, _maxScale);
    if (_scale != clamped) {
      _scale = clamped;
      _notifyRuntimeOnly();
    }
  }

  /// Zooms in by [step] (default `+0.1`).
  ///
  /// Accepts negative values (which zoom out instead); the result is clamped
  /// to `[minScale, maxScale]`.
  void zoomIn([double step = 0.1]) => zoomTo(_scale + step);

  /// Zooms out by [step] (default `0.1`).
  ///
  /// Accepts negative values (which zoom in instead); the result is clamped
  /// to `[minScale, maxScale]`.
  void zoomOut([double step = 0.1]) => zoomTo(_scale - step);

  // ── Runtime Dynamics & Touch State ────────────────────────────────────────

  /// Radial dispersion. 0.0 = default shape, 1.0 = particles pushed far out.
  double get dispersion => _dispersion;

  /// Sets the dispersion level. Clamped to `[0.0, 3.0]` (negative values become `0.0`).
  void setDispersion(double value) {
    final clamped = value.clamp(0.0, 3.0);
    if (_dispersion != clamped) {
      _dispersion = clamped;
      _notifyRuntimeOnly();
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
  ///
  /// [delta] is in screen pixels and accepts negative values for opposite
  /// drag directions (`dx` rotates around Y, `dy` around X). Sensitivity is
  /// applied internally.
  void addRotationImpulse(Offset delta) {
    final double dy = delta.dy * 0.005;
    final double dx = delta.dx * 0.005;
    if (_stickyDrag) {
      _baseRotationX += dy;
      _baseRotationY += dx;
      _stickyVelX = dy * 0.5;
      _stickyVelY = dx * 0.5;
    } else {
      _dragRotationX += dy;
      _dragRotationY += dx;
    }
    _notifyRuntimeOnly();
  }

  /// LOGIC-02: Called every tick from the widget's animation loop.
  /// Applies exponential decay to the rotation so it naturally comes to rest.
  /// Returns true if the rotation is still non-negligible (needs repaint).
  ///
  /// [dt] is the elapsed frame time in seconds. [dampingFactor] is defined per
  /// 60 Hz frame, so the decay is scaled to keep the same feel on 90/120 Hz
  /// displays or when [maxFps] is set. When omitted, one 60 Hz frame is assumed.
  bool applyDamping([double? dt]) {
    final double dtScale = dt == null ? 1.0 : dt * 60.0;
    final double factor = dt == null
        ? _dampingFactor
        : math.pow(_dampingFactor, dtScale).toDouble();
    if (_stickyDrag && (_stickyVelX != 0.0 || _stickyVelY != 0.0)) {
      _baseRotationX += _stickyVelX * dtScale;
      _baseRotationY += _stickyVelY * dtScale;
      _stickyVelX *= factor;
      _stickyVelY *= factor;
      if (_stickyVelX.abs() < 0.0001) _stickyVelX = 0.0;
      if (_stickyVelY.abs() < 0.0001) _stickyVelY = 0.0;
    }
    _dragRotationX *= factor;
    _dragRotationY *= factor;

    // Snap to zero below threshold to prevent infinite tiny values
    if (_dragRotationX.abs() < 0.0001) _dragRotationX = 0.0;
    if (_dragRotationY.abs() < 0.0001) _dragRotationY = 0.0;

    return _dragRotationX != 0.0 ||
        _dragRotationY != 0.0 ||
        _stickyVelX != 0.0 ||
        _stickyVelY != 0.0;
  }

  // ── Resets ────────────────────────────────────────────────────────────────

  /// Resets interactive rotation back to the style's `initialRotation`.
  void resetRotation() {
    if (_baseRotationX != _styleInitialRotationX ||
        _baseRotationY != _styleInitialRotationY ||
        _dragRotationX != 0.0 ||
        _dragRotationY != 0.0 ||
        _stickyVelX != 0.0 ||
        _stickyVelY != 0.0) {
      _baseRotationX = _styleInitialRotationX;
      _baseRotationY = _styleInitialRotationY;
      _dragRotationX = 0.0;
      _dragRotationY = 0.0;
      _stickyVelX = 0.0;
      _stickyVelY = 0.0;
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
        _dragRotationY != 0.0 ||
        _stickyVelX != 0.0 ||
        _stickyVelY != 0.0) {
      _baseRotationX = 0.0;
      _baseRotationY = 0.0;
      _dragRotationX = 0.0;
      _dragRotationY = 0.0;
      _stickyVelX = 0.0;
      _stickyVelY = 0.0;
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
        _dragRotationY != 0.0 ||
        _stickyVelX != 0.0 ||
        _stickyVelY != 0.0) {
      _baseRotationX = 0.0;
      _baseRotationY = 0.0;
      _dragRotationX = 0.0;
      _dragRotationY = 0.0;
      _stickyVelX = 0.0;
      _stickyVelY = 0.0;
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
  /// band levels, where `0.0` is silence and `1.0` is loud (clamped to `[0.0, 2.0]`;
  /// negative values and `NaN` become `0.0`).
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
  /// [strength] (clamped to `[0.0, 2.0]`; values `<= 0.0` are ignored) scales its
  /// height. Up to four ripples travel at once; each fades out within about a second.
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

  // ── Legacy Geometry Getters ───────────────────────────────────────────────

  /// Base sphere radius in logical pixels.
  @Deprecated('Use style.shape.size instead. will be removed in 1.5.')
  double get radius => _radius;

  /// Rendered size of each particle point in logical pixels.
  @Deprecated('Use style.shape.particleSize instead. will be removed in 1.5.')
  double get pointSize => _pointSize;

  /// Base 3D geometry topology of the particle distribution.
  BlobTopology get topology => _topology;

  /// Physical reaction mode for touch and hover interactions.
  BlobTouchMode get touchMode => _touchMode;

  /// Whether drag rotation stays at the rotated angle after release.
  bool get stickyDrag => _stickyDrag;

  /// Whether soft aura glow rendering is enabled.
  bool get glow => _glow;

  /// Global particle opacity multiplier in `[0.0, 1.0]`.
  double get opacity => _opacity;

  /// 3D Fresnel rim lighting intensity in `[0.0, 2.0]`.
  double get rimLight => _rimLight;

  /// Number of depth slices used for back-to-front cueing (`0` = single draw call).
  int get depthSliceCount => _depthSliceCount;

  /// Number of concentric soft glow aura passes (`0..3`).
  int get glowPasses => _glowPasses;

  /// GPU shader lighting fidelity tier (`0=battery, 1=low, 2=high, 3=quality`).
  int get lightingQuality => _lightingQuality;

  /// Total number of 3D particles distributed on the sphere.
  @Deprecated('Use style.shape.particleCount instead. will be removed in 1.5.')
  int get particleCount => _particleCount;

  /// Effective particle count taking Web clamping into account.
  @Deprecated('Use particleCount instead.')
  int get effectiveParticleCount {
    if ((debugOverrideIsWeb || kIsWeb) &&
        _maxWebParticles != null &&
        _maxWebParticles! > 0) {
      return math.min(_particleCount, _maxWebParticles!);
    }
    return _particleCount;
  }

  /// Maximum particle cap automatically enforced when running on Flutter Web.
  @Deprecated('Use BlobPerformance.web particle clamping instead.')
  int? get maxWebParticles => _maxWebParticles;

  /// Whether the blob steps down quality on slow devices.
  @Deprecated('Use style.performance.adaptive instead. will be removed in 1.5.')
  bool get adaptive => _adaptive;

  /// Whether the blob reacts to pointers.
  @Deprecated(
      'Use BlobInteraction.none or style.interaction instead. will be removed in 1.5.')
  bool get interactive => _interactive;

  /// Whether temporal interleaving is enabled on Flutter Web.
  @Deprecated('Use style.performance.web instead. will be removed in 1.5.')
  bool get webTemporalInterleaving => _webTemporalInterleaving;

  /// Whether temporal interleaving / striding across frames is enabled.
  @Deprecated(
      'Use style.performance.temporalInterleaving instead. will be removed in 1.5.')
  bool get isComplex => _isComplex;

  /// Whether depth sorting is enabled.
  @Deprecated(
      'Use style.performance.allowDepthCueing instead. will be removed in 1.5.')
  bool get enableDepthSort => _enableDepthSort;

  /// Whether depth-cueing is enabled.
  @Deprecated('Use style.shape.depthCueing instead. will be removed in 1.5.')
  bool get enableDepthCueing => _enableDepthCueing;

  /// Intensity of depth-cueing perspective scaling.
  @Deprecated('Use style.shape.depthCueing instead. will be removed in 1.5.')
  double get depthCueingFactor => _depthCueingFactor;

  /// Whether depth sorting actually runs each frame.
  @Deprecated('Internal optimization flag.')
  bool get effectiveDepthSort => _enableDepthSort && _enableDepthCueing;

  /// Whether depth-cueing is actually applied when painting.
  @Deprecated('Internal optimization flag.')
  bool get effectiveDepthCueing => _enableDepthCueing && _enableDepthSort;

  /// Upper bound on animation frames computed per second, or `null` for no limit.
  @Deprecated(
      'Use style.performance.maxFrameRate instead. will be removed in 1.5.')
  int? get maxFps => _maxFps;

  /// Pixel offset translation applied to the center of the blob projection.
  @Deprecated('Use style.shape.offset instead. will be removed in 1.5.')
  Offset get centerOffset => _centerOffset;

  /// Alignment of the blob within its parent viewport box.
  @Deprecated('Use style.shape.alignment instead. will be removed in 1.5.')
  Alignment get alignment => _alignment;

  /// Effective radius after scale factor is applied (`radius * scale`).
  @Deprecated('Read radius * scale instead. will be removed in 1.5.')
  double get effectiveRadius => _radius * _scale;

  /// Whether the blob automatically resizes its radius to fit its container viewport.
  @Deprecated(
      'Use style.shape.size is BlobSizeFit instead. will be removed in 1.5.')
  bool get autoFit => _autoFit;

  /// Multiplier applied to half the minimum container dimension when [autoFit] is enabled.
  @Deprecated('Use style.shape.size instead. will be removed in 1.5.')
  double get radiusFactor => _radiusFactor;

  // ── Legacy Dynamics & Physics Getters ─────────────────────────────────────

  /// Noise amplitude: how much the sphere surface is displaced.
  @Deprecated('Use style.motion.intensity instead. will be removed in 1.5.')
  double get blobiness => _blobiness;

  /// Animation speed multiplier.
  @Deprecated('Use style.motion.speed instead. will be removed in 1.5.')
  double get speed => _speed;

  /// Scale multiplier applied to particle dispersion on touch/tap.
  @Deprecated(
      'Use style.interaction.sensitivity instead. will be removed in 1.5.')
  double get tapScaleFactor => _tapScaleFactor;

  /// Multiplier for the touch interaction radius.
  @Deprecated(
      'Use style.interaction.hoverRadius instead. will be removed in 1.5.')
  double get touchRadiusFactor => _touchRadiusFactor;

  /// Damping factor applied each frame.
  @Deprecated('Use style.motion.inertia instead. will be removed in 1.5.')
  double get dampingFactor => _dampingFactor;

  /// Constant background auto-rotation speed (Y-axis spin).
  @Deprecated('Use style.motion.spin instead. will be removed in 1.5.')
  double get autoRotationSpeed => _autoRotationSpeed;

  /// Noise frequency multiplier.
  @Deprecated('Use style.shape.noiseFrequency instead. will be removed in 1.5.')
  double get noiseFrequency => _noiseFrequency;

  /// The procedural noise deformation algorithm used to shape the blob.
  @Deprecated('Use style.shape.noise instead. will be removed in 1.5.')
  BlobNoiseType get noiseType => _noiseType;

  /// User-defined procedural noise algorithm when [noiseType] is [BlobNoiseType.custom].
  @Deprecated('Use style.shape.noise instead. will be removed in 1.5.')
  BlobCustomNoiseFunction? get customNoise => _customNoise;

  /// Perspective/3D depth camera distance.
  @Deprecated('Use style.shape.cameraDistance instead. will be removed in 1.5.')
  double get viewDistance => _viewDistance;

  /// Whether hover interaction is enabled on mouse movement without clicking.
  @Deprecated('Use style.interaction.gestures instead. will be removed in 1.5.')
  bool get hover => _hover;

  /// Whether pinch-to-scale two-finger zoom interaction is enabled.
  @Deprecated('Use style.interaction.gestures instead. will be removed in 1.5.')
  bool get pinchToScale => _pinchToScale;

  /// Whether dragging/swiping rotates the blob in 3D.
  @Deprecated('Use style.interaction.gestures instead. will be removed in 1.5.')
  bool get dragRotation => _dragRotation;

  /// Whether moving the mouse cursor without clicking rotates the blob in 3D.
  @Deprecated('Use style.interaction.gestures instead. will be removed in 1.5.')
  bool get hoverRotation => _hoverRotation;

  // ── Legacy Color & Shader Getters ─────────────────────────────────────────

  /// Whether the color gradient cycles through a rainbow sequence.
  @Deprecated('Use BlobColors instead. will be removed in 1.5.')
  bool get isRainbowMode => _isRainbowMode;

  /// Whether the colors animate dynamically across the blob or stay static.
  @Deprecated('Use style.colors.flow instead. will be removed in 1.5.')
  bool get isColorAnimated => _isColorAnimated;

  /// Speed of color animation/wave motion.
  @Deprecated('Use style.colors.flow instead. will be removed in 1.5.')
  double get colorAnimationSpeed => _colorAnimationSpeed;

  /// Wave distortion intensity applied to the color gradient.
  @Deprecated('Use style.colors.shimmer instead. will be removed in 1.5.')
  double get waveIntensity => _waveIntensity;

  /// Optional runtime gradient override.
  @Deprecated('Use style.colors.gradient instead. will be removed in 1.5.')
  Gradient? get gradient => _gradient;

  /// The canvas blend mode applied when drawing particle points.
  @Deprecated('Use style.colors.blendMode instead. will be removed in 1.5.')
  BlendMode get blendMode => _blendMode;

  /// Current total X-axis rotation angle (pitch/tilt) in radians.
  @Deprecated('Read baseRotationX + dragRotationX instead.')
  double get rotationX => _baseRotationX + _dragRotationX;

  /// Current total Y-axis rotation angle (yaw/turn) in radians.
  @Deprecated('Read baseRotationY + dragRotationY instead.')
  double get rotationY => _baseRotationY + _dragRotationY;

  /// Base persistent X-axis rotation angle (pitch/tilt) in radians.
  @Deprecated(
      'Use style.shape.initialRotation.x instead. will be removed in 1.5.')
  double get baseRotationX => _baseRotationX;

  /// Base persistent Y-axis rotation angle (yaw/turn) in radians.
  @Deprecated(
      'Use style.shape.initialRotation.y instead. will be removed in 1.5.')
  double get baseRotationY => _baseRotationY;

  // ── Legacy Orientation Setters ────────────────────────────────────────────

  /// Dynamically sets the base orientation pitch angle (X-axis) in radians.
  @Deprecated(
      'Use `controller.shape = controller.shape.copyWith(...)` instead. will be removed in 1.5.')
  void setRotationX(double value) {
    BlobDeprecation.method('setRotationX');
    if (_baseRotationX != value) {
      _baseRotationX = value;
      notifyListeners();
    }
  }

  /// Dynamically sets the base orientation yaw angle (Y-axis) in radians.
  @Deprecated(
      'Use `controller.shape = controller.shape.copyWith(...)` instead. will be removed in 1.5.')
  void setRotationY(double value) {
    BlobDeprecation.method('setRotationY');
    if (_baseRotationY != value) {
      _baseRotationY = value;
      notifyListeners();
    }
  }

  /// Dynamically sets both orientation angles (pitch and yaw) in radians.
  @Deprecated(
      'Use `controller.shape = controller.shape.copyWith(...)` instead. will be removed in 1.5.')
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
      'Use `controller.shape = controller.shape.copyWith(...)` instead. will be removed in 1.5.')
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
      'Use `controller.shape = controller.shape.copyWith(...)` instead. will be removed in 1.5.')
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
      'Use `controller.shape = controller.shape.copyWith(...)` instead. will be removed in 1.5.')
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
      'Use `controller.performance = controller.performance.copyWith(...)` instead. will be removed in 1.5.')
  void setWebTemporalInterleaving(bool value) {
    BlobDeprecation.method('setWebTemporalInterleaving');
    if (_webTemporalInterleaving != value) {
      _webTemporalInterleaving = value;
      notifyListeners();
    }
  }

  /// Sets the particle cap automatically enforced when running on Flutter Web.
  @Deprecated(
      'Use `controller.performance = controller.performance.copyWith(...)` instead. will be removed in 1.5.')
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

  /// Deprecated property setter for [maxWebParticles].
  @Deprecated('Use setMaxWebParticles instead. will be removed in 1.5.')
  set maxWebParticles(int? value) => setMaxWebParticles(value);

  /// Sets whether temporal interleaving is enabled.
  @Deprecated(
      'Use `controller.performance = controller.performance.copyWith(...)` instead. will be removed in 1.5.')
  void setIsComplex(bool value) {
    BlobDeprecation.method('setIsComplex');
    if (_isComplex != value) {
      _isComplex = value;
      notifyListeners();
    }
  }

  /// Sets whether depth sorting is enabled.
  @Deprecated(
      'Use `controller.performance = controller.performance.copyWith(...)` instead. will be removed in 1.5.')
  void setEnableDepthSort(bool value) {
    BlobDeprecation.method('setEnableDepthSort');
    if (_enableDepthSort != value) {
      _enableDepthSort = value;
      notifyListeners();
    }
  }

  /// Sets whether depth-cueing is enabled.
  @Deprecated(
      'Use `controller.shape = controller.shape.copyWith(...)` instead. will be removed in 1.5.')
  void setEnableDepthCueing(bool value) {
    BlobDeprecation.method('setEnableDepthCueing');
    if (_enableDepthCueing != value) {
      _enableDepthCueing = value;
      notifyListeners();
    }
  }

  /// Sets the depth-cueing factor. Clamped to `[0.0, 1.0]`.
  @Deprecated(
      'Use `controller.shape = controller.shape.copyWith(...)` instead. will be removed in 1.5.')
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
      'Use `controller.performance = controller.performance.copyWith(...)` instead. will be removed in 1.5.')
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
  @Deprecated('Use zoomTo instead. will be removed in 1.5.')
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
      'Use `controller.interaction = controller.interaction.copyWith(...)` instead. will be removed in 1.5.')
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
      'Use `controller.shape = controller.shape.copyWith(...)` instead. will be removed in 1.5.')
  void setCenterOffset(Offset value) {
    BlobDeprecation.method('setCenterOffset');
    if (_centerOffset != value) {
      _centerOffset = value;
      notifyListeners();
    }
  }

  /// Dynamically sets the viewport alignment.
  @Deprecated(
      'Use `controller.shape = controller.shape.copyWith(...)` instead. will be removed in 1.5.')
  void setAlignment(Alignment value) {
    BlobDeprecation.method('setAlignment');
    if (_alignment != value) {
      _alignment = value;
      notifyListeners();
    }
  }

  /// Enables or disables pinch-to-scale gesture handling.
  @Deprecated(
      'Use `controller.interaction = controller.interaction.copyWith(...)` instead. will be removed in 1.5.')
  void setPinchToScale(bool value) {
    BlobDeprecation.method('setPinchToScale');
    if (_pinchToScale != value) {
      _pinchToScale = value;
      notifyListeners();
    }
  }

  /// Enables or disables automatic responsive radius calculation based on container bounds.
  @Deprecated(
      'Use `controller.shape = controller.shape.copyWith(...)` instead. will be removed in 1.5.')
  void setAutoFit(bool value) {
    BlobDeprecation.method('setAutoFit');
    if (_autoFit != value) {
      _autoFit = value;
      notifyListeners();
    }
  }

  /// Sets the responsive radius multiplier when [autoFit] is enabled. Clamped to `[0.05, 2.0]`.
  @Deprecated(
      'Use `controller.shape = controller.shape.copyWith(...)` instead. will be removed in 1.5.')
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
      'Use `controller.motion = controller.motion.copyWith(...)` instead. will be removed in 1.5.')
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
      'Use `controller.motion = controller.motion.copyWith(...)` instead. will be removed in 1.5.')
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
      'Use `controller.interaction = controller.interaction.copyWith(...)` instead. will be removed in 1.5.')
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
      'Use `controller.interaction = controller.interaction.copyWith(...)` instead. will be removed in 1.5.')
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
      'Use `controller.motion = controller.motion.copyWith(...)` instead. will be removed in 1.5.')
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
      'Use `controller.motion = controller.motion.copyWith(...)` instead. will be removed in 1.5.')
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
      'Use `controller.shape = controller.shape.copyWith(...)` instead. will be removed in 1.5.')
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
      'Use `controller.shape = controller.shape.copyWith(...)` instead. will be removed in 1.5.')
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
      'Use `controller.shape = controller.shape.copyWith(...)` instead. will be removed in 1.5.')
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
      'Use `controller.shape = controller.shape.copyWith(...)` instead. will be removed in 1.5.')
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
      'Use `controller.colors = controller.colors.copyWith(...)` instead. will be removed in 1.5.')
  void setIsRainbowMode(bool value) {
    BlobDeprecation.method('setIsRainbowMode');
    if (_isRainbowMode != value) {
      _isRainbowMode = value;
      notifyListeners();
    }
  }

  /// Sets whether the color gradient is animated or static.
  @Deprecated(
      'Use `controller.colors = controller.colors.copyWith(...)` instead. will be removed in 1.5.')
  void setIsColorAnimated(bool value) {
    BlobDeprecation.method('setIsColorAnimated');
    if (_isColorAnimated != value) {
      _isColorAnimated = value;
      notifyListeners();
    }
  }

  /// Sets the color animation speed. Clamped to `[0.0, 10.0]`.
  @Deprecated(
      'Use `controller.colors = controller.colors.copyWith(...)` instead. will be removed in 1.5.')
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
      'Use `controller.colors = controller.colors.copyWith(...)` instead. will be removed in 1.5.')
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
      'Use `controller.colors = controller.colors.copyWith(...)` instead. will be removed in 1.5.')
  void setGradient(Gradient? value) {
    BlobDeprecation.method('setGradient');
    if (_gradient != value) {
      _gradient = value;
      notifyListeners();
    }
  }

  /// Sets the canvas blend mode applied when rendering particles.
  @Deprecated(
      'Use `controller.colors = controller.colors.copyWith(...)` instead. will be removed in 1.5.')
  void setBlendMode(BlendMode value) {
    BlobDeprecation.method('setBlendMode');
    if (_blendMode != value) {
      _blendMode = value;
      notifyListeners();
    }
  }

  /// Sets whether hover interaction is enabled on mouse movement without clicking.
  @Deprecated(
      'Use `controller.interaction = controller.interaction.copyWith(...)` instead. will be removed in 1.5.')
  void setHover(bool value) {
    BlobDeprecation.method('setHover');
    if (_hover != value) {
      _hover = value;
      notifyListeners();
    }
  }

  /// Alias for [setHover].
  @Deprecated(
      'Use `controller.interaction = controller.interaction.copyWith(...)` instead. will be removed in 1.5.')
  void setIsHoverEnabled(bool value) {
    BlobDeprecation.method('setIsHoverEnabled');
    BlobDeprecation.silently(() => setHover(value));
  }

  /// Sets whether dragging/swiping rotates the blob in 3D.
  @Deprecated(
      'Use `controller.interaction = controller.interaction.copyWith(...)` instead. will be removed in 1.5.')
  void setDragRotation(bool value) {
    BlobDeprecation.method('setDragRotation');
    if (_dragRotation != value) {
      _dragRotation = value;
      notifyListeners();
    }
  }

  /// Sets whether moving the mouse cursor without clicking rotates the blob in 3D.
  @Deprecated(
      'Use `controller.interaction = controller.interaction.copyWith(...)` instead. will be removed in 1.5.')
  void setHoverRotation(bool value) {
    BlobDeprecation.method('setHoverRotation');
    if (_hoverRotation != value) {
      _hoverRotation = value;
      notifyListeners();
    }
  }
}

class _BlobStyleAnimation {
  _BlobStyleAnimation(this.from, this.to, this.duration, this.curve);

  final BlobStyle from;
  final BlobStyle to;
  final Duration duration;
  final Curve curve;
  final Completer<void> completer = Completer<void>();
}
