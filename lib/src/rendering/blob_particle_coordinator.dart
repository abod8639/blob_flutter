import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';

import '../blob_controller.dart';
import '../blob_math.dart';
import '../blob_noise_type.dart';
import '../errors/blob_exception.dart';
import '../interaction/blob_touch_manager.dart';
import '../style/blob_shape.dart' show BlobTopology;
import '../workers/blob_compute_params.dart';
import '../workers/blob_worker.dart';

/// Coordinates flat particle buffers, background isolate execution,
/// and CPU-based synchronous projection fallback for [BlobFlutter].
class BlobParticleCoordinator {
  Float32List _baseSphere = Float32List(0);
  BlobTopology _baseTopology = BlobTopology.sphere;
  Float32List _projectedPoints = Float32List(0);
  Float32List? _recycleBuffer;
  Float32List _rawPoints = Float32List(0);
  Float32List _depths = Float32List(0);
  final Int32List _binCounts = Int32List(64);
  final Int32List _binOffsets = Int32List(64);
  Uint8List _particleBins = Uint8List(0);

  BlobWorker? _worker;
  bool _workerReady = false;
  bool _workerBusy = false;
  bool _pendingTouchRefresh = false;

  /// Monotonic counter incremented when static renders, buffer resizes, or
  /// worker restarts invalidate any in-flight worker result.
  int _computeGeneration = 0;

  /// Invalidates any in-flight worker frame so it cannot overwrite newer state.
  void invalidateInFlight() {
    _computeGeneration++;
    _pendingTouchRefresh = false;
  }

  /// Marks that pointer positions changed while the worker was busy so the
  /// next completed frame immediately triggers a fresh projection.
  void markTouchDirty() {
    if (_workerBusy) {
      _pendingTouchRefresh = true;
    }
  }

  /// Flat buffer containing 3D coordinates (x, y, z) on a unit sphere.
  Float32List get baseSphere => _baseSphere;

  /// Flat buffer containing projected 2D coordinates (x, y) rendered on canvas.
  Float32List get projectedPoints => _projectedPoints;

  /// Whether the background computation worker isolate is initialized and available.
  bool get isWorkerReady => _workerReady;

  /// Forces frame interleaving regardless of the controller (used by adaptive
  /// performance when a device cannot keep up).
  bool forceInterleave = false;

  /// Whether a frame is currently being computed by the background worker.
  bool get isWorkerBusy => _workerBusy;

  final Stopwatch _computeStopwatch = Stopwatch();
  Duration _lastComputeTime = Duration.zero;
  bool _lastFrameUsedWorker = false;

  /// Time spent computing the most recent animation frame. For the worker this
  /// is the round trip from request to result.
  Duration get lastComputeTime => _lastComputeTime;

  /// Whether the most recent animation frame was computed by the worker isolate.
  bool get lastFrameUsedWorker => _lastFrameUsedWorker;

  void _recordCompute({required bool usedWorker}) {
    _computeStopwatch.stop();
    _lastComputeTime = _computeStopwatch.elapsed;
    _lastFrameUsedWorker = usedWorker;
  }

  /// Generates or resizes the flat Float32List buffers.
  void generateBuffers(int count, [BlobTopology topology = BlobTopology.sphere]) {
    invalidateInFlight();
    _baseTopology = topology;
    _baseSphere = BlobMath.generateTopology(topology, count);
    final newLength = count * 2;
    if (_projectedPoints.length != newLength) {
      _recycleBuffer = null;
      final oldPoints = _projectedPoints;
      _projectedPoints = Float32List(newLength);
      final copyLen =
          oldPoints.length < newLength ? oldPoints.length : newLength;
      if (copyLen > 0) {
        _projectedPoints.setRange(0, copyLen, oldPoints);
      }
    }
    if (_rawPoints.length != newLength) {
      _rawPoints = Float32List(newLength);
      _depths = Float32List(count);
      _particleBins = Uint8List(count);
    }
  }

  /// Spawns and initializes the background worker isolate.
  void startWorker({
    required int particleCount,
    BlobWorker Function()? workerFactory,
    required void Function(
      BlobFlutterException error,
      StackTrace? stackTrace, {
      required bool isAsync,
    }) onError,
    required VoidCallback onWorkerReady,
  }) {
    try {
      final w = workerFactory?.call() ?? BlobWorker();
      _worker = w;
      w.init(
        _baseSphere,
        particleCount,
        initialTopologyIndex: _baseTopology.index,
        onError: (exception) {
          if (_worker != w) return;
          // Isolate unhandled error after successful handshake.
          onError(exception, exception.stackTrace, isAsync: true);
        },
      ).then((_) {
        if (_worker == w) {
          _workerReady = true;
          onWorkerReady();
        }
      }).catchError((Object err, StackTrace st) {
        if (_worker != w) return;
        final exception =
            BlobWorkerException.spawnFailed(cause: err, stackTrace: st);
        _workerReady = false;
        onError(exception, st, isAsync: true);
      });
    } catch (err, st) {
      final exception =
          BlobWorkerException.spawnFailed(cause: err, stackTrace: st);
      _workerReady = false;
      onError(exception, st, isAsync: false);
    }
  }

  /// Disposes existing worker and restarts with current particle buffers.
  void restartWorker({
    required int particleCount,
    BlobWorker Function()? workerFactory,
    required void Function(
      BlobFlutterException error,
      StackTrace? stackTrace, {
      required bool isAsync,
    }) onError,
    required VoidCallback onWorkerReady,
  }) {
    _worker?.dispose();
    _workerReady = false;
    _workerBusy = false;
    invalidateInFlight();
    startWorker(
      particleCount: particleCount,
      workerFactory: workerFactory,
      onError: onError,
      onWorkerReady: onWorkerReady,
    );
  }

  /// Builds worker computation parameters for the current frame.
  ProjectParamsFlat buildWorkerParams({
    required BlobController controller,
    required BlobTouchManager touchManager,
    required Size cachedSize,
    required double time,
    required BuildContext context,
  }) {
    touchManager.updateLocalTouches(context);
    final double alignOffsetX =
        controller.alignment.x * (cachedSize.width / 2.0);
    final double alignOffsetY =
        controller.alignment.y * (cachedSize.height / 2.0);

    return ProjectParamsFlat(
      count: controller.effectiveParticleCount,
      radius: controller.radius,
      scale: controller.scale,
      centerOffsetX: controller.centerOffset.dx + alignOffsetX,
      centerOffsetY: controller.centerOffset.dy + alignOffsetY,
      blobiness: controller.blobiness,
      dispersion: controller.dispersion,
      rotationX: controller.rotationX,
      rotationY: controller.rotationY,
      time: time,
      viewportWidth: cachedSize.width,
      viewportHeight: cachedSize.height,
      encodedTouches: touchManager.encodedTouches,
      autoRotationSpeed: controller.autoRotationSpeed,
      noiseFrequency: controller.noiseFrequency,
      viewDistance: controller.viewDistance,
      noiseTypeIndex: controller.noiseType.index,
      touchRadiusFactor: controller.touchRadiusFactor,
      // Keep webTemporalInterleaving strictly scoped to Web so native platforms
      // never accidentally interleave when `isComplex` (temporalInterleaving) is false.
      webTemporalInterleaving:
          BlobController.isWebEnvironment &&
              controller.webTemporalInterleaving,
      isComplex: controller.isComplex || forceInterleave,
      enableDepthSort: controller.effectiveDepthSort,
      audio: controller.audioBuffer(),
      topologyIndex: controller.topology.index,
      touchModeIndex: controller.touchMode.index,
    );
  }

  /// Executes synchronous CPU projection directly on the main thread.
  void projectParticlesSync({
    required BlobController controller,
    required BlobTouchManager touchManager,
    required Size cachedSize,
    required double time,
    required BuildContext context,
  }) {
    final int effectiveCount = controller.effectiveParticleCount;
    final BlobTopology topology = controller.topology;
    if (_baseSphere.length ~/ 3 != effectiveCount || _baseTopology != topology) {
      generateBuffers(effectiveCount, topology);
    }
    touchManager.updateLocalTouches(context);
    final double alignOffsetX =
        controller.alignment.x * (cachedSize.width / 2.0);
    final double alignOffsetY =
        controller.alignment.y * (cachedSize.height / 2.0);

    final bool enableDepthSort = controller.effectiveDepthSort;
    final Float32List targetBuffer =
        enableDepthSort ? _rawPoints : _projectedPoints;

    BlobMath.projectParticles(
      count: effectiveCount,
      radius: controller.radius,
      scale: controller.scale,
      centerOffsetX: controller.centerOffset.dx + alignOffsetX,
      centerOffsetY: controller.centerOffset.dy + alignOffsetY,
      blobiness: controller.blobiness,
      dispersion: controller.dispersion,
      rotationX: controller.rotationX,
      rotationY: controller.rotationY,
      time: time,
      viewportWidth: cachedSize.width,
      viewportHeight: cachedSize.height,
      activeTouches: touchManager.localTouchesFlat,
      baseSphere: _baseSphere,
      projectedPoints: targetBuffer,
      autoRotationSpeed: controller.autoRotationSpeed,
      noiseFrequency: controller.noiseFrequency,
      viewDistance: controller.viewDistance,
      noiseType: controller.noiseType,
      customNoise: controller.customNoise,
      touchRadiusFactor: controller.touchRadiusFactor,
      touchMode: controller.touchMode,
      depths: enableDepthSort ? _depths : null,
      audio: controller.audioBuffer(),
    );

    if (enableDepthSort) {
      BlobMath.sortParticlesByDepth(
        count: effectiveCount,
        sourcePoints: _rawPoints,
        depths: _depths,
        sortedPoints: _projectedPoints,
        scratchBinCounts: _binCounts,
        scratchBinOffsets: _binOffsets,
        scratchParticleBins: _particleBins,
        numBins: 64,
      );
    }
  }

  /// Processes frame computation on animation tick.
  ///
  /// [onComputeError] is called if the background worker raises an exception
  /// during an active compute call. The frame is skipped gracefully.
  void processTick({
    required BlobController controller,
    required BlobTouchManager touchManager,
    required Size cachedSize,
    required double time,
    required BuildContext context,
    required bool isStillMounted,
    required VoidCallback onFrameUpdated,
    void Function(BlobFlutterException error, StackTrace? stackTrace)?
        onComputeError,
    bool hasActiveShader = false,
  }) {
    final bool isCustomWithNoise =
        controller.noiseType == BlobNoiseType.custom &&
            controller.customNoise != null;

    if (isCustomWithNoise) {
      // Custom noise callbacks (such as anonymous closures or lambdas) cannot be serialized
      // across isolate boundaries via SendPort in Dart. We execute CPU projection directly
      // on the main thread (<0.5ms for 3,000 particles) with zero GC and full closure compatibility.
      _computeStopwatch
        ..reset()
        ..start();
      projectParticlesSync(
        controller: controller,
        touchManager: touchManager,
        cachedSize: cachedSize,
        time: time,
        context: context,
      );
      _recordCompute(usedWorker: false);
      onFrameUpdated();
    } else if (_workerReady && !_workerBusy) {
      _workerBusy = true;
      final recycle = _recycleBuffer;
      _recycleBuffer = null;
      final params = buildWorkerParams(
        controller: controller,
        touchManager: touchManager,
        cachedSize: cachedSize,
        time: time,
        context: context,
      );
      _computeStopwatch
        ..reset()
        ..start();
      final int requestGen = _computeGeneration;
      _worker!.compute(params, recycle).then((result) {
        _workerBusy = false;
        if (!isStillMounted || result == null) return;
        // Discard stale results produced before a pause, static render, or buffer resize.
        if (requestGen != _computeGeneration) {
          if (result.length == _projectedPoints.length) {
            _recycleBuffer = result;
          }
          return;
        }
        // On the web the worker is a synchronous stand-in on the UI thread.
        _recordCompute(usedWorker: !kIsWeb);
        if (_projectedPoints.isNotEmpty) {
          _recycleBuffer = _projectedPoints;
        }
        _projectedPoints = result;
        final bool hadPendingTouch = _pendingTouchRefresh;
        _pendingTouchRefresh = false;
        onFrameUpdated();
        if (hadPendingTouch && isStillMounted) {
          // Immediately dispatch the latest touch state without waiting a full frame.
          processTick(
            controller: controller,
            touchManager: touchManager,
            cachedSize: cachedSize,
            time: time,
            context: context,
            isStillMounted: isStillMounted,
            onFrameUpdated: onFrameUpdated,
            onComputeError: onComputeError,
            hasActiveShader: hasActiveShader,
          );
        }
      }).catchError((Object err, StackTrace st) {
        // Compute error: worker stays alive but we skip this frame's result.
        _workerBusy = false;
        _pendingTouchRefresh = false;
        final exception =
            BlobWorkerException.computeFailed(cause: err, stackTrace: st);
        onComputeError?.call(exception, st);
      });
    } else if (!_workerReady) {
      _computeStopwatch
        ..reset()
        ..start();
      projectParticlesSync(
        controller: controller,
        touchManager: touchManager,
        cachedSize: cachedSize,
        time: time,
        context: context,
      );
      _recordCompute(usedWorker: false);
      onFrameUpdated();
    } else if (hasActiveShader &&
        (controller.isColorAnimated || controller.isRainbowMode)) {
      // Worker is computing next particle positions; only refresh when a live
      // GPU shader is actively animating colors to avoid wasted repaints.
      onFrameUpdated();
    }
  }

  /// Test hook to simulate unexpected error during static frame render in test environments.
  @visibleForTesting
  static void Function()? debugOnRenderStaticFrame;

  /// Renders a single static frame (used when paused or resizing).
  void renderStaticFrame({
    required BlobController controller,
    required BlobTouchManager touchManager,
    required Size cachedSize,
    required double time,
    required BuildContext context,
    required VoidCallback onFrameUpdated,
  }) {
    if (cachedSize == Size.zero) return;
    if (debugOnRenderStaticFrame != null) {
      debugOnRenderStaticFrame!();
    }
    invalidateInFlight();
    projectParticlesSync(
      controller: controller,
      touchManager: touchManager,
      cachedSize: cachedSize,
      time: time,
      context: context,
    );
    onFrameUpdated();
  }

  /// Disposes background worker isolate.
  void dispose() {
    invalidateInFlight();
    _worker?.dispose();
    _worker = null;
    _workerReady = false;
    _workerBusy = false;
  }
}
