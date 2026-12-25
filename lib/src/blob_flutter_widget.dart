import 'dart:async';
import 'dart:math' as math;
import 'package:blob_flutter/blob_flutter.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'interaction/blob_input_listener.dart';
import 'interaction/blob_touch_manager.dart';
import 'interaction/blob_visibility_manager.dart';
import 'legacy/blob_deprecation.dart';
import 'rendering/blob_painter.dart';
import 'rendering/blob_particle_coordinator.dart';
import 'rendering/blob_shader_coordinator.dart';
import 'rendering/blob_shader_helper.dart';

part 'legacy/blob_flutter_legacy.dart';
part 'blob_flutter_state.dart';

/// Factory callback for creating a [BlobWorker], used in testing and dependency injection.
typedef BlobWorkerFactory = BlobWorker Function();

const String _kLegacyParamDeprecation =
    'Configure this through `style: BlobStyle(...)` (or a BlobController) instead. '
    'This parameter will be removed in blob_flutter 2.0.';

const String _kLegacyGetterDeprecation =
    'Read `effectiveStyle` (or the BlobController) instead. '
    'This getter will be removed in blob_flutter 2.0.';

/// A high-performance Flutter widget that renders an animated 3D particle blob.
///
/// Particles are distributed uniformly on a 3D sphere via the Fibonacci lattice
/// algorithm and deformed over time using procedural noise algorithms. The result is
/// projected to 2D via perspective division and rendered in a single GPU draw
/// call using [Canvas.drawRawPoints].
///
/// All rendering data is managed in flat `Float32List` buffers to eliminate
/// Garbage Collection pressure. A `FragmentShader` handles per-pixel
/// coloring on the GPU.
///
/// ## Interaction & Physics
/// - **Drag**: Rotates the blob with realistic inertial damping.
/// - **Pinch-to-Scale**: Multi-touch zoom in/out (configurable via [BlobController.pinchToScale]).
/// - **Tap & Hold**: Disperses the particles radially outward.
/// - **Mouse Hover** (desktop/web): Tracks cursor and applies subtle rotation/dispersion.
///
/// ## Three levels of control
///
/// ```dart
/// // 1. Defaults or a preset.
/// BlobFlutter(style: BlobStyle.neon)
///
/// // 2. Describe exactly what you want, group by group.
/// BlobFlutter(
///   style: BlobStyle(
///     shape: BlobShape(particleCount: 4000, noise: BlobNoise.vortex),
///     motion: BlobMotion(speed: 0.6),
///     colors: BlobColors.linear([Colors.cyan, Colors.purple]),
///     interaction: BlobInteraction.full,
///     performance: BlobPerformance.battery,
///   ),
/// )
///
/// // 3. Change it while running, without rebuilding the widget tree.
/// final blob = BlobController(style: BlobStyle.calm);
/// BlobFlutter(controller: blob);
/// blob.colors = BlobColors.linear([Colors.orange, Colors.pink]);
/// blob.animateTo(BlobStyle.neon);
/// ```
class BlobFlutter extends StatefulWidget {
  /// Global toggle controlling whether [BlobFlutter] automatically starts
  /// playing when running in a test environment (`flutter_test`).
  ///
  /// Defaults to `false` so that `WidgetTester.pumpAndSettle` does not time out.
  /// Set to `true` if your test suite explicitly pumps frames via `tester.pump(duration)`
  /// and expects tickers to run without manual activation.
  static bool autoPlayInTests = false;

  /// Average per-frame compute time above which [BlobPerformance.adaptive]
  /// counts a one-second window as too slow. Overridable for tests.
  @visibleForTesting
  static Duration debugAdaptiveComputeBudget = const Duration(milliseconds: 12);

  /// Whether the current execution context is inside a Flutter test environment.
  static bool get isRunningInTest => BlobShaderHelper.isRunningInTest;

  /// Whether debug builds print a warning, once per call site, when a
  /// deprecated parameter, setter or getter is used. The warning names the
  /// `BlobStyle` replacement. Never printed in profile or release builds.
  ///
  /// Set to `false` to silence the warnings while migrating.
  static bool get debugDeprecationWarnings => BlobDeprecation.enabled;
  static set debugDeprecationWarnings(bool value) =>
      BlobDeprecation.enabled = value;

  // ── Controller-managed parameter storage (nullable for conflict detection) ─
  final int? _particleCount;
  final double? _radius;
  final double? _pointSize;
  final double? _speed;
  final double? _tapScaleFactor;
  final double? _touchRadiusFactor;
  final Gradient? _gradient;
  final bool? _isColorAnimated;
  final double? _colorAnimationSpeed;
  final double? _waveIntensity;
  final bool? _hover;
  final bool? _dragRotation;
  final bool? _hoverRotation;
  final bool? _pinchToScale;
  final double? _rotationX;
  final double? _rotationY;
  final BlobNoiseType? _noiseType;
  final BlobCustomNoiseFunction? _customNoise;
  final bool? _autoFit;
  final double? _radiusFactor;
  final bool? _webTemporalInterleaving;
  final int? _maxWebParticles;
  final bool? _isComplex;
  final bool? _enableDepthSort;
  final bool? _enableDepthCueing;
  final double? _depthCueingFactor;
  final BlendMode? _blendMode;
  final int? _maxFps;
  final bool? _autoPlay;

  /// Whether to suppress automatic FlutterError reporting to the debugging console.
  @Deprecated(
      'Configure onError or BlobErrorHandler instead. will be removed in 1.5.')
  final bool? silentErrorLogging;

  /// Immutable configuration applied to the internally owned controller.
  ///
  /// Ignored (and reported as a conflict) when [controller] is provided; pass
  /// the style to `BlobController(style: ...)` instead.
  final BlobStyle? style;

  /// Optional external [BlobController] to dynamically inspect and manipulate
  /// the blob configuration and playback at runtime.
  final BlobController? controller;

  /// Called about once per second while animating with rendering statistics
  /// (frame rate, compute time). Useful for tuning [BlobPerformance] and
  /// [BlobShape.particles] on target devices.
  final ValueChanged<BlobFrameStats>? onStats;

  /// The configuration this widget requests: [style] (or the defaults) with
  /// any deprecated per-property parameters applied on top.
  BlobStyle get effectiveStyle => _computeEffectiveStyle(this, style);

  static T _legacyGetter<T>(String name, T value) {
    BlobDeprecation.getter(name);
    return value;
  }

  /// The deprecated constructor parameters, by name (null when not passed).
  Map<String, Object?> get _legacyParameters =>
      _buildLegacyWidgetParametersMap(this);

  /// Optional callback invoked when an error occurs during shader compilation,
  /// asset loading, or background worker isolate execution.
  ///
  /// Optional callback invoked when a shader or computation error occurs.
  ///
  /// Fatal errors are automatically reported via [FlutterError.reportError] to notify
  /// crash reporting frameworks (e.g. Sentry, Firebase Crashlytics). Providing [onError]
  /// augments that reporting with custom application behavior (such as displaying user alerts
  /// or logging custom telemetry).
  ///
  /// To completely silence console error logging, pass [BlobErrorHandler.ignore].
  final BlobErrorCallback? onError;

  /// Optional custom widget builder displayed if an unrecoverable failure occurs.
  ///
  /// If `null` (default), the widget automatically falls back to lightweight CPU
  /// point rendering with default colors, ensuring your UI never crashes or breaks.
  final Widget Function(BuildContext context, BlobFlutterException error)?
      errorBuilder;

  /// A semantic description of the blob used by screen readers and accessibility tools.
  ///
  /// If provided, announces this label in the semantics tree.
  /// If `null` (default), the blob is marked as purely decorative and excluded from
  /// the semantics tree using [ExcludeSemantics], preventing unnecessary screen reader clutter
  /// and avoiding hardcoded default language strings.
  final String? semanticLabel;

  /// Internal testing override for verifying missing shader asset fallback handling.
  @visibleForTesting
  final String? testShaderAssetPath;

  /// Internal testing override for injecting or mocking a [BlobWorker].
  @visibleForTesting
  final BlobWorkerFactory? workerFactory;

  final bool? _autoPauseOffscreen;
  final bool? _autoPauseOnAppBackground;
  final bool? _autoPauseOnRouteChange;

  /// Optional [RouteObserver] to subscribe to for navigation events.
  @Deprecated('Use BlobPlayback.routeObserver instead. will be removed in 1.5.')
  final RouteObserver<ModalRoute<dynamic>>? routeObserver;

  /// Whether to automatically stop the animation ticker while nothing on screen
  /// can change.
  @Deprecated('Use BlobPlayback.pauseWhen instead. will be removed in 1.5.')
  final bool? autoPauseWhenIdle;

  final bool? _interactive;
  final HitTestBehavior? _hitTestBehavior;

  final BlobPlayback? _playback;

  /// Effective playback and lifecycle configuration.
  BlobPlayback get playback => _resolveEffectivePlayback(
        _playback,
        _autoPauseOffscreen,
        _autoPauseOnAppBackground,
        _autoPauseOnRouteChange,
        autoPauseWhenIdle,
        _autoPlay,
        routeObserver,
      );

  /// Creates a declarative [BlobFlutter] widget.
  const BlobFlutter({
    super.key,
    this.style,
    BlobPlayback? playback,
    this.onStats,
    this.onError,
    this.errorBuilder,
    this.semanticLabel,
    @Deprecated(
        'Use BlobFlutter.controlled(controller: ...) instead. will be removed in 1.5.')
    this.controller,
    @Deprecated(_kLegacyParamDeprecation) int? particleCount,
    @Deprecated(_kLegacyParamDeprecation) double? radius,
    @Deprecated(_kLegacyParamDeprecation) double? pointSize,
    @Deprecated(_kLegacyParamDeprecation) double? speed,
    @Deprecated(_kLegacyParamDeprecation) double? tapScaleFactor,
    @Deprecated(_kLegacyParamDeprecation) double? touchRadiusFactor,
    @Deprecated(_kLegacyParamDeprecation) Gradient? gradient,
    @Deprecated(_kLegacyParamDeprecation) bool? isColorAnimated,
    @Deprecated(_kLegacyParamDeprecation) double? colorAnimationSpeed,
    @Deprecated(_kLegacyParamDeprecation) double? waveIntensity,
    @Deprecated(_kLegacyParamDeprecation) bool? hover,
    @Deprecated(_kLegacyParamDeprecation) bool? dragRotation,
    @Deprecated(_kLegacyParamDeprecation) bool? hoverRotation,
    @Deprecated(_kLegacyParamDeprecation) bool? pinchToScale,
    @Deprecated(
        'Use BlobInteraction.none or BlobStyle.interaction instead. will be removed in 1.5.')
    bool? interactive,
    @Deprecated(
        'Use BlobInteraction.hitTestBehavior instead. will be removed in 1.5.')
    HitTestBehavior? hitTestBehavior,
    @Deprecated(_kLegacyParamDeprecation) double? rotationX,
    @Deprecated(_kLegacyParamDeprecation) double? rotationY,
    @Deprecated(_kLegacyParamDeprecation) BlobNoiseType? noiseType,
    @Deprecated(_kLegacyParamDeprecation) BlobCustomNoiseFunction? customNoise,
    @Deprecated('Use BlobPlayback.pauseWhen instead. will be removed in 1.5.')
    bool? autoPauseOffscreen,
    @Deprecated('Use BlobPlayback.pauseWhen instead. will be removed in 1.5.')
    bool? autoPauseOnAppBackground,
    @Deprecated('Use BlobPlayback.pauseWhen instead. will be removed in 1.5.')
    bool? autoPauseOnRouteChange,
    @Deprecated(
        'Use BlobPlayback.routeObserver instead. will be removed in 1.5.')
    this.routeObserver,
    @Deprecated('Use BlobPlayback.pauseWhen instead. will be removed in 1.5.')
    this.autoPauseWhenIdle,
    @Deprecated(
        'Use playback: BlobPlayback(autoPlay: ...) instead. will be removed in 1.5.')
    bool? autoPlay,
    @Deprecated(
        'Configure onError or BlobErrorHandler instead. will be removed in 1.5.')
    this.silentErrorLogging,
    @Deprecated(_kLegacyParamDeprecation) bool? autoFit,
    @Deprecated(_kLegacyParamDeprecation) double? radiusFactor,
    @Deprecated(_kLegacyParamDeprecation) bool? webTemporalInterleaving,
    @Deprecated(_kLegacyParamDeprecation) int? maxWebParticles,
    @Deprecated(_kLegacyParamDeprecation) bool? isComplex,
    @Deprecated(_kLegacyParamDeprecation) bool? enableDepthSort,
    @Deprecated(_kLegacyParamDeprecation) bool? enableDepthCueing,
    @Deprecated(_kLegacyParamDeprecation) double? depthCueingFactor,
    @Deprecated(_kLegacyParamDeprecation) BlendMode? blendMode,
    @Deprecated(_kLegacyParamDeprecation) int? maxFps,
    @Deprecated(
        'Use BlobFlutter.test(testShaderAssetPath: ...) instead. will be removed in 1.5.')
    this.testShaderAssetPath,
    @Deprecated(
        'Use BlobFlutter.test(workerFactory: ...) instead. will be removed in 1.5.')
    this.workerFactory,
  })  : _particleCount = particleCount,
        _radius = radius,
        _pointSize = pointSize,
        _speed = speed,
        _tapScaleFactor = tapScaleFactor,
        _touchRadiusFactor = touchRadiusFactor,
        _gradient = gradient,
        _isColorAnimated = isColorAnimated,
        _colorAnimationSpeed = colorAnimationSpeed,
        _waveIntensity = waveIntensity,
        _hover = hover,
        _dragRotation = dragRotation,
        _hoverRotation = hoverRotation,
        _pinchToScale = pinchToScale,
        _interactive = interactive,
        _hitTestBehavior = hitTestBehavior,
        _rotationX = rotationX,
        _rotationY = rotationY,
        _noiseType = noiseType,
        _customNoise = customNoise,
        _autoPauseOffscreen = autoPauseOffscreen,
        _autoPauseOnAppBackground = autoPauseOnAppBackground,
        _autoPauseOnRouteChange = autoPauseOnRouteChange,
        _autoFit = autoFit,
        _radiusFactor = radiusFactor,
        _webTemporalInterleaving = webTemporalInterleaving,
        _maxWebParticles = maxWebParticles,
        _isComplex = isComplex,
        _enableDepthSort = enableDepthSort,
        _enableDepthCueing = enableDepthCueing,
        _depthCueingFactor = depthCueingFactor,
        _blendMode = blendMode,
        _maxFps = maxFps,
        _autoPlay = autoPlay,
        _playback = playback,
        assert(
          playback == null ||
              (autoPauseOffscreen == null &&
                  autoPauseOnAppBackground == null &&
                  autoPauseOnRouteChange == null &&
                  autoPauseWhenIdle == null &&
                  autoPlay == null &&
                  routeObserver == null),
          'Use either playback or the deprecated flat parameters, not both.',
        ),
        assert(
          maxFps == null || maxFps > 0,
          "BlobFlutter: 'maxFps' must be positive or null (received $maxFps). "
          'Example fix: BlobFlutter(maxFps: 30).',
        ),
        assert(
          maxWebParticles == null || maxWebParticles > 0,
          "BlobFlutter: 'maxWebParticles' must be positive or null (received $maxWebParticles). "
          'Example fix: BlobFlutter(maxWebParticles: 3000).',
        ),
        assert(
          radiusFactor == null || (radiusFactor > 0.0 && radiusFactor <= 2.0),
          "BlobFlutter: 'radiusFactor' must be between 0.0 and 2.0 (received $radiusFactor). "
          'Example fix: BlobFlutter(radiusFactor: 0.85).',
        ),
        assert(
          depthCueingFactor == null ||
              (depthCueingFactor >= 0.0 && depthCueingFactor <= 1.0),
          "BlobFlutter: 'depthCueingFactor' must be between 0.0 and 1.0 (received $depthCueingFactor). "
          'Example fix: BlobFlutter(depthCueingFactor: 0.4).',
        ),
        assert(
          particleCount == null || particleCount > 0,
          "BlobFlutter: 'particleCount' must be greater than 0 (received $particleCount). "
          'Example fix: BlobFlutter(particleCount: 5000).',
        ),
        assert(
          radius == null || radius > 0.0,
          "BlobFlutter: 'radius' must be greater than 0.0 (received $radius). "
          'Example fix: BlobFlutter(radius: 150.0).',
        ),
        assert(
          pointSize == null || pointSize > 0.0,
          "BlobFlutter: 'pointSize' must be greater than 0.0 (received $pointSize). "
          'Example fix: BlobFlutter(pointSize: 2.0).',
        ),
        assert(
          speed == null || speed >= 0.0,
          "BlobFlutter: 'speed' must be non-negative (received $speed). "
          'Example fix: BlobFlutter(speed: 1.0).',
        ),
        assert(
          tapScaleFactor == null || tapScaleFactor >= 0.0,
          "BlobFlutter: 'tapScaleFactor' must be non-negative (received $tapScaleFactor). "
          'Example fix: BlobFlutter(tapScaleFactor: 0.40).',
        ),
        assert(
          touchRadiusFactor == null || touchRadiusFactor >= 0.0,
          "BlobFlutter: 'touchRadiusFactor' must be non-negative (received $touchRadiusFactor). "
          'Example fix: BlobFlutter(touchRadiusFactor: 0.30).',
        ),
        assert(
          colorAnimationSpeed == null || colorAnimationSpeed >= 0.0,
          "BlobFlutter: 'colorAnimationSpeed' must be non-negative (received $colorAnimationSpeed). "
          'Example fix: BlobFlutter(colorAnimationSpeed: 1.0).',
        ),
        assert(
          waveIntensity == null || waveIntensity >= 0.0,
          "BlobFlutter: 'waveIntensity' must be non-negative (received $waveIntensity). "
          'Example fix: BlobFlutter(waveIntensity: 1.0).',
        );

  /// Drives a [BlobFlutter] strictly from an external [BlobController].
  ///
  /// Prevents configuration conflicts at compile-time by making it impossible
  /// to pass conflicting [style] parameters alongside the controller.
  const BlobFlutter.controlled({
    super.key,
    required BlobController this.controller,
    BlobPlayback playback = const BlobPlayback(),
    this.onStats,
    this.onError,
    this.errorBuilder,
    this.semanticLabel,
  })  : _playback = playback,
        style = null,
        testShaderAssetPath = null,
        workerFactory = null,
        _particleCount = null,
        _radius = null,
        _pointSize = null,
        _speed = null,
        _tapScaleFactor = null,
        _touchRadiusFactor = null,
        _gradient = null,
        _isColorAnimated = null,
        _colorAnimationSpeed = null,
        _waveIntensity = null,
        _hover = null,
        _dragRotation = null,
        _hoverRotation = null,
        _pinchToScale = null,
        _interactive = null,
        _hitTestBehavior = null,
        _rotationX = null,
        _rotationY = null,
        _noiseType = null,
        _customNoise = null,
        _autoPauseOffscreen = null,
        _autoPauseOnAppBackground = null,
        _autoPauseOnRouteChange = null,
        routeObserver = null,
        autoPauseWhenIdle = null,
        _autoFit = null,
        _radiusFactor = null,
        _webTemporalInterleaving = null,
        _maxWebParticles = null,
        _isComplex = null,
        _enableDepthSort = null,
        _enableDepthCueing = null,
        _depthCueingFactor = null,
        _blendMode = null,
        _maxFps = null,
        _autoPlay = null,
        silentErrorLogging = null;

  /// Internal testing constructor allowing test shader injection or mocked workers.
  @visibleForTesting
  const BlobFlutter.test({
    super.key,
    this.controller,
    this.style,
    BlobPlayback playback = const BlobPlayback(),
    this.onStats,
    this.onError,
    this.errorBuilder,
    this.semanticLabel,
    this.testShaderAssetPath,
    this.workerFactory,
  })  : _playback = playback,
        _particleCount = null,
        _radius = null,
        _pointSize = null,
        _speed = null,
        _tapScaleFactor = null,
        _touchRadiusFactor = null,
        _gradient = null,
        _isColorAnimated = null,
        _colorAnimationSpeed = null,
        _waveIntensity = null,
        _hover = null,
        _dragRotation = null,
        _hoverRotation = null,
        _pinchToScale = null,
        _interactive = null,
        _hitTestBehavior = null,
        _rotationX = null,
        _rotationY = null,
        _noiseType = null,
        _customNoise = null,
        _autoPauseOffscreen = null,
        _autoPauseOnAppBackground = null,
        _autoPauseOnRouteChange = null,
        routeObserver = null,
        autoPauseWhenIdle = null,
        _autoFit = null,
        _radiusFactor = null,
        _webTemporalInterleaving = null,
        _maxWebParticles = null,
        _isComplex = null,
        _enableDepthSort = null,
        _enableDepthCueing = null,
        _depthCueingFactor = null,
        _blendMode = null,
        _maxFps = null,
        _autoPlay = null,
        silentErrorLogging = null;

  /// Returns a list of parameter names passed directly to [BlobFlutter] that
  /// conflict with an attached [controller].
  static List<String> findConflictingParameters(BlobFlutter w) {
    if (w.controller == null) return const [];
    final list = <String>[];
    if (w.style != null) list.add('style');
    if (w._particleCount != null) list.add('particleCount');
    if (w._radius != null) list.add('radius');
    if (w._pointSize != null) list.add('pointSize');
    if (w._speed != null) list.add('speed');
    if (w._tapScaleFactor != null) list.add('tapScaleFactor');
    if (w._touchRadiusFactor != null) list.add('touchRadiusFactor');
    if (w._gradient != null) list.add('gradient');
    if (w._isColorAnimated != null) list.add('isColorAnimated');
    if (w._colorAnimationSpeed != null) list.add('colorAnimationSpeed');
    if (w._waveIntensity != null) list.add('waveIntensity');
    if (w._hover != null) list.add('hover');
    if (w._dragRotation != null) list.add('dragRotation');
    if (w._hoverRotation != null) list.add('hoverRotation');
    if (w._pinchToScale != null) list.add('pinchToScale');
    if (w._rotationX != null) list.add('rotationX');
    if (w._rotationY != null) list.add('rotationY');
    if (w._noiseType != null) list.add('noiseType');
    if (w._customNoise != null) list.add('customNoise');
    if (w._autoFit != null) list.add('autoFit');
    if (w._radiusFactor != null) list.add('radiusFactor');
    if (w._webTemporalInterleaving != null) list.add('webTemporalInterleaving');
    if (w._maxWebParticles != null) list.add('maxWebParticles');
    if (w._isComplex != null) list.add('isComplex');
    if (w._enableDepthSort != null) list.add('enableDepthSort');
    if (w._enableDepthCueing != null) list.add('enableDepthCueing');
    if (w._depthCueingFactor != null) list.add('depthCueingFactor');
    if (w._blendMode != null) list.add('blendMode');
    if (w._maxFps != null) list.add('maxFps');
    if (w._interactive != null) list.add('interactive');
    if (w._hitTestBehavior != null) list.add('hitTestBehavior');
    return list;
  }

  // ── Legacy Getters (1.1.0 backward compatibility) ──────────────────────────

  /// Whether the blob automatically resizes its radius to fit parent bounds.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get autoFit => BlobFlutter._legacyGetter(
      'autoFit', _autoFit ?? (effectiveStyle.shape.size is BlobSizeFit));

  /// Multiplier applied to half the minimum container dimension when autoFit is enabled.
  @Deprecated(_kLegacyGetterDeprecation)
  double get radiusFactor {
    final rf = _radiusFactor;
    final size = effectiveStyle.shape.size;
    final double factor;
    if (rf != null) {
      factor = rf;
    } else if (size is BlobSizeFit) {
      factor = size.factor;
    } else {
      factor = 0.85;
    }
    return BlobFlutter._legacyGetter('radiusFactor', factor);
  }

  /// Whether temporal interleaving is enabled on Flutter Web.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get webTemporalInterleaving => BlobFlutter._legacyGetter(
      'webTemporalInterleaving',
      _webTemporalInterleaving ??
          effectiveStyle.performance.web?.temporalInterleaving ??
          effectiveStyle.performance.temporalInterleaving);

  /// Clamping limit applied to particle count on Flutter Web to protect performance.
  @Deprecated(_kLegacyGetterDeprecation)
  int get maxWebParticles => BlobFlutter._legacyGetter(
      'maxWebParticles',
      _maxWebParticles ??
          controller?.performance.web?.maxParticles ??
          effectiveStyle.performance.web?.maxParticles ??
          3000);

  /// Whether temporal interleaving / striding across frames is enabled.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get isComplex => BlobFlutter._legacyGetter('isComplex',
      _isComplex ?? effectiveStyle.performance.temporalInterleaving);

  /// Whether depth sorting is enabled.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get enableDepthSort => BlobFlutter._legacyGetter('enableDepthSort',
      _enableDepthSort ?? effectiveStyle.performance.allowDepthCueing);

  /// Whether depth-cueing is enabled.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get enableDepthCueing => BlobFlutter._legacyGetter('enableDepthCueing',
      _enableDepthCueing ?? (effectiveStyle.shape.depthCueing > 0.0));

  /// Intensity of depth-cueing perspective scaling.
  @Deprecated(_kLegacyGetterDeprecation)
  double get depthCueingFactor {
    final dcf = _depthCueingFactor;
    final double cueing;
    if (dcf != null) {
      cueing = dcf;
    } else {
      final dc = effectiveStyle.shape.depthCueing;
      cueing = dc > 0.0 ? dc : 0.4;
    }
    return BlobFlutter._legacyGetter('depthCueingFactor', cueing);
  }

  /// Upper bound on animation frames computed per second.
  @Deprecated(_kLegacyGetterDeprecation)
  int? get maxFps => BlobFlutter._legacyGetter(
      'maxFps', _maxFps ?? effectiveStyle.performance.maxFrameRate);

  /// Total number of particles.
  @Deprecated(_kLegacyGetterDeprecation)
  int get particleCount => BlobFlutter._legacyGetter(
      'particleCount', _particleCount ?? effectiveStyle.shape.particleCount);

  /// Base unscaled radius of the 3D particle sphere.
  @Deprecated(_kLegacyGetterDeprecation)
  double get radius {
    final r = _radius;
    final double rad;
    if (r != null) {
      rad = r;
    } else {
      final size = effectiveStyle.shape.size;
      if (size is BlobSizeFixed) {
        rad = size.radius;
      } else {
        rad = 150.0;
      }
    }
    return BlobFlutter._legacyGetter('radius', rad);
  }

  /// Visual diameter of each rendered particle point in logical pixels.
  @Deprecated(_kLegacyGetterDeprecation)
  double get pointSize => BlobFlutter._legacyGetter(
      'pointSize', _pointSize ?? effectiveStyle.shape.particleSize);

  /// Impulse intensity multiplier applied to particle dispersion upon touch/tap.
  @Deprecated(_kLegacyGetterDeprecation)
  double get tapScaleFactor => BlobFlutter._legacyGetter('tapScaleFactor',
      _tapScaleFactor ?? effectiveStyle.interaction.sensitivity);

  /// Area of influence multiplier for interactive pointer touches.
  @Deprecated(_kLegacyGetterDeprecation)
  double get touchRadiusFactor => BlobFlutter._legacyGetter('touchRadiusFactor',
      _touchRadiusFactor ?? effectiveStyle.interaction.hoverRadius);

  /// The color gradient applied to particles via the GPU fragment shader.
  @Deprecated(_kLegacyGetterDeprecation)
  Gradient get gradient => BlobFlutter._legacyGetter(
      'gradient', _gradient ?? effectiveStyle.colors.gradient);

  /// The canvas blend mode applied when drawing particle points.
  @Deprecated(_kLegacyGetterDeprecation)
  BlendMode get blendMode => BlobFlutter._legacyGetter(
      'blendMode', _blendMode ?? effectiveStyle.colors.blendMode);

  /// Playback speed multiplier for procedural noise deformations.
  @Deprecated(_kLegacyGetterDeprecation)
  double get speed =>
      BlobFlutter._legacyGetter('speed', _speed ?? effectiveStyle.motion.speed);

  /// Whether the shader gradient dynamically flows across particles over time.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get isColorAnimated => BlobFlutter._legacyGetter('isColorAnimated',
      _isColorAnimated ?? (effectiveStyle.colors.flow > 0.0));

  /// Speed multiplier for the GPU color gradient flow animation.
  @Deprecated(_kLegacyGetterDeprecation)
  double get colorAnimationSpeed {
    final cas = _colorAnimationSpeed;
    final double flowSpeed;
    if (cas != null) {
      flowSpeed = cas;
    } else {
      final flow = effectiveStyle.colors.flow;
      flowSpeed = flow > 0.0 ? flow : 1.0;
    }
    return BlobFlutter._legacyGetter('colorAnimationSpeed', flowSpeed);
  }

  /// Intensity of wave distortion applied to the color shader.
  @Deprecated(_kLegacyGetterDeprecation)
  double get waveIntensity => BlobFlutter._legacyGetter(
      'waveIntensity', _waveIntensity ?? effectiveStyle.colors.shimmer);

  /// Whether particles disperse and react to mouse cursor hovering.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get hover => BlobFlutter._legacyGetter(
      'hover',
      _hover ??
          effectiveStyle.interaction.gestures.contains(BlobGesture.hover));

  /// Whether mouse/touch drag gestures rotate the 3D object.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get dragRotation => BlobFlutter._legacyGetter(
      'dragRotation',
      _dragRotation ??
          effectiveStyle.interaction.gestures.contains(BlobGesture.rotate));

  /// Whether moving the mouse cursor applies subtle 3D tilt.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get hoverRotation => BlobFlutter._legacyGetter(
      'hoverRotation',
      _hoverRotation ??
          effectiveStyle.interaction.gestures.contains(BlobGesture.tilt));

  /// Whether multi-touch pinch-to-scale zooming is enabled.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get pinchToScale => BlobFlutter._legacyGetter(
      'pinchToScale',
      _pinchToScale ??
          effectiveStyle.interaction.gestures.contains(BlobGesture.zoom));

  /// Initial orientation angle around the X-axis in radians.
  @Deprecated(_kLegacyGetterDeprecation)
  double get rotationX => BlobFlutter._legacyGetter(
      'rotationX', _rotationX ?? effectiveStyle.shape.initialRotation.x);

  /// Initial orientation angle around the Y-axis in radians.
  @Deprecated(_kLegacyGetterDeprecation)
  double get rotationY => BlobFlutter._legacyGetter(
      'rotationY', _rotationY ?? effectiveStyle.shape.initialRotation.y);

  /// The procedural mathematical deformation algorithm used.
  @Deprecated(_kLegacyGetterDeprecation)
  BlobNoiseType get noiseType => BlobFlutter._legacyGetter(
      'noiseType', _noiseType ?? effectiveStyle.shape.noise.type);

  /// User-defined procedural noise algorithm.
  @Deprecated(_kLegacyGetterDeprecation)
  BlobCustomNoiseFunction? get customNoise => BlobFlutter._legacyGetter(
      'customNoise', _customNoise ?? effectiveStyle.shape.noise.function);

  /// Whether the blob responds to touch, drag, and mouse interactions.
  @Deprecated(
      'Use BlobInteraction.none or BlobStyle.interaction instead. will be removed in 1.5.')
  bool get interactive {
    final i = controller?.style.interaction ?? effectiveStyle.interaction;
    return BlobFlutter._legacyGetter(
      'interactive',
      _interactive ?? (i.gestures.isNotEmpty || i.sensitivity > 0.0),
    );
  }

  /// How pointer events should be hit-tested by the blob container.
  @Deprecated(
      'Use BlobInteraction.hitTestBehavior instead. will be removed in 1.5.')
  HitTestBehavior get hitTestBehavior => BlobFlutter._legacyGetter(
      'hitTestBehavior',
      _hitTestBehavior ??
          controller?.style.interaction.hitTestBehavior ??
          effectiveStyle.interaction.hitTestBehavior);

  /// Whether to automatically pause the animation ticker and computation
  /// when the widget scrolls offscreen or is outside the visible screen viewport.
  @Deprecated('Use BlobPlayback.pauseWhen instead. will be removed in 1.5.')
  bool get autoPauseOffscreen => BlobFlutter._legacyGetter(
      'autoPauseOffscreen',
      _autoPauseOffscreen ??
          playback.pauseWhen.contains(BlobPauseReason.offscreen));

  /// Whether to automatically pause the animation ticker and computation
  /// when the application is in the background, minimized, or inactive.
  @Deprecated('Use BlobPlayback.pauseWhen instead. will be removed in 1.5.')
  bool get autoPauseOnAppBackground => BlobFlutter._legacyGetter(
      'autoPauseOnAppBackground',
      _autoPauseOnAppBackground ??
          playback.pauseWhen.contains(BlobPauseReason.appInBackground));

  /// Whether to automatically pause the animation ticker and computation
  /// when the current navigation route is covered, navigated away from, or inactive.
  @Deprecated('Use BlobPlayback.pauseWhen instead. will be removed in 1.5.')
  bool get autoPauseOnRouteChange => BlobFlutter._legacyGetter(
      'autoPauseOnRouteChange',
      _autoPauseOnRouteChange ??
          playback.pauseWhen.contains(BlobPauseReason.routeCovered));

  /// Whether the animation loop starts playing automatically.
  @Deprecated('Use BlobPlayback.autoPlay instead. will be removed in 1.5.')
  bool? get autoPlay =>
      BlobFlutter._legacyGetter('autoPlay', _autoPlay ?? _playback?.autoPlay);

  @override
  State<BlobFlutter> createState() => _ParticleBlobState();
}
