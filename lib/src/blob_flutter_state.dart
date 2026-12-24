part of 'blob_flutter_widget.dart';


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
  BlobTopology _lastTopology = BlobTopology.sphere;
  int _lastConfigRevision = -1;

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
  BlobCustomNoiseFunction? _reportedCustomNoiseFailure;
  bool _warnedMissingCustomNoise = false;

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
      widget.onError == BlobErrorHandler.ignore ||
      (widget.silentErrorLogging ?? BlobFlutter.isRunningInTest);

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
    final bool isSilent = widget.onError == BlobErrorHandler.ignore ||
        (widget.silentErrorLogging ?? false);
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
    _lastTopology = _controller.topology;
    _lastConfigRevision = _controller.configRevision;
    _controller.addListener(_onControllerChanged);

    _particleCoordinator.generateBuffers(_lastParticleCount, _lastTopology);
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
          maxWebParticles: widget._maxWebParticles,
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
      c.setTapScaleFactor(w._tapScaleFactor ?? base.interaction.sensitivity);
    }
    if (old._touchRadiusFactor != w._touchRadiusFactor) {
      c.setTouchRadiusFactor(
          w._touchRadiusFactor ?? base.interaction.hoverRadius);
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
    if (old._hover != w._hover) {
      c.setHover(w._hover ?? base.interaction.gestures.contains(BlobGesture.hover));
    }
    if (old._dragRotation != w._dragRotation) {
      c.setDragRotation(
          w._dragRotation ?? base.interaction.gestures.contains(BlobGesture.rotate));
    }
    if (old._hoverRotation != w._hoverRotation) {
      c.setHoverRotation(
          w._hoverRotation ?? base.interaction.gestures.contains(BlobGesture.tilt));
    }
    if (old._pinchToScale != w._pinchToScale) {
      c.setPinchToScale(
          w._pinchToScale ?? base.interaction.gestures.contains(BlobGesture.zoom));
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
          w._webTemporalInterleaving ??
              base.performance.web?.temporalInterleaving ??
              base.performance.temporalInterleaving);
    }
    if (old._maxWebParticles != w._maxWebParticles) {
      c.setMaxWebParticles(
          w._maxWebParticles ?? base.performance.web?.maxParticles);
    }
    if (old._isComplex != w._isComplex) {
      c.setIsComplex(w._isComplex ?? base.performance.temporalInterleaving);
    }
    if (old._enableDepthSort != w._enableDepthSort) {
      c.setEnableDepthSort(
          w._enableDepthSort ?? base.performance.allowDepthCueing);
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
      c.setMaxFps(w._maxFps ?? base.performance.maxFrameRate);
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
    final bool configChanged = _controller.configRevision != _lastConfigRevision;
    if (configChanged) {
      _lastConfigRevision = _controller.configRevision;
      _updateCombinedOffset();
      // Static uniforms (color speed, wave intensity, gradient geometry) only
      // need re-pushing when configuration actually changes, not on every touch
      // move / dispersion / drag impulse.
      _shaderCoordinator.markDirty();
      if (_controller.effectiveParticleCount != _lastParticleCount ||
          _controller.topology != _lastTopology) {
        _lastParticleCount = _controller.effectiveParticleCount;
        _lastTopology = _controller.topology;
        _particleCoordinator.generateBuffers(_lastParticleCount, _lastTopology);
        // The persistent worker isolate dynamically resizes its buffers when
        // count or topology changes, avoiding costly OS thread teardown/respawn.
      }
      if (!_controller.adaptive && _adaptiveLevel != 0) _setAdaptiveLevel(0);
    }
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
    if (_throttleTimer?.isActive ?? false) return;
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
      ..depthSliceCount = _controller.depthSliceCount
      ..glowPasses = _controller.glowPasses
      ..cameraDistance = _controller.viewDistance
      ..enableGlow = _controller.glow
      ..particleShape = _controller.particleShape
      ..opacity = _controller.opacity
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
        textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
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
      _lastTopology = _controller.topology;
      _lastConfigRevision = _controller.configRevision;
      _controller.addListener(_onControllerChanged);
      _particleCoordinator.generateBuffers(_lastParticleCount, _lastTopology);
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

      // With zero speed (or zero spin, deformation, and color flow), every
      // further frame would be identical once inertia settles and no pointer
      // or audio input is active.
      final bool effectivelyFrozen = _controller.speed == 0.0 ||
          (_controller.autoRotationSpeed == 0.0 &&
              _controller.blobiness == 0.0 &&
              !_controller.isColorAnimated &&
              !_controller.isRainbowMode);
      if (widget.playback.pauseWhen.contains(BlobPauseReason.idle) &&
          effectivelyFrozen &&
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
        textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
        onError: (renderError) {
          if (mounted) {
            setState(() => _lastError = renderError);
          }
          widget.onError?.call(
              renderError, renderError.stackTrace ?? StackTrace.current);
        },
      );

      // Guard missing or throwing customNoise so onError is never spammed 60x/sec.
      if (_controller.noiseType == BlobNoiseType.custom &&
          _controller.customNoise == null) {
        if (!_warnedMissingCustomNoise) {
          _warnedMissingCustomNoise = true;
          assert(() {
            debugPrint(
              'blob_flutter: BlobNoiseType.custom selected without a customNoise '
              'function; falling back to harmonic noise.',
            );
            return true;
          }());
        }
      } else {
        _warnedMissingCustomNoise = false;
      }

      _particleCoordinator.processTick(
        controller: _controller,
        touchManager: _touchManager,
        cachedSize: _cachedSize,
        time: _time,
        context: context,
        isStillMounted: mounted,
        hasActiveShader: _shaderCoordinator.shader != null,
        onFrameUpdated: _onAnimationFrameUpdated,
        onComputeError: (exception, st) {
          widget.onError?.call(exception, st ?? StackTrace.current);
        },
      );
      _reportStats(elapsed);
    } catch (err, st) {
      final isCustomNoise = _controller.noiseType == BlobNoiseType.custom &&
          _controller.customNoise != null;
      if (isCustomNoise) {
        if (identical(_reportedCustomNoiseFailure, _controller.customNoise)) {
          return;
        }
        _reportedCustomNoiseFailure = _controller.customNoise;
      }
      final exception = BlobFlutterException(
        message: isCustomNoise
            ? 'Custom noise function threw an exception. Further identical errors are suppressed until the function changes.'
            : 'Unexpected error during animation tick.',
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

    return LayoutBuilder(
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
              final double clampedRadius = responsiveRadius.clamp(1.0, 5000.0);
              _painter.radius = responsiveRadius * _controller.scale;
              // Sync back only for owned controllers and compare against the
              // clamped domain [1.0, 5000.0] to prevent infinite post-frame loops
              // on tiny (< 2px) containers or mutating shared external controllers.
              if (_ownsController &&
                  (_controller.radius - clampedRadius).abs() > 0.5) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted &&
                      _ownsController &&
                      (_controller.radius - clampedRadius).abs() > 0.5) {
                    BlobDeprecation.silently(
                        () => _controller.setRadius(clampedRadius));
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
              hover: widget._hover ??
                  _controller.style.interaction.gestures
                      .contains(BlobGesture.hover),
              hitTestBehavior: widget._hitTestBehavior ??
                  _controller.style.interaction.hitTestBehavior,
              interactive: widget._interactive ??
                  (_controller.style.interaction.gestures.isNotEmpty ||
                      _controller.style.interaction.sensitivity > 0.0),
              onTouchesChanged: (touches) {
                _touchManager.updateActiveTouches(touches);
                _particleCoordinator.markTouchDirty();
                _wakeFromIdle();
              },
              child: RepaintBoundary(
                child: widget.semanticLabel != null
                    ? Semantics(
                        label: widget.semanticLabel,
                        child: CustomPaint(
                          painter: _painter,
                          size: Size.infinite,
                          willChange: _shouldTickerRun && !_isIdle,
                        ),
                      )
                    : ExcludeSemantics(
                        child: CustomPaint(
                          painter: _painter,
                          size: Size.infinite,
                          willChange: _shouldTickerRun && !_isIdle,
                        ),
                      ),
              ),
            ),
          );
        },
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
      particleShape: shape((s) => s.particleShape),
      topology: shape((s) => s.topology),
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
      glow: colors((c) => c.glow),
      opacity: colors((c) => c.opacity),
      rimLight: colors((c) => c.rimLight),
    ),
    interaction: BlobInteraction(
      gestures: interaction((i) => i.gestures),
      sensitivity: interaction((i) => i.sensitivity),
      hoverRadius: interaction((i) => i.hoverRadius),
      minScale: interaction((i) => i.minScale),
      maxScale: interaction((i) => i.maxScale),
      hitTestBehavior: interaction((i) => i.hitTestBehavior),
      touchMode: interaction((i) => i.touchMode),
      stickyDrag: interaction((i) => i.stickyDrag),
    ),
    performance: BlobPerformance(
      maxFrameRate: performance((p) => p.maxFrameRate),
      temporalInterleaving: performance((p) => p.temporalInterleaving),
      allowDepthCueing: performance((p) => p.allowDepthCueing),
      depthSliceCount: performance((p) => p.depthSliceCount),
      glowPasses: performance((p) => p.glowPasses),
      lightingQuality: performance((p) => p.lightingQuality),
      adaptive: performance((p) => p.adaptive),
      web: performance((p) => p.web),
    ),
  );
}
