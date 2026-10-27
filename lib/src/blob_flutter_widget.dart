import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'blob_controller.dart';
import 'blob_deprecation.dart';
import 'blob_exception.dart';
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
///     shape: BlobShape(particles: 4000, noise: BlobNoise.vortex),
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
    final bool cueing = _enableDepthCueing ?? shape.depth > 0.0;
    final double depthStrength =
        _depthCueingFactor ?? (shape.depth > 0.0 ? shape.depth : 0.4);
    final bool colorAnimated = _isColorAnimated ?? colors.flow > 0.0;
    final double flowSpeed =
        _colorAnimationSpeed ?? (colors.flow > 0.0 ? colors.flow : 1.0);
    return BlobStyle(
      shape: shape.copyWith(
        particles: _particleCount,
        radius: _radius,
        fitParent: _autoFit,
        fitFactor: _radiusFactor,
        pointSize: _pointSize,
        noise: _noiseType != null || _customNoise != null
            ? BlobNoise.fromType(
                _noiseType ?? shape.noise.type,
                _customNoise ?? shape.noise.function,
              )
            : null,
        depth: cueing ? depthStrength : 0.0,
        rotationX: _rotationX,
        rotationY: _rotationY,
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
      ),
      performance: performance.copyWith(
        maxFps: _maxFps,
        interleave: _isComplex,
        depthEffects: _enableDepthSort,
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
  bool get autoFit => _legacyGetter('autoFit', effectiveStyle.shape.fitParent);

  /// Multiplier applied to half the minimum container dimension when [autoFit] is enabled.
  ///
  /// Default: 0.85 (leaves 15% breathing room for wave undulations and particle displacement).
  @Deprecated(_kLegacyGetterDeprecation)
  double get radiusFactor =>
      _legacyGetter('radiusFactor', effectiveStyle.shape.fitFactor);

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
      _legacyGetter('enableDepthCueing', effectiveStyle.shape.depth > 0.0);

  /// Intensity of depth-cueing perspective scaling. Range: `[0.0, 1.0]`. Default: 0.4.
  @Deprecated(_kLegacyGetterDeprecation)
  double get depthCueingFactor => _legacyGetter(
      'depthCueingFactor',
      _depthCueingFactor ??
          (effectiveStyle.shape.depth > 0.0
              ? effectiveStyle.shape.depth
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
      _legacyGetter('particleCount', effectiveStyle.shape.particles);

  /// Base unscaled radius of the 3D particle sphere or planar surface in logical pixels.
  @Deprecated(_kLegacyGetterDeprecation)
  double get radius => _legacyGetter('radius', effectiveStyle.shape.radius);

  /// Visual diameter of each rendered particle point in logical pixels.
  @Deprecated(_kLegacyGetterDeprecation)
  double get pointSize =>
      _legacyGetter('pointSize', effectiveStyle.shape.pointSize);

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
      _legacyGetter('rotationX', effectiveStyle.shape.rotationX);

  /// Initial persistent 3D orientation angle around the vertical Y-axis (yaw/turn) in radians.
  @Deprecated(_kLegacyGetterDeprecation)
  double get rotationY =>
      _legacyGetter('rotationY', effectiveStyle.shape.rotationY);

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
  final void Function(BlobFlutterException error, StackTrace? stackTrace)?
      onError;

  /// Optional custom widget builder displayed if an unrecoverable failure occurs.
  ///
  /// If `null` (default), the widget automatically falls back to lightweight CPU
  /// point rendering with default colors, ensuring your UI never crashes or breaks.
  final Widget Function(BuildContext context, BlobFlutterException error)?
      errorBuilder;

  /// Whether to suppress automatic FlutterError reporting to the debugging console.
  ///
  /// In production apps, defaults to `false`.
  /// In test environments (e.g. `flutter_test`), automatically defaults to `true`
  /// to prevent shader asset load failures from polluting or breaking test suites.
  final bool? silentErrorLogging;

  /// Internal testing override for verifying missing shader asset fallback handling.
  @visibleForTesting
  final String? testShaderAssetPath;

  /// Internal testing override for injecting or mocking a [BlobWorker].
  @visibleForTesting
  final BlobWorker Function()? workerFactory;

  /// Whether the animation loop starts playing automatically.
  ///
  /// In production apps, defaults to `true`.
  /// In test environments (e.g. `flutter_test`), automatically defaults to `false`
  /// to prevent `WidgetTester.pumpAndSettle` from timing out, unless explicitly
  /// set to `true` or enabled via [autoPlayInTests].
  final bool? autoPlay;

  /// Whether to automatically pause the animation ticker and computation
  /// when the widget scrolls offscreen or is outside the visible screen viewport.
  ///
  /// When `true` (default), detects when the widget leaves the visible screen
  /// (with a 50 logical pixel pre-wake buffer) and halts the animation ticker
  /// and worker isolate computation, saving CPU/GPU and battery. Resumes
  /// immediately upon scrolling back into view.
  final bool autoPauseOffscreen;

  /// Whether to automatically pause the animation ticker and computation
  /// when the application is in the background, minimized, or inactive.
  ///
  /// When `true` (default), uses [WidgetsBindingObserver] to pause the ticker on
  /// [AppLifecycleState.paused], [AppLifecycleState.inactive], and [AppLifecycleState.hidden],
  /// and automatically resumes when the app returns to [AppLifecycleState.resumed].
  final bool autoPauseOnAppBackground;

  /// Whether to automatically pause the animation ticker and computation
  /// when the current navigation route is covered, navigated away from, or inactive.
  ///
  /// When `true` (default), automatically listens to [ModalRoute] and halts the
  /// ticker and isolate computations when another page is pushed via [Navigator.push].
  /// Resumes seamlessly when the route becomes top/current again upon [Navigator.pop].
  final bool autoPauseOnRouteChange;

  /// Optional [RouteObserver] to subscribe to for navigation events.
  ///
  /// While [autoPauseOnRouteChange] automatically detects route transitions via
  /// [ModalRoute], providing a [RouteObserver] provides secondary confirmation via
  /// standard [RouteAware] lifecycle events.
  final RouteObserver<ModalRoute<dynamic>>? routeObserver;

  /// Whether to automatically pause the animation loop when the system requests
  /// reduced motion ([MediaQueryData.disableAnimations]).
  ///
  /// For decorative and dynamic backgrounds, respecting accessibility settings is
  /// an essential requirement. When `true` (default), the animation ticker halts
  /// (0% CPU/GPU) and renders a single static frame whenever `MediaQuery.disableAnimations`
  /// is enabled on the active [BuildContext].
  final bool respectReducedMotion;

  /// Whether to automatically stop the animation ticker while nothing on screen
  /// can change.
  ///
  /// When `true` (default) and [BlobController.speed] is `0.0`, the ticker halts
  /// (0% CPU/GPU) once drag inertia has settled and no pointer is active, after
  /// rendering one final static frame. It restarts as soon as the controller
  /// changes or the user touches or hovers the blob.
  final bool autoPauseWhenIdle;

  /// Whether the blob responds to touch, drag, and mouse interactions.
  ///
  /// When `false`, touch gestures and mouse hover events are completely ignored
  /// and pass through seamlessly to underlying widgets in a [Stack] (ideal for
  /// background wallpapers or decorative illustrations).
  ///
  /// Default: `true`.
  final bool interactive;

  /// How pointer events should be hit-tested by the blob container.
  ///
  /// - [HitTestBehavior.translucent] (default): Receives pointer events within its
  ///   bounds to disperse particles and allow drag rotation while ALSO allowing
  ///   events to pass through to underlying widgets (e.g. buttons or text fields in a [Stack]).
  /// - [HitTestBehavior.opaque]: Completely absorbs all touch and mouse events.
  /// - [HitTestBehavior.deferToChild]: Only intercepts events if a hit-testable child is tapped.
  final HitTestBehavior hitTestBehavior;

  /// Creates a [BlobFlutter] widget.
  const BlobFlutter({
    super.key,
    this.style,
    this.onStats,
    @Deprecated(_kLegacyParamDeprecation) int? particleCount,
    @Deprecated(_kLegacyParamDeprecation) double? radius,
    @Deprecated(_kLegacyParamDeprecation) double? pointSize,
    @Deprecated(_kLegacyParamDeprecation) double? speed,
    @Deprecated(_kLegacyParamDeprecation) double? tapScaleFactor,
    @Deprecated(_kLegacyParamDeprecation) double? touchRadiusFactor,
    this.controller,
    @Deprecated(_kLegacyParamDeprecation) Gradient? gradient,
    @Deprecated(_kLegacyParamDeprecation) bool? isColorAnimated,
    @Deprecated(_kLegacyParamDeprecation) double? colorAnimationSpeed,
    @Deprecated(_kLegacyParamDeprecation) double? waveIntensity,
    @Deprecated(_kLegacyParamDeprecation) bool? hover,
    @Deprecated(_kLegacyParamDeprecation) bool? dragRotation,
    @Deprecated(_kLegacyParamDeprecation) bool? hoverRotation,
    @Deprecated(_kLegacyParamDeprecation) bool? pinchToScale,
    this.interactive = true,
    this.hitTestBehavior = HitTestBehavior.translucent,
    @Deprecated(_kLegacyParamDeprecation) double? rotationX,
    @Deprecated(_kLegacyParamDeprecation) double? rotationY,
    @Deprecated(_kLegacyParamDeprecation) BlobNoiseType? noiseType,
    @Deprecated(_kLegacyParamDeprecation) BlobCustomNoiseFunction? customNoise,
    this.onError,
    this.errorBuilder,
    this.silentErrorLogging,
    this.testShaderAssetPath,
    this.workerFactory,
    this.autoPlay,
    this.autoPauseOffscreen = true,
    this.autoPauseOnAppBackground = true,
    this.autoPauseOnRouteChange = true,
    this.routeObserver,
    this.respectReducedMotion = true,
    this.autoPauseWhenIdle = true,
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

  bool get _collectsStats => widget.onStats != null || _controller.adaptive;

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
      widget.autoPlay ??
      (!BlobFlutter.isRunningInTest || BlobFlutter.autoPlayInTests);

  bool get _effectiveSilentErrorLogging =>
      widget.silentErrorLogging ?? BlobFlutter.isRunningInTest;

  bool get _shouldTickerRun =>
      !_controller.isPaused &&
      !(widget.respectReducedMotion && _visibilityManager.isReducedMotion) &&
      !(widget.autoPauseOnAppBackground &&
          _visibilityManager.isAppInBackground) &&
      !(widget.autoPauseOffscreen && _visibilityManager.isOffscreen) &&
      !(widget.autoPauseOnRouteChange && _visibilityManager.isRouteHidden) &&
      !(widget.autoPauseWhenIdle && _isIdle);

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
    widget.onError?.call(exception, StackTrace.current);
    assert(() {
      if (!_effectiveSilentErrorLogging) {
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
      c.setParticleCount(w._particleCount ?? base.shape.particles);
    }
    if (old._radius != w._radius) c.setRadius(w._radius ?? base.shape.radius);
    if (old._pointSize != w._pointSize) {
      c.setPointSize(w._pointSize ?? base.shape.pointSize);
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
      c.setRotationX(w._rotationX ?? base.shape.rotationX);
    }
    if (old._rotationY != w._rotationY) {
      c.setRotationY(w._rotationY ?? base.shape.rotationY);
    }
    if (old._noiseType != w._noiseType) {
      c.setNoiseType(w._noiseType ?? base.shape.noise.type);
    }
    if (old._customNoise != w._customNoise) {
      c.setCustomNoise(w._customNoise ?? base.shape.noise.function,
          switchToCustom: false);
    }
    if (old._autoFit != w._autoFit) {
      c.setAutoFit(w._autoFit ?? base.shape.fitParent);
    }
    if (old._radiusFactor != w._radiusFactor) {
      c.setRadiusFactor(w._radiusFactor ?? base.shape.fitFactor);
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
      c.setEnableDepthCueing(w._enableDepthCueing ?? base.shape.depth > 0.0);
    }
    if (old._depthCueingFactor != w._depthCueingFactor) {
      c.setDepthCueingFactor(w._depthCueingFactor ??
          (base.shape.depth > 0.0 ? base.shape.depth : 0.4));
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
      autoPauseOffscreen: widget.autoPauseOffscreen,
      autoPauseOnRouteChange: widget.autoPauseOnRouteChange,
      routeObserver: widget.routeObserver,
      respectReducedMotion: widget.respectReducedMotion,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _visibilityManager.handleAppLifecycleState(
      state,
      autoPauseOnAppBackground: widget.autoPauseOnAppBackground,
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
      if (widget.respectReducedMotion &&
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
    widget.onStats?.call(BlobFrameStats(
      fps: _statsFrames * 1e6 / windowMicros,
      averageComputeTime: averageCompute,
      particleCount: _controller.effectiveParticleCount,
      isUsingWorker: _particleCoordinator.lastFrameUsedWorker,
      adaptiveLevel: _adaptiveLevel,
    ));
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
          widget.onError?.call(renderError, renderError.stackTrace);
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
      if (oldWidget.autoPlay != widget.autoPlay) {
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
      oldAutoPauseOffscreen: oldWidget.autoPauseOffscreen,
      newAutoPauseOffscreen: widget.autoPauseOffscreen,
      oldAutoPauseOnAppBackground: oldWidget.autoPauseOnAppBackground,
      newAutoPauseOnAppBackground: widget.autoPauseOnAppBackground,
      oldAutoPauseOnRouteChange: oldWidget.autoPauseOnRouteChange,
      newAutoPauseOnRouteChange: widget.autoPauseOnRouteChange,
      oldRouteObserver: oldWidget.routeObserver,
      newRouteObserver: widget.routeObserver,
      oldRespectReducedMotion: oldWidget.respectReducedMotion,
      newRespectReducedMotion: widget.respectReducedMotion,
    );

    if (oldWidget.autoPauseWhenIdle != widget.autoPauseWhenIdle) {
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
      silent: _effectiveSilentErrorLogging,
      overrideAssetPath: widget.testShaderAssetPath,
      onError: (exception) {
        if (!mounted) return;
        setState(() {
          _lastError = exception;
        });
        widget.onError?.call(exception, exception.stackTrace);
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
        widget.onError?.call(exception, st);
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
        widget.onError?.call(exception, st);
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
      autoPauseOffscreen: widget.autoPauseOffscreen,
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
      if (widget.autoPauseWhenIdle &&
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
          widget.onError?.call(renderError, renderError.stackTrace);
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
          widget.onError?.call(exception, st);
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
                (widget.respectReducedMotion &&
                    _visibilityManager.isReducedMotion)) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted &&
                    (_controller.isPaused ||
                        (widget.respectReducedMotion &&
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
              hitTestBehavior: widget.hitTestBehavior,
              interactive: widget.interactive,
              onTouchesChanged: (touches) {
                _touchManager.updateActiveTouches(touches);
                _wakeFromIdle();
              },
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _painter,
                  size: Size.infinite,
                  willChange: true,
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
      particles: shape((s) => s.particles),
      radius: shape((s) => s.radius),
      fitParent: shape((s) => s.fitParent),
      fitFactor: shape((s) => s.fitFactor),
      pointSize: shape((s) => s.pointSize),
      noise: shape((s) => s.noise),
      frequency: shape((s) => s.frequency),
      depth: shape((s) => s.depth),
      cameraDistance: shape((s) => s.cameraDistance),
      alignment: shape((s) => s.alignment),
      offset: shape((s) => s.offset),
      rotationX: shape((s) => s.rotationX),
      rotationY: shape((s) => s.rotationY),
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
      isRainbow: colors((c) => c.isRainbow),
      blendMode: colors((c) => c.blendMode),
    ),
    interaction: BlobInteraction(
      enabled: interaction((i) => i.enabled),
      rotate: interaction((i) => i.rotate),
      zoom: interaction((i) => i.zoom),
      hover: interaction((i) => i.hover),
      tilt: interaction((i) => i.tilt),
      strength: interaction((i) => i.strength),
      reach: interaction((i) => i.reach),
      minZoom: interaction((i) => i.minZoom),
      maxZoom: interaction((i) => i.maxZoom),
    ),
    performance: BlobPerformance(
      maxFps: performance((p) => p.maxFps),
      maxParticles: performance((p) => p.maxParticles),
      interleave: performance((p) => p.interleave),
      depthEffects: performance((p) => p.depthEffects),
      webMaxParticles: performance((p) => p.webMaxParticles),
      webInterleave: performance((p) => p.webInterleave),
      adaptive: performance((p) => p.adaptive),
    ),
  );
}
