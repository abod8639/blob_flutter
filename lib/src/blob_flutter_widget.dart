import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'blob_controller.dart';
import 'blob_deprecation.dart';
import 'blob_input_listener.dart';
import 'blob_math.dart';
import 'blob_noise_type.dart';
import 'blob_painter.dart';
import 'blob_particle_coordinator.dart';
import 'blob_shader_coordinator.dart';
import 'blob_shader_helper.dart';
import 'blob_style.dart';
import 'blob_touch_manager.dart';
import 'blob_visibility_manager.dart';
import 'blob_worker.dart';
import 'errors/blob_error.dart';
import 'playback/blob_playback.dart';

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

  /// Immutable configuration applied to the internally owned controller.
  ///
  /// Ignored (and reported as a conflict) when [controller] is provided; pass
  /// the style to `BlobController(style: ...)` instead.
  final BlobStyle? style;

  /// Called about once per second while animating with rendering statistics
  /// (frame rate, compute time). Useful for tuning [BlobPerformance] and
  /// [BlobShape.particles] on target devices.
  final ValueChanged<BlobFrameStats>? onStats;

  /// The configuration this widget requests: [style] (or the defaults) with
  /// any deprecated per-property parameters applied on top.
  BlobStyle get effectiveStyle {
    final BlobStyle base = style ?? const BlobStyle();
    if (!_hasLegacyParameters) return base;
    final shape = base.shape;
    final motion = base.motion;
    final colors = base.colors;
    final interaction = base.interaction;
    final performance = base.performance;
    final bool cueing = _enableDepthCueing ?? shape.depthCueing > 0.0;
    final double depthStrength =
        _depthCueingFactor ?? (shape.depthCueing > 0.0 ? shape.depthCueing : 0.4);
    final bool colorAnimated = _isColorAnimated ?? colors.flow > 0.0;
    final double flowSpeed =
        _colorAnimationSpeed ?? (colors.flow > 0.0 ? colors.flow : 1.0);

    final BlobSize size;
    if (_autoFit == true) {
      size = BlobSize.fit(factor: _radiusFactor ?? 0.85);
    } else if (_radius != null) {
      size = BlobSize.fixed(_radius);
    } else if (_radiusFactor != null && shape.size is BlobSizeFit) {
      size = BlobSize.fit(factor: _radiusFactor);
    } else {
      size = shape.size;
    }

    return BlobStyle(
      shape: shape.copyWith(
        size: size,
        particleCount: _particleCount,
        particleSize: _pointSize,
        noise: _noiseType != null || _customNoise != null
            ? BlobNoise.fromType(
                _noiseType ?? shape.noise.type,
                _customNoise ?? shape.noise.function,
              )
            : null,
        depthCueing: cueing ? depthStrength : 0.0,
        initialRotation: (_rotationX != null || _rotationY != null)
            ? BlobRotation(
                x: _rotationX ?? shape.initialRotation.x,
                y: _rotationY ?? shape.initialRotation.y,
              )
            : null,
      ),
      motion: motion.copyWith(speed: _speed),
      colors: colors.copyWith(
        gradient: _gradient,
        flow: colorAnimated ? flowSpeed : 0.0,
        shimmer: _waveIntensity,
        blendMode: _blendMode,
      ),
      interaction: interaction.copyWith(
        rotate: _dragRotation,
        zoom: _pinchToScale,
        hover: _hover,
        tilt: _hoverRotation,
        strength: _tapScaleFactor,
        reach: _touchRadiusFactor,
        hitTestBehavior: hitTestBehavior ?? interaction.hitTestBehavior,
        enabled: interactive ?? interaction.enabled,
      ),
      performance: performance.copyWith(
        maxFps: _maxFps,
        interleave: _isComplex,
        allowDepthCueing: _enableDepthSort,
        webMaxParticles: _maxWebParticles,
        webInterleave: _webTemporalInterleaving,
      ),
    );
  }

  static T _legacyGetter<T>(String name, T value) {
    BlobDeprecation.getter(name);
    return value;
  }

  /// The deprecated constructor parameters, by name (null when not passed).
  Map<String, Object?> get _legacyParameters => {
        'particleCount': _particleCount,
        'radius': _radius,
        'pointSize': _pointSize,
        'speed': _speed,
        'tapScaleFactor': _tapScaleFactor,
        'touchRadiusFactor': _touchRadiusFactor,
        'gradient': _gradient,
        'isColorAnimated': _isColorAnimated,
        'colorAnimationSpeed': _colorAnimationSpeed,
        'waveIntensity': _waveIntensity,
        'hover': _hover,
        'dragRotation': _dragRotation,
        'hoverRotation': _hoverRotation,
        'pinchToScale': _pinchToScale,
        'rotationX': _rotationX,
        'rotationY': _rotationY,
        'noiseType': _noiseType,
        'customNoise': _customNoise,
        'autoFit': _autoFit,
        'radiusFactor': _radiusFactor,
        'webTemporalInterleaving': _webTemporalInterleaving,
        'maxWebParticles': _maxWebParticles,
        'isComplex': _isComplex,
        'enableDepthSort': _enableDepthSort,
        'enableDepthCueing': _enableDepthCueing,
        'depthCueingFactor': _depthCueingFactor,
        'blendMode': _blendMode,
        'maxFps': _maxFps,
      };

  bool get _hasLegacyParameters =>
      _particleCount != null ||
      _radius != null ||
      _pointSize != null ||
      _speed != null ||
      _tapScaleFactor != null ||
      _touchRadiusFactor != null ||
      _gradient != null ||
      _isColorAnimated != null ||
      _colorAnimationSpeed != null ||
      _waveIntensity != null ||
      _hover != null ||
      _dragRotation != null ||
      _hoverRotation != null ||
      _pinchToScale != null ||
      _rotationX != null ||
      _rotationY != null ||
      _noiseType != null ||
      _customNoise != null ||
      _autoFit != null ||
      _radiusFactor != null ||
      _webTemporalInterleaving != null ||
      _maxWebParticles != null ||
      _isComplex != null ||
      _enableDepthSort != null ||
      _enableDepthCueing != null ||
      _depthCueingFactor != null ||
      _blendMode != null ||
      _maxFps != null;

  /// Whether the blob automatically resizes its radius to fit the parent container bounds.
  ///
  /// When `true` and the container has bounded dimensions, the radius is calculated
  /// dynamically as `(min(width, height) / 2.0) * radiusFactor`.
  ///
  /// Default: `false`.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get autoFit =>
      _legacyGetter('autoFit', effectiveStyle.shape.size is BlobSizeFit);

  /// Multiplier applied to half the minimum container dimension when [autoFit] is enabled.
  ///
  /// Default: 0.85 (leaves 15% breathing room for wave undulations and particle displacement).
  @Deprecated(_kLegacyGetterDeprecation)
  double get radiusFactor => _legacyGetter(
      'radiusFactor',
      _radiusFactor ??
          switch (effectiveStyle.shape.size) {
            BlobSizeFit(:final factor) => factor,
            _ => 0.85,
          });

  /// Whether temporal interleaving is enabled on Flutter Web to alternate particle updates
  /// across successive frames for smooth 60 FPS performance on single-threaded JavaScript.
  ///
  /// Default: `true`.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get webTemporalInterleaving => _legacyGetter(
      'webTemporalInterleaving', effectiveStyle.performance.webInterleave);

  /// Maximum particle cap automatically enforced when running on Flutter Web.
  ///
  /// Prevents single-threaded JavaScript main event loop lockups when high particle counts
  /// (e.g. 5,000 to 10,000) are configured for native platforms.
  /// Default: `3000`. Set to `null` to disable capping.
  @Deprecated(_kLegacyGetterDeprecation)
  int? get maxWebParticles => _legacyGetter(
      'maxWebParticles', effectiveStyle.performance.webMaxParticles);

  /// Whether temporal interleaving / striding across frames is enabled.
  ///
  /// When `true`, particle projection is interleaved across alternating frames
  /// (even and odd strides) to cut CPU computation time in half.
  /// When `false` (default), all particles are computed fully on every frame.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get isComplex =>
      _legacyGetter('isComplex', effectiveStyle.performance.interleave);

  /// Whether depth sorting (Painter's algorithm: back-to-front rendering) is enabled.
  ///
  /// When `true` (default), particles are sorted by their 3D depth (Z) so that
  /// foreground particles properly occlude background particles.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get enableDepthSort =>
      _legacyGetter('enableDepthSort', effectiveStyle.performance.depthEffects);

  /// Whether depth-cueing (size attenuation across depth slices) is enabled.
  ///
  /// When `true` (default), distant particles appear smaller and nearer particles appear larger.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get enableDepthCueing =>
      _legacyGetter('enableDepthCueing', effectiveStyle.shape.depthCueing > 0.0);

  /// Intensity of depth-cueing perspective scaling. Range: `[0.0, 1.0]`. Default: 0.4.
  @Deprecated(_kLegacyGetterDeprecation)
  double get depthCueingFactor => _legacyGetter(
      'depthCueingFactor',
      _depthCueingFactor ??
          (effectiveStyle.shape.depthCueing > 0.0
              ? effectiveStyle.shape.depthCueing
              : 0.4));

  /// Upper bound on animation frames computed per second.
  ///
  /// Default: `null` (follows the display refresh rate). Setting `30` for
  /// decorative backgrounds roughly halves CPU, GPU and battery usage on 60 Hz
  /// screens, and more on 90/120 Hz screens.
  @Deprecated(_kLegacyGetterDeprecation)
  int? get maxFps => _legacyGetter('maxFps', effectiveStyle.performance.maxFps);

  /// Total number of particles. Default: 5000.
  @Deprecated(_kLegacyGetterDeprecation)
  int get particleCount =>
      _legacyGetter('particleCount', effectiveStyle.shape.particleCount);

  /// Base unscaled radius of the 3D particle sphere or planar surface in logical pixels.
  @Deprecated(_kLegacyGetterDeprecation)
  double get radius => _legacyGetter(
      'radius',
      switch (effectiveStyle.shape.size) {
        BlobSizeFixed(:final radius) => radius,
        _ => 150.0,
      });

  /// Visual diameter of each rendered particle point in logical pixels.
  @Deprecated(_kLegacyGetterDeprecation)
  double get pointSize =>
      _legacyGetter('pointSize', effectiveStyle.shape.particleSize);

  /// Optional external [BlobController] to inspect and dynamically modify blob
  /// properties (radius, rotation, speed, noise type, colors, dispersion) at runtime.
  ///
  /// When provided, the widget binds to this controller. When `null`, an internal
  /// controller is automatically created and managed by the widget's lifecycle.
  final BlobController? controller;

  /// Impulse intensity multiplier applied to particle dispersion upon touch, tap, or click.
  @Deprecated(_kLegacyGetterDeprecation)
  double get tapScaleFactor =>
      _legacyGetter('tapScaleFactor', effectiveStyle.interaction.strength);

  /// Area of influence multiplier for interactive pointer touches relative to [radius].
  @Deprecated(_kLegacyGetterDeprecation)
  double get touchRadiusFactor =>
      _legacyGetter('touchRadiusFactor', effectiveStyle.interaction.reach);

  /// The color gradient applied to particles via the GPU fragment shader.
  @Deprecated(_kLegacyGetterDeprecation)
  Gradient get gradient =>
      _legacyGetter('gradient', effectiveStyle.colors.gradient);

  /// The canvas blend mode applied when drawing particle points.
  ///
  /// Defaults to [BlendMode.srcOver]. Using additive blend modes like
  /// [BlendMode.plus] or [BlendMode.screen] produces vivid neon and glowing visuals.
  @Deprecated(_kLegacyGetterDeprecation)
  BlendMode get blendMode =>
      _legacyGetter('blendMode', effectiveStyle.colors.blendMode);

  /// Playback speed multiplier for procedural noise deformations and wave undulations.
  @Deprecated(_kLegacyGetterDeprecation)
  double get speed => _legacyGetter('speed', effectiveStyle.motion.speed);

  /// Whether the shader gradient dynamically flows and shifts across particles over time.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get isColorAnimated =>
      _legacyGetter('isColorAnimated', effectiveStyle.colors.flow > 0.0);

  /// Speed multiplier for the GPU color gradient flow animation.
  @Deprecated(_kLegacyGetterDeprecation)
  double get colorAnimationSpeed => _legacyGetter(
      'colorAnimationSpeed',
      _colorAnimationSpeed ??
          (effectiveStyle.colors.flow > 0.0
              ? effectiveStyle.colors.flow
              : 1.0));

  /// Intensity of wave distortion and refraction shimmer applied to the color shader.
  @Deprecated(_kLegacyGetterDeprecation)
  double get waveIntensity =>
      _legacyGetter('waveIntensity', effectiveStyle.colors.shimmer);

  /// Whether particles disperse and react to mouse cursor hovering without clicking.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get hover => _legacyGetter('hover', effectiveStyle.interaction.hover);

  /// Whether mouse/touch drag gestures rotate and spin the 3D object on the canvas.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get dragRotation =>
      _legacyGetter('dragRotation', effectiveStyle.interaction.rotate);

  /// Whether moving the mouse cursor without clicking applies subtle 3D tilt towards the cursor.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get hoverRotation =>
      _legacyGetter('hoverRotation', effectiveStyle.interaction.tilt);

  /// Whether multi-touch pinch-to-scale zooming is enabled.
  @Deprecated(_kLegacyGetterDeprecation)
  bool get pinchToScale =>
      _legacyGetter('pinchToScale', effectiveStyle.interaction.zoom);

  /// Initial persistent 3D orientation angle around the horizontal X-axis (pitch/tilt) in radians.
  @Deprecated(_kLegacyGetterDeprecation)
  double get rotationX =>
      _legacyGetter('rotationX', effectiveStyle.shape.initialRotation.x);

  /// Initial persistent 3D orientation angle around the vertical Y-axis (yaw/turn) in radians.
  @Deprecated(_kLegacyGetterDeprecation)
  double get rotationY =>
      _legacyGetter('rotationY', effectiveStyle.shape.initialRotation.y);

  /// The procedural mathematical deformation algorithm used to sculpt the particle mesh.
  @Deprecated(_kLegacyGetterDeprecation)
  BlobNoiseType get noiseType =>
      _legacyGetter('noiseType', effectiveStyle.shape.noise.type);

  /// User-defined procedural noise algorithm when [noiseType] is [BlobNoiseType.custom].
  @Deprecated(_kLegacyGetterDeprecation)
  BlobCustomNoiseFunction? get customNoise => _legacyGetter(
      'customNoise', _customNoise ?? effectiveStyle.shape.noise.function);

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
  BlobPlayback get playback {
    final base = _playback ?? const BlobPlayback();
    final bool hasFlat = autoPauseOffscreen != null ||
        autoPauseOnAppBackground != null ||
        autoPauseOnRouteChange != null ||
        autoPauseWhenIdle != null ||
        routeObserver != null;
    if (!hasFlat) return base;
    return base.copyWith(
      pauseWhen: {
        if (autoPauseOffscreen ?? base.pauseWhen.contains(BlobPauseReason.offscreen))
          BlobPauseReason.offscreen,
        if (autoPauseOnAppBackground ?? base.pauseWhen.contains(BlobPauseReason.appInBackground))
          BlobPauseReason.appInBackground,
        if (autoPauseOnRouteChange ?? base.pauseWhen.contains(BlobPauseReason.routeCovered))
          BlobPauseReason.routeCovered,
        if (autoPauseWhenIdle ?? base.pauseWhen.contains(BlobPauseReason.idle))
          BlobPauseReason.idle,
      },
      routeObserver: routeObserver ?? base.routeObserver,
    );
  }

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
  })  : testShaderAssetPath = null,
        workerFactory = null,
        _particleCount = particleCount,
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
        _playback = playback,
        assert(
          playback == null ||
              (autoPauseOffscreen == null &&
                  autoPauseOnAppBackground == null &&
                  autoPauseOnRouteChange == null &&
                  autoPauseWhenIdle == null &&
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
        _maxFps = null;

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
        _maxFps = null;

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

class _ParticleBlobState extends State<BlobFlutter>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  // ── Animation ──────────────────────────────────────────────────────────────

  late final Ticker _ticker;

  /// Ticker timestamp of the last computed frame; `null` until the first frame
  /// after the ticker (re)starts.
  Duration? _lastElapsed;

  /// Vsync jitter allowance when throttling to [BlobController.maxFps], so that
  /// e.g. 30 fps on a 60 Hz display renders every 2nd vsync, not every 3rd.
  static const int _frameIntervalToleranceMicros = 2000;

  /// Display frame period, used to wake a throttled ticker just before the
  /// vsync its next frame is due on.
  int _framePeriodMicros = 1000000 ~/ 60;

  /// Unmutes the ticker when the next throttled frame is due.
  Timer? _throttleTimer;

  /// Whether the ticker is stopped because nothing on screen can change.
  bool _isIdle = false;

  // ── Statistics (only collected when [BlobFlutter.onStats] is set) ─────────
  Duration? _statsWindowStart;
  int _statsFrames = 0;
  int _statsComputeMicros = 0;

  // ── Adaptive performance ([BlobPerformance.adaptive]) ─────────────────────

  /// Consecutive slow windows before quality steps down one level.
  static const int _adaptiveSlowWindowsToStep = 2;

  /// 0 = full quality, 1 = interleaved frames, 2 = also capped to 30 fps.
  int _adaptiveLevel = 0;
  int _adaptiveSlowWindows = 0;

  /// Current adaptive step-down level (0 = full quality).
  @visibleForTesting
  int get adaptiveLevel => _adaptiveLevel;

  bool get _collectsStats =>
      widget.onStats != null ||
      _controller.adaptive ||
      _controller.hasStatsListeners;

  int? get _effectiveMaxFps {
    final int? maxFps = _controller.maxFps;
    if (_adaptiveLevel < 2) return maxFps;
    return maxFps == null ? 30 : math.min(maxFps, 30);
  }

  void _setAdaptiveLevel(int level) {
    _adaptiveLevel = level;
    _adaptiveSlowWindows = 0;
    _particleCoordinator.forceInterleave = level >= 1;
  }

  /// Continuous animation clock (seconds). Wraps to prevent float precision loss.
  double _time = 0.0;

  /// Drives repaint only on CustomPaint, not the full widget tree.
  final ValueNotifier<int> _frameNotifier = ValueNotifier<int>(0);
  int _frameCount = 0;

  // ── Coordinators & Managers ───────────────────────────────────────────────

  late final BlobVisibilityManager _visibilityManager;
  late final BlobShaderCoordinator _shaderCoordinator;
  late final BlobParticleCoordinator _particleCoordinator;
  final BlobTouchManager _touchManager = BlobTouchManager();

  // ── Controller ─────────────────────────────────────────────────────────────

  late BlobController _controller;
  bool _ownsController = false;
  int _lastParticleCount = 5000;

  // ── Layout & Paint ─────────────────────────────────────────────────────────

  Size _cachedSize = Size.zero;
  Offset _cachedCombinedOffset = Offset.zero;

  final Paint _paint = Paint()
    ..strokeCap = StrokeCap.round
    ..isAntiAlias = true;

  /// Single painter kept for the widget's lifetime. Its fields are refreshed in
  /// [_syncPainter] and [_frameNotifier] triggers the repaint, so frames neither
  /// rebuild widgets nor allocate a new painter.
  late final BlobPainter _painter;

  BlobFlutterException? _lastError;

  /// Gradient used when the controller has none (external controllers).
  late Gradient _fallbackGradient;

  // ── Test Introspection Getters ─────────────────────────────────────────────

  /// Whether the internal animation ticker is currently actively ticking.
  @visibleForTesting
  bool get isTickerActive => _ticker.isActive;

  /// Whether the ticker currently requests frames from the engine.
  @visibleForTesting
  bool get isTickerScheduling => _ticker.isActive && !_ticker.muted;

  /// Whether the widget has detected that it is currently outside the screen viewport.
  @visibleForTesting
  bool get isOffscreen => _visibilityManager.isOffscreen;

  /// Whether the widget has detected that the application is in background/inactive state.
  @visibleForTesting
  bool get isAppInBackground => _visibilityManager.isAppInBackground;

  /// Whether the widget has detected that its hosting route is currently hidden or inactive.
  @visibleForTesting
  bool get isRouteHidden => _visibilityManager.isRouteHidden;

  /// Whether reduced motion has been detected via [MediaQueryData.disableAnimations].
  @visibleForTesting
  bool get isReducedMotion => _visibilityManager.isReducedMotion;

  /// Whether the ticker is stopped because nothing on screen can change.
  @visibleForTesting
  bool get isIdle => _isIdle;

  /// The active [BlobController] driving this blob widget.
  @visibleForTesting
  BlobController get controller => _controller;

  /// Executes a single animation tick for testing deterministic tick handling.
  @visibleForTesting
  void onTickForTesting(Duration elapsed) => _onTick(elapsed);

  // ── Test & Environment Helpers ────────────────────────────────────────────

  bool get _effectiveAutoPlay =>
      widget.playback.autoPlay ??
      (!BlobFlutter.isRunningInTest || BlobFlutter.autoPlayInTests);

  bool get _isErrorSilenced =>
      widget.onError == BlobErrorHandler.ignore || BlobFlutter.isRunningInTest;

  bool get _shouldTickerRun =>
      !_controller.isPaused &&
      !(widget.playback.respectReducedMotion &&
          _visibilityManager.isReducedMotion) &&
      !(widget.playback.pauseWhen.contains(BlobPauseReason.appInBackground) &&
          _visibilityManager.isAppInBackground) &&
      !(widget.playback.pauseWhen.contains(BlobPauseReason.offscreen) &&
          _visibilityManager.isOffscreen) &&
      !(widget.playback.pauseWhen.contains(BlobPauseReason.routeCovered) &&
          _visibilityManager.isRouteHidden) &&
      !(widget.playback.pauseWhen.contains(BlobPauseReason.idle) && _isIdle);

  void _updateCombinedOffset() {
    _cachedCombinedOffset = Offset(
      _controller.centerOffset.dx +
          _controller.alignment.x * (_cachedSize.width / 2.0),
      _controller.centerOffset.dy +
          _controller.alignment.y * (_cachedSize.height / 2.0),
    );
  }

  void _reportControllerConflicts(
    List<String> conflicts,
    String contextDescription,
  ) {
    final exception = BlobControllerConflictException.fromParameters(conflicts);
    if (widget.onError != null && widget.onError != BlobErrorHandler.ignore) {
      widget.onError!(exception, StackTrace.current);
    }
    final bool isSilent = widget.onError == BlobErrorHandler.ignore;
    assert(() {
      if (!isSilent) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: exception,
            stack: StackTrace.current,
            library: 'blob_flutter',
            context: ErrorDescription(contextDescription),
            informationCollector: () => [
              ErrorSummary(
                'Parameters (${conflicts.join(', ')}) were passed alongside an external [controller].',
              ),
              ErrorDescription(
                'When [controller] is provided, it serves as the single source of truth. '
                'Widget-level parameters are ignored.',
              ),
              ErrorHint(
                'Configure these properties directly on the BlobController instance, '
                'or remove them from BlobFlutter.',
              ),
            ],
          ),
        );
      }
      return true;
    }());
  }

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    final conflicts = BlobFlutter.findConflictingParameters(widget);
    if (widget.controller != null && conflicts.isNotEmpty) {
      _reportControllerConflicts(
        conflicts,
        'while initializing BlobFlutter with conflicting parameters',
      );
    }
    WidgetsBinding.instance.addObserver(this);

    _visibilityManager = BlobVisibilityManager(
      onStateChanged: _syncTickerState,
    );
    _shaderCoordinator = BlobShaderCoordinator();
    _particleCoordinator = BlobParticleCoordinator();

    _ownsController = widget.controller == null;
    _fallbackGradient = widget.effectiveStyle.colors.gradient;
    BlobDeprecation.parameters('BlobFlutter', widget._legacyParameters,
        hasStyle: widget.style != null);
    _controller = widget.controller ?? _createOwnedController();

    _lastParticleCount = _controller.effectiveParticleCount;
    _controller.addListener(_onControllerChanged);

    _particleCoordinator.generateBuffers(_lastParticleCount);
    _painter = BlobPainter(
      positions: _particleCoordinator.projectedPoints,
      generation: _frameCount,
      pointSize: _controller.pointSize,
      fallbackGradient: _fallbackGradient,
      paint: _paint,
      repaint: _frameNotifier,
    );
    _syncPainter();
    _loadShader();
    _startWorker();

    _ticker = createTicker(_onTick);
    if (_shouldTickerRun) {
      _ticker.start();
    }
  }

  BlobController _createOwnedController() {
    final BlobStyle base = widget.style ?? const BlobStyle();
    // Deprecated per-property parameters are forwarded so the controller keeps
    // their exact legacy semantics (e.g. a depth factor while cueing is off).
    // The widget already warned about these parameters.
    return BlobDeprecation.silently(() => BlobController(
          style: base,
          isPaused: !_effectiveAutoPlay,
          particleCount: widget._particleCount,
          radius: widget._radius,
          pointSize: widget._pointSize,
          speed: widget._speed,
          tapScaleFactor: widget._tapScaleFactor,
          touchRadiusFactor: widget._touchRadiusFactor,
          gradient: widget._gradient,
          isColorAnimated: widget._isColorAnimated,
          colorAnimationSpeed: widget._colorAnimationSpeed,
          waveIntensity: widget._waveIntensity,
          hover: widget._hover,
          dragRotation: widget._dragRotation,
          hoverRotation: widget._hoverRotation,
          pinchToScale: widget._pinchToScale,
          rotationX: widget._rotationX,
          rotationY: widget._rotationY,
          noiseType: widget._noiseType,
          customNoise: widget._customNoise,
          autoFit: widget._autoFit,
          radiusFactor: widget._radiusFactor,
          webTemporalInterleaving: widget._webTemporalInterleaving,
          maxWebParticles:
              widget._maxWebParticles ?? base.performance.webMaxParticles,
          isComplex: widget._isComplex,
          enableDepthSort: widget._enableDepthSort,
          enableDepthCueing: widget._enableDepthCueing,
          depthCueingFactor: widget._depthCueingFactor,
          blendMode: widget._blendMode,
          maxFps: widget._maxFps,
        ));
  }

  /// Forwards changes of deprecated per-property parameters to the owned
  /// controller. A parameter that is removed falls back to [BlobFlutter.style].
  void _applyLegacyParameterChanges(BlobFlutter old) {
    final BlobFlutter w = widget;
    final BlobController c = _controller;
    final BlobStyle base = w.style ?? const BlobStyle();
    if (old._particleCount != w._particleCount) {
      c.setParticleCount(w._particleCount ?? base.shape.particleCount);
    }
    if (old._radius != w._radius) {
      c.setRadius(w._radius ??
          switch (base.shape.size) {
            BlobSizeFixed(:final radius) => radius,
            _ => 150.0,
          });
    }
    if (old._pointSize != w._pointSize) {
      c.setPointSize(w._pointSize ?? base.shape.particleSize);
    }
    if (old._speed != w._speed) c.setSpeed(w._speed ?? base.motion.speed);
    if (old._tapScaleFactor != w._tapScaleFactor) {
      c.setTapScaleFactor(w._tapScaleFactor ?? base.interaction.strength);
    }
    if (old._touchRadiusFactor != w._touchRadiusFactor) {
      c.setTouchRadiusFactor(w._touchRadiusFactor ?? base.interaction.reach);
    }
    if (old._gradient != w._gradient) {
      c.setGradient(w._gradient ?? base.colors.gradient);
    }
    if (old._isColorAnimated != w._isColorAnimated) {
      c.setIsColorAnimated(w._isColorAnimated ?? base.colors.flow > 0.0);
    }
    if (old._colorAnimationSpeed != w._colorAnimationSpeed) {
      c.setColorAnimationSpeed(w._colorAnimationSpeed ??
          (base.colors.flow > 0.0 ? base.colors.flow : 1.0));
    }
    if (old._waveIntensity != w._waveIntensity) {
      c.setWaveIntensity(w._waveIntensity ?? base.colors.shimmer);
    }
    if (old._hover != w._hover) c.setHover(w._hover ?? base.interaction.hover);
    if (old._dragRotation != w._dragRotation) {
      c.setDragRotation(w._dragRotation ?? base.interaction.rotate);
    }
    if (old._hoverRotation != w._hoverRotation) {
      c.setHoverRotation(w._hoverRotation ?? base.interaction.tilt);
    }
    if (old._pinchToScale != w._pinchToScale) {
      c.setPinchToScale(w._pinchToScale ?? base.interaction.zoom);
    }
    if (old._rotationX != w._rotationX) {
      c.setRotationX(w._rotationX ?? base.shape.initialRotation.x);
    }
    if (old._rotationY != w._rotationY) {
      c.setRotationY(w._rotationY ?? base.shape.initialRotation.y);
    }
    if (old._noiseType != w._noiseType) {
      c.setNoiseType(w._noiseType ?? base.shape.noise.type);
    }
    if (old._customNoise != w._customNoise) {
      c.setCustomNoise(w._customNoise ?? base.shape.noise.function,
          switchToCustom: false);
    }
    if (old._autoFit != w._autoFit) {
      c.setAutoFit(w._autoFit ?? (base.shape.size is BlobSizeFit));
    }
    if (old._radiusFactor != w._radiusFactor) {
      c.setRadiusFactor(w._radiusFactor ??
          switch (base.shape.size) {
            BlobSizeFit(:final factor) => factor,
            _ => 0.85,
          });
    }
    if (old._webTemporalInterleaving != w._webTemporalInterleaving) {
      c.setWebTemporalInterleaving(
          w._webTemporalInterleaving ?? base.performance.webInterleave);
    }
    if (old._maxWebParticles != w._maxWebParticles) {
      c.setMaxWebParticles(
          w._maxWebParticles ?? base.performance.webMaxParticles);
    }
    if (old._isComplex != w._isComplex) {
      c.setIsComplex(w._isComplex ?? base.performance.interleave);
    }
    if (old._enableDepthSort != w._enableDepthSort) {
      c.setEnableDepthSort(w._enableDepthSort ?? base.performance.depthEffects);
    }
    if (old._enableDepthCueing != w._enableDepthCueing) {
      c.setEnableDepthCueing(
          w._enableDepthCueing ?? base.shape.depthCueing > 0.0);
    }
    if (old._depthCueingFactor != w._depthCueingFactor) {
      c.setDepthCueingFactor(w._depthCueingFactor ??
          (base.shape.depthCueing > 0.0 ? base.shape.depthCueing : 0.4));
    }
    if (old._blendMode != w._blendMode) {
      c.setBlendMode(w._blendMode ?? base.colors.blendMode);
    }
    if (old._maxFps != w._maxFps) {
      c.setMaxFps(w._maxFps ?? base.performance.maxFps);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final double refreshRate = View.maybeOf(context)?.display.refreshRate ?? 0;
    if (refreshRate > 0) _framePeriodMicros = 1000000 ~/ refreshRate;
    _visibilityManager.updateDependencies(
      context: context,
      autoPauseOffscreen:
          widget.playback.pauseWhen.contains(BlobPauseReason.offscreen),
      autoPauseOnRouteChange:
          widget.playback.pauseWhen.contains(BlobPauseReason.routeCovered),
      routeObserver: widget.playback.routeObserver,
      respectReducedMotion: widget.playback.respectReducedMotion,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _visibilityManager.handleAppLifecycleState(
      state,
      autoPauseOnAppBackground:
          widget.playback.pauseWhen.contains(BlobPauseReason.appInBackground),
    );
  }

  void _onControllerChanged() {
    _updateCombinedOffset();
    // Static uniforms (color speed, wave intensity, gradient geometry) and
    // colors (e.g. leaving rainbow mode) may have changed; re-pushing them is
    // a few dozen setFloat calls.
    _shaderCoordinator.markDirty();
    if (_controller.effectiveParticleCount != _lastParticleCount) {
      _lastParticleCount = _controller.effectiveParticleCount;
      _particleCoordinator.generateBuffers(_lastParticleCount);
      _restartWorker();
    }
    if (!_controller.adaptive && _adaptiveLevel != 0) _setAdaptiveLevel(0);
    _isIdle = false;
    _syncTickerState();
    if (_controller.isPaused && mounted) {
      _renderStaticFrame();
    }
  }

  void _syncTickerState() {
    _releaseThrottle();
    if (!_shouldTickerRun) {
      if (_ticker.isActive) {
        _ticker.stop();
        _statsWindowStart = null;
      }
      if (widget.playback.respectReducedMotion &&
          _visibilityManager.isReducedMotion &&
          mounted) {
        _renderStaticFrame();
      }
    } else {
      if (!_ticker.isActive && mounted) {
        _lastElapsed = null;
        _statsWindowStart = null;
        _ticker.start();
      }
    }
  }

  /// Mutes the ticker until the next frame [maxFps] allows.
  ///
  /// A muted ticker keeps its clock running but schedules no frames, so the
  /// engine builds and rasterizes nothing in between. Without this the ticker
  /// would request every vsync and only skip the computation.
  void _throttleUntilNextFrame(int maxFps) {
    final int interval = 1000000 ~/ maxFps;
    // At or near the display rate there is nothing to skip.
    if (interval < _framePeriodMicros * 3 ~/ 2) return;
    _throttleTimer?.cancel();
    _ticker.muted = true;
    // Wake half a frame early so the ticker catches the vsync the frame is
    // due on, not the one after it.
    _throttleTimer = Timer(
      Duration(microseconds: interval - _framePeriodMicros ~/ 2),
      _releaseThrottle,
    );
  }

  void _releaseThrottle() {
    final Timer? timer = _throttleTimer;
    if (timer == null) return;
    timer.cancel();
    _throttleTimer = null;
    // Restore what [TickerMode] asks for, in case it muted us meanwhile.
    // `TickerMode.valuesOf` replaces this from Flutter 3.35 on, but the
    // package still supports 3.27.
    // ignore: deprecated_member_use
    if (mounted) _ticker.muted = !TickerMode.of(context);
  }

  void _wakeFromIdle() {
    if (!_isIdle) return;
    _isIdle = false;
    _syncTickerState();
  }

  /// Copies the current frame state into the persistent [_painter].
  void _syncPainter() {
    final shader = _shaderCoordinator.shader;
    _painter
      ..positions = _particleCoordinator.projectedPoints
      ..generation = _frameCount
      ..shader = shader
      ..pointSize = _controller.pointSize
      ..centerOffset = _cachedCombinedOffset
      ..radius = _controller.radius * _controller.scale
      ..enableDepthCueing = _controller.effectiveDepthCueing
      ..depthCueingFactor = _controller.depthCueingFactor
      ..cameraDistance = _controller.viewDistance
      ..blendMode = _controller.blendMode;
    // Fallbacks are only drawn without a GPU shader; resolving them allocates
    // new colors and gradients every frame in rainbow mode.
    if (shader == null) {
      _painter
        ..fallbackColor = _shaderCoordinator.getFallbackColor(
            _controller, _fallbackGradient, _time)
        ..fallbackGradient = _shaderCoordinator.getEffectiveFallbackGradient(
            _controller, _fallbackGradient, _time);
    }
  }

  void _onFrameUpdated() {
    _frameCount++;
    _syncPainter();
    _frameNotifier.value = _frameCount;
  }

  void _onAnimationFrameUpdated() {
    _onFrameUpdated();
    if (_collectsStats) {
      _statsFrames++;
      _statsComputeMicros +=
          _particleCoordinator.lastComputeTime.inMicroseconds;
    }
  }

  /// Reports [BlobFrameStats] and adapts quality about once per second of
  /// ticker time.
  void _reportStats(Duration elapsed) {
    if (!_collectsStats) return;
    final Duration? start = _statsWindowStart;
    if (start == null) {
      _statsWindowStart = elapsed;
      _statsFrames = 0;
      _statsComputeMicros = 0;
      return;
    }
    final int windowMicros = (elapsed - start).inMicroseconds;
    if (windowMicros < 1000000) return;
    final Duration averageCompute = Duration(
      microseconds: _statsFrames == 0 ? 0 : _statsComputeMicros ~/ _statsFrames,
    );
    if (_controller.adaptive && _adaptiveLevel < 2 && _statsFrames > 0) {
      if (averageCompute > BlobFlutter.debugAdaptiveComputeBudget) {
        _adaptiveSlowWindows++;
        if (_adaptiveSlowWindows >= _adaptiveSlowWindowsToStep) {
          _setAdaptiveLevel(_adaptiveLevel + 1);
        }
      } else {
        _adaptiveSlowWindows = 0;
      }
    }
    final stats = BlobStats(
      fps: _statsFrames * 1e6 / windowMicros,
      averageComputeTime: averageCompute,
      particleCount: _controller.effectiveParticleCount,
      isUsingWorker: _particleCoordinator.lastFrameUsedWorker,
      adaptiveLevel: _adaptiveLevel,
    );
    _controller.updateStats(stats);
    widget.onStats?.call(stats);
    _statsWindowStart = elapsed;
    _statsFrames = 0;
    _statsComputeMicros = 0;
  }

  void _renderStaticFrame() {
    if (_cachedSize == Size.zero || !mounted) return;
    try {
      _updateCombinedOffset();
      _shaderCoordinator.updateDynamicUniforms(
        controller: _controller,
        widgetGradient: _fallbackGradient,
        cachedSize: _cachedSize,
        time: _time,
        onError: (renderError) {
          if (mounted) {
            setState(() => _lastError = renderError);
          }
          widget.onError?.call(
              renderError, renderError.stackTrace ?? StackTrace.current);
        },
      );
      _particleCoordinator.renderStaticFrame(
        controller: _controller,
        touchManager: _touchManager,
        cachedSize: _cachedSize,
        time: _time,
        context: context,
        onFrameUpdated: _onFrameUpdated,
      );
    } catch (err, st) {
      final exception = BlobFlutterException(
        message: 'Unexpected error during static frame render.',
        cause: err,
        stackTrace: st,
      );
      widget.onError?.call(exception, st);
    }
  }

  @override
  void didUpdateWidget(BlobFlutter oldWidget) {
    super.didUpdateWidget(oldWidget);
    BlobDeprecation.parameters('BlobFlutter', widget._legacyParameters,
        hasStyle: widget.style != null);

    final conflicts = BlobFlutter.findConflictingParameters(widget);
    if (widget.controller != null && conflicts.isNotEmpty) {
      _reportControllerConflicts(
        conflicts,
        'while updating BlobFlutter with conflicting parameters',
      );
    }

    _fallbackGradient = widget.effectiveStyle.colors.gradient;

    if (oldWidget.controller != widget.controller) {
      _controller.removeListener(_onControllerChanged);
      if (_ownsController) _controller.dispose();
      _ownsController = widget.controller == null;
      _controller = widget.controller ?? _createOwnedController();
      _lastParticleCount = _controller.effectiveParticleCount;
      _controller.addListener(_onControllerChanged);
      _particleCoordinator.generateBuffers(_lastParticleCount);
      _restartWorker();
      _shaderCoordinator.markDirty();
      _syncTickerState();
    } else if (_ownsController) {
      if (oldWidget.playback.autoPlay != widget.playback.autoPlay) {
        _controller.setIsPaused(!_effectiveAutoPlay);
      }
      final BlobStyle oldStyle = oldWidget.style ?? const BlobStyle();
      final BlobStyle newStyle = widget.style ?? const BlobStyle();
      _controller.update((controller) {
        if (oldStyle != newStyle) {
          // Only properties the parent changed are applied, so runtime changes
          // such as the auto-fit radius are preserved.
          controller.style = _rebaseStyle(controller.style, oldStyle, newStyle);
        }
        BlobDeprecation.silently(() => _applyLegacyParameterChanges(oldWidget));
      });
    }

    _visibilityManager.handleWidgetUpdated(
      context: context,
      oldAutoPauseOffscreen:
          oldWidget.playback.pauseWhen.contains(BlobPauseReason.offscreen),
      newAutoPauseOffscreen:
          widget.playback.pauseWhen.contains(BlobPauseReason.offscreen),
      oldAutoPauseOnAppBackground:
          oldWidget.playback.pauseWhen.contains(BlobPauseReason.appInBackground),
      newAutoPauseOnAppBackground:
          widget.playback.pauseWhen.contains(BlobPauseReason.appInBackground),
      oldAutoPauseOnRouteChange:
          oldWidget.playback.pauseWhen.contains(BlobPauseReason.routeCovered),
      newAutoPauseOnRouteChange:
          widget.playback.pauseWhen.contains(BlobPauseReason.routeCovered),
      oldRouteObserver: oldWidget.playback.routeObserver,
      newRouteObserver: widget.playback.routeObserver,
      oldRespectReducedMotion: oldWidget.playback.respectReducedMotion,
      newRespectReducedMotion: widget.playback.respectReducedMotion,
    );

    if (oldWidget.playback.pauseWhen.contains(BlobPauseReason.idle) !=
        widget.playback.pauseWhen.contains(BlobPauseReason.idle)) {
      _isIdle = false;
      _syncTickerState();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _visibilityManager.dispose();
    _controller.removeListener(_onControllerChanged);
    _throttleTimer?.cancel();
    _ticker.dispose();
    _frameNotifier.dispose();
    _shaderCoordinator.dispose();
    _particleCoordinator.dispose();
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  // ── Initialization & Subsystem Startup ────────────────────────────────────

  void _loadShader() {
    _shaderCoordinator.loadShader(
      silent: _isErrorSilenced,
      overrideAssetPath: widget.testShaderAssetPath,
      onError: (exception) {
        if (!mounted) return;
        setState(() {
          _lastError = exception;
        });
        if (widget.onError != null && widget.onError != BlobErrorHandler.ignore) {
          widget.onError!(
              exception, exception.stackTrace ?? StackTrace.current);
        }
      },
      onShaderLoaded: () {
        if (!mounted) return;
        setState(() {});
        if (_ticker.isActive) {
          _onFrameUpdated();
        } else {
          // Not animating (paused, idle, reduced motion): the next tick will
          // never push the new shader's uniforms, so render a static frame
          // now or the blob stays black.
          _renderStaticFrame();
        }
      },
    );
  }

  void _startWorker() {
    _particleCoordinator.startWorker(
      particleCount: _controller.effectiveParticleCount,
      workerFactory: widget.workerFactory,
      onError: (exception, st, {required bool isAsync}) {
        if (isAsync && mounted) {
          setState(() {
            _lastError = exception;
          });
        } else {
          _lastError = exception;
        }
        widget.onError?.call(exception, st ?? StackTrace.current);
      },
      onWorkerReady: () {
        if (mounted) setState(() {});
      },
    );
  }

  void _restartWorker() {
    _particleCoordinator.restartWorker(
      particleCount: _controller.effectiveParticleCount,
      workerFactory: widget.workerFactory,
      onError: (exception, st, {required bool isAsync}) {
        if (isAsync && mounted) {
          setState(() {
            _lastError = exception;
          });
        } else {
          _lastError = exception;
        }
        widget.onError?.call(exception, st ?? StackTrace.current);
      },
      onWorkerReady: () {
        if (mounted) setState(() {});
      },
    );
  }

  // ── Ticker Callback ────────────────────────────────────────────────────────

  void _onTick(Duration elapsed) {
    if (!mounted || _cachedSize == Size.zero) return;

    if (_visibilityManager.checkTickVisibility(
      context: context,
      autoPauseOffscreen:
          widget.playback.pauseWhen.contains(BlobPauseReason.offscreen),
    )) {
      _syncTickerState();
      return;
    }

    final Duration? lastElapsed = _lastElapsed;
    final int? maxFps = _effectiveMaxFps;
    if (maxFps != null &&
        lastElapsed != null &&
        (elapsed - lastElapsed).inMicroseconds <
            1000000 ~/ maxFps - _frameIntervalToleranceMicros) {
      return;
    }

    try {
      // Allow longer steps when throttled so low frame rates keep real-time speed.
      final double maxDt = maxFps != null ? math.max(0.05, 1.5 / maxFps) : 0.05;
      final double dt = lastElapsed == null
          ? 0.0
          : ((elapsed - lastElapsed).inMicroseconds / 1e6).clamp(0.0, maxDt);
      _lastElapsed = elapsed;
      if (maxFps != null) _throttleUntilNextFrame(maxFps);

      _time = BlobMath.wrapTime(_time + dt * _controller.speed);
      final bool isSpinning = _controller.applyDamping(dt);

      // With zero speed, time (and with it noise, auto-rotation and color
      // animation) is frozen; once inertia settles and no pointer is active,
      // every further frame would be identical. Waiting for an in-flight worker
      // result avoids it later overwriting the final static frame.
      if (widget.playback.pauseWhen.contains(BlobPauseReason.idle) &&
          _controller.speed == 0.0 &&
          !isSpinning &&
          !_controller.isAudioActive &&
          _touchManager.activeTouches.isEmpty &&
          !_particleCoordinator.isWorkerBusy) {
        _isIdle = true;
        _syncTickerState();
        _renderStaticFrame();
        return;
      }

      _shaderCoordinator.updateDynamicUniforms(
        controller: _controller,
        widgetGradient: _fallbackGradient,
        cachedSize: _cachedSize,
        time: _time,
        onError: (renderError) {
          if (mounted) {
            setState(() => _lastError = renderError);
          }
          widget.onError?.call(
              renderError, renderError.stackTrace ?? StackTrace.current);
        },
      );

      _particleCoordinator.processTick(
        controller: _controller,
        touchManager: _touchManager,
        cachedSize: _cachedSize,
        time: _time,
        context: context,
        isStillMounted: mounted,
        onFrameUpdated: _onAnimationFrameUpdated,
        onComputeError: (exception, st) {
          widget.onError?.call(exception, st ?? StackTrace.current);
        },
      );
      _reportStats(elapsed);
    } catch (err, st) {
      final exception = BlobFlutterException(
        message: 'Unexpected error during animation tick.',
        cause: err,
        stackTrace: st,
      );
      widget.onError?.call(exception, st);
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final error = _lastError;
    if (error != null && widget.errorBuilder != null) {
      return widget.errorBuilder!(context, error);
    }

    return Semantics(
      label: 'Animated 3D particle blob',
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final bool hasBoundedWidth = constraints.hasBoundedWidth;
          final bool hasBoundedHeight = constraints.hasBoundedHeight;
          final bool effectiveAutoFit =
              (widget._autoFit ?? false) || _controller.autoFit;
          final double effectiveRadiusFactor =
              widget._radiusFactor ?? _controller.radiusFactor;

          double responsiveRadius = _controller.radius;
          if (effectiveAutoFit && hasBoundedWidth && hasBoundedHeight) {
            final double minDim =
                math.min(constraints.maxWidth, constraints.maxHeight);
            if (minDim > 0.0) {
              responsiveRadius = (minDim / 2.0) * effectiveRadiusFactor;
              if ((_controller.radius - responsiveRadius).abs() > 0.5) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted &&
                      (_controller.radius - responsiveRadius).abs() > 0.5) {
                    BlobDeprecation.silently(
                        () => _controller.setRadius(responsiveRadius));
                  }
                });
              }
            }
          }

          final double width =
              hasBoundedWidth ? constraints.maxWidth : responsiveRadius * 2.0;
          final double height =
              hasBoundedHeight ? constraints.maxHeight : responsiveRadius * 2.0;

          final newSize = Size(width, height);
          if (newSize != _cachedSize) {
            _cachedSize = newSize;
            _updateCombinedOffset();
            _shaderCoordinator.markDirty(staticDirty: true);
            if (_controller.isPaused ||
                (widget.playback.respectReducedMotion &&
                    _visibilityManager.isReducedMotion)) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted &&
                    (_controller.isPaused ||
                        (widget.playback.respectReducedMotion &&
                            _visibilityManager.isReducedMotion))) {
                  _renderStaticFrame();
                }
              });
            }
          }

          return SizedBox(
            width: width,
            height: height,
            child: BlobInputListener(
              controller: _controller,
              hover: widget._hover ?? false,
              hitTestBehavior: widget.hitTestBehavior ??
                  _controller.style.interaction.hitTestBehavior,
              interactive:
                  widget.interactive ?? _controller.style.interaction.enabled,
              onTouchesChanged: (touches) {
                _touchManager.updateActiveTouches(touches);
                _wakeFromIdle();
              },
              child: RepaintBoundary(
                child: widget.semanticLabel != null
                    ? Semantics(
                        label: widget.semanticLabel,
                        child: CustomPaint(
                          painter: _painter,
                          size: Size.infinite,
                          willChange: true,
                        ),
                      )
                    : ExcludeSemantics(
                        child: CustomPaint(
                          painter: _painter,
                          size: Size.infinite,
                          willChange: true,
                        ),
                      ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Applies the fields that differ between [oldTarget] and [newTarget] onto
/// [current], keeping every other value of [current].
BlobStyle _rebaseStyle(
  BlobStyle current,
  BlobStyle oldTarget,
  BlobStyle newTarget,
) {
  T Function<T>(T Function(G g) field) picker<G>(G cur, G oldG, G newG) =>
      <T>(T Function(G g) field) =>
          field(oldG) == field(newG) ? field(cur) : field(newG);

  final shape = picker(current.shape, oldTarget.shape, newTarget.shape);
  final motion = picker(current.motion, oldTarget.motion, newTarget.motion);
  final colors = picker(current.colors, oldTarget.colors, newTarget.colors);
  final interaction =
      picker(current.interaction, oldTarget.interaction, newTarget.interaction);
  final performance =
      picker(current.performance, oldTarget.performance, newTarget.performance);

  return BlobStyle(
    shape: BlobShape(
      size: shape((s) => s.size),
      particleCount: shape((s) => s.particleCount),
      particleSize: shape((s) => s.particleSize),
      noise: shape((s) => s.noise),
      noiseFrequency: shape((s) => s.noiseFrequency),
      depthCueing: shape((s) => s.depthCueing),
      cameraDistance: shape((s) => s.cameraDistance),
      alignment: shape((s) => s.alignment),
      offset: shape((s) => s.offset),
      initialRotation: shape((s) => s.initialRotation),
    ),
    motion: BlobMotion(
      speed: motion((m) => m.speed),
      intensity: motion((m) => m.intensity),
      spin: motion((m) => m.spin),
      inertia: motion((m) => m.inertia),
    ),
    colors: BlobColors(
      gradient: colors((c) => c.gradient),
      flow: colors((c) => c.flow),
      shimmer: colors((c) => c.shimmer),
      blendMode: colors((c) => c.blendMode),
    ),
    interaction: BlobInteraction(
      gestures: interaction((i) => i.gestures),
      sensitivity: interaction((i) => i.sensitivity),
      hoverRadius: interaction((i) => i.hoverRadius),
      minScale: interaction((i) => i.minScale),
      maxScale: interaction((i) => i.maxScale),
      hitTestBehavior: interaction((i) => i.hitTestBehavior),
    ),
    performance: BlobPerformance(
      maxFrameRate: performance((p) => p.maxFrameRate),
      temporalInterleaving: performance((p) => p.temporalInterleaving),
      allowDepthCueing: performance((p) => p.allowDepthCueing),
      adaptive: performance((p) => p.adaptive),
      web: performance((p) => p.web),
    ),
  );
}
