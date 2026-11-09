import 'dart:async';
import 'dart:math' as math;
import 'package:blob_flutter/blob_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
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
  @Deprecated('Configure onError or BlobErrorHandler instead. Will be removed in 2.0.')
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

  /// Whether to automatically pause the animation ticker and computation
  /// when the widget scrolls offscreen or is outside the visible screen viewport.
  @Deprecated('Use BlobPlayback.pauseWhen instead. Will be removed in 2.0.')
  final bool? autoPauseOffscreen;

  /// Whether to automatically pause the animation ticker and computation
  /// when the application is in the background, minimized, or inactive.
  @Deprecated('Use BlobPlayback.pauseWhen instead. Will be removed in 2.0.')
  final bool? autoPauseOnAppBackground;

  /// Whether to automatically pause the animation ticker and computation
  /// when the current navigation route is covered, navigated away from, or inactive.
  @Deprecated('Use BlobPlayback.pauseWhen instead. Will be removed in 2.0.')
  final bool? autoPauseOnRouteChange;

  /// Optional [RouteObserver] to subscribe to for navigation events.
  @Deprecated('Use BlobPlayback.routeObserver instead. Will be removed in 2.0.')
  final RouteObserver<ModalRoute<dynamic>>? routeObserver;

  /// Whether to automatically stop the animation ticker while nothing on screen
  /// can change.
  @Deprecated('Use BlobPlayback.pauseWhen instead. Will be removed in 2.0.')
  final bool? autoPauseWhenIdle;

  /// Whether the blob responds to touch, drag, and mouse interactions.
  @Deprecated('Use BlobInteraction.none or BlobStyle.interaction instead. Will be removed in 2.0.')
  final bool? interactive;

  /// How pointer events should be hit-tested by the blob container.
  @Deprecated('Use BlobInteraction.hitTestBehavior instead. Will be removed in 2.0.')
  final HitTestBehavior? hitTestBehavior;

  final BlobPlayback? _playback;

  /// Effective playback and lifecycle configuration.
  BlobPlayback get playback => _resolveEffectivePlayback(
        _playback,
        autoPauseOffscreen,
        autoPauseOnAppBackground,
        autoPauseOnRouteChange,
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
    @Deprecated('Use BlobFlutter.controlled(controller: ...) instead. Will be removed in 2.0.')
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
    @Deprecated('Use BlobInteraction.none or BlobStyle.interaction instead. Will be removed in 2.0.')
    this.interactive,
    @Deprecated('Use BlobInteraction.hitTestBehavior instead. Will be removed in 2.0.')
    this.hitTestBehavior,
    @Deprecated(_kLegacyParamDeprecation) double? rotationX,
    @Deprecated(_kLegacyParamDeprecation) double? rotationY,
    @Deprecated(_kLegacyParamDeprecation) BlobNoiseType? noiseType,
    @Deprecated(_kLegacyParamDeprecation) BlobCustomNoiseFunction? customNoise,
    @Deprecated('Use BlobPlayback.pauseWhen instead. Will be removed in 2.0.')
    this.autoPauseOffscreen,
    @Deprecated('Use BlobPlayback.pauseWhen instead. Will be removed in 2.0.')
    this.autoPauseOnAppBackground,
    @Deprecated('Use BlobPlayback.pauseWhen instead. Will be removed in 2.0.')
    this.autoPauseOnRouteChange,
    @Deprecated('Use BlobPlayback.routeObserver instead. Will be removed in 2.0.')
    this.routeObserver,
    @Deprecated('Use BlobPlayback.pauseWhen instead. Will be removed in 2.0.')
    this.autoPauseWhenIdle,
    @Deprecated('Use playback: BlobPlayback(autoPlay: ...) instead. Will be removed in 2.0.')
    bool? autoPlay,
    @Deprecated('Configure onError or BlobErrorHandler instead. Will be removed in 2.0.')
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
    @Deprecated('Use BlobFlutter.test(testShaderAssetPath: ...) instead. Will be removed in 2.0.')
    this.testShaderAssetPath,
    @Deprecated('Use BlobFlutter.test(workerFactory: ...) instead. Will be removed in 2.0.')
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
        _rotationX = rotationX,
        _rotationY = rotationY,
        _noiseType = noiseType,
        _customNoise = customNoise,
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
        interactive = null,
        hitTestBehavior = null,
        _rotationX = null,
        _rotationY = null,
        _noiseType = null,
        _customNoise = null,
        autoPauseOffscreen = null,
        autoPauseOnAppBackground = null,
        autoPauseOnRouteChange = null,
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
        interactive = null,
        hitTestBehavior = null,
        _rotationX = null,
        _rotationY = null,
        _noiseType = null,
        _customNoise = null,
        autoPauseOffscreen = null,
        autoPauseOnAppBackground = null,
        autoPauseOnRouteChange = null,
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
    return list;
  }

  @override
  State<BlobFlutter> createState() => _ParticleBlobState();
}
