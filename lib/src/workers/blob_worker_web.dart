import 'dart:typed_data';

import 'package:blob_flutter/blob_flutter.dart';

import 'blob_compute_params.dart';

/// Flutter Web stub for [BlobWorker].
///
/// Flutter Web does not support spawning true [Isolate]s via
/// `dart:isolate`.  This stub exposes the same async [BlobWorker] API but
/// executes the particle computation **synchronously** on the main thread,
/// preserving the original performance characteristics on Web while allowing
/// native builds to benefit from the parallel Isolate implementation.
///
/// The [Future] returned by [compute] resolves in the same microtask queue
/// (i.e., before the next event-loop iteration), so the ticker callback
/// behaves identically to the native path from the widget's perspective.
class BlobWorker {
  late Float32List _sphere;
  late Float32List _output;
  late Float32List _rawPoints;
  late Float32List _depths;

  /// Per-particle noise cache used while interleaving.
  late Float32List _displacements;
  final Int32List _binCounts = Int32List(64);
  final Int32List _binOffsets = Int32List(64);
  late Uint8List _particleBins;
  bool _disposed = false;
  int _frameIndex = 0;
  int _topologyIndex = 0;

  /// No-op on Web: stores references needed for synchronous computation.
  Future<void> init(
    Float32List baseSphere,
    int count, {
    int initialTopologyIndex = 0,
    void Function(BlobWorkerException error)? onError,
  }) async {
    _sphere = baseSphere;
    _output = Float32List(count * 2);
    _rawPoints = Float32List(count * 2);
    _depths = Float32List(count);
    _displacements = Float32List(count);
    _particleBins = Uint8List(count);
    _disposed = false;
    _frameIndex = 0;
    _topologyIndex = initialTopologyIndex;
  }

  /// Runs [BlobMath.projectParticles] synchronously and returns a completed
  /// [Future] wrapping the result buffer.
  ///
  /// When [p.isComplex] or [p.webTemporalInterleaving] is `true`, the noise
  /// is interleaved across alternating frames (even indices, then odd ones)
  /// while every particle is still rotated and projected each frame.
  ///
  /// When [p.enableDepthSort] is `true`, sorts particles from back to front using
  /// [BlobMath.sortParticlesByDepth] with zero per-frame heap allocations.
  Future<Float32List?> compute(ProjectParamsFlat p,
      [Float32List? recycleBuffer]) {
    if (_disposed) return Future.value(null);

    final int requiredLength = p.count * 2;
    if (_output.length != requiredLength) {
      _output = Float32List(requiredLength);
      _rawPoints = Float32List(requiredLength);
      _depths = Float32List(p.count);
      _displacements = Float32List(p.count);
      _particleBins = Uint8List(p.count);
      _frameIndex = 0;
    }
    final int safeTopology =
        p.topologyIndex.clamp(0, BlobTopology.values.length - 1);
    if (_sphere.length ~/ 3 != p.count || _topologyIndex != safeTopology) {
      _topologyIndex = safeTopology;
      _sphere = BlobMath.generateTopology(
        BlobTopology.values[safeTopology],
        p.count,
      );
    }

    final bool shouldInterleave = p.isComplex || p.webTemporalInterleaving;
    int startIndex = 0;
    int stride = 1;

    if (shouldInterleave) {
      if (_frameIndex > 0) {
        startIndex = _frameIndex % 2;
        stride = 2;
      }
      _frameIndex++;
    } else {
      _frameIndex = 0;
    }

    final bool enableDepthSort = p.enableDepthSort;
    final Float32List targetBuffer = enableDepthSort ? _rawPoints : _output;

    BlobMath.projectParticles(
      count: p.count,
      radius: p.radius,
      scale: p.scale,
      centerOffsetX: p.centerOffsetX,
      centerOffsetY: p.centerOffsetY,
      blobiness: p.blobiness,
      dispersion: p.dispersion,
      rotationX: p.rotationX,
      rotationY: p.rotationY,
      time: p.time,
      viewportWidth: p.viewportWidth,
      viewportHeight: p.viewportHeight,
      activeTouches: p.encodedTouches,
      baseSphere: _sphere,
      projectedPoints: targetBuffer,
      autoRotationSpeed: p.autoRotationSpeed,
      noiseFrequency: p.noiseFrequency,
      viewDistance: p.viewDistance,
      noiseType: BlobNoiseType
          .values[p.noiseTypeIndex.clamp(0, BlobNoiseType.values.length - 1)],
      touchRadiusFactor: p.touchRadiusFactor,
      touchMode: BlobTouchMode
          .values[p.touchModeIndex.clamp(0, BlobTouchMode.values.length - 1)],
      startIndex: startIndex,
      stride: stride,
      depths: enableDepthSort ? _depths : null,
      displacements: shouldInterleave ? _displacements : null,
      audio: p.audio,
    );

    if (enableDepthSort) {
      BlobMath.sortParticlesByDepth(
        count: p.count,
        sourcePoints: _rawPoints,
        depths: _depths,
        sortedPoints: _output,
        scratchBinCounts: _binCounts,
        scratchBinOffsets: _binOffsets,
        scratchParticleBins: _particleBins,
        numBins: 64,
      );
    }

    // Return the pre-allocated buffer directly (no copy on Web).
    return Future.value(_output);
  }

  /// Marks worker as disposed.
  void dispose() {
    _disposed = true;
  }
}
