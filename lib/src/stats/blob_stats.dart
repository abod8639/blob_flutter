import 'package:flutter/foundation.dart';

/// Rendering statistics reported periodically during blob animation.
@immutable
class BlobStats with Diagnosticable {
  /// Empty/initial statistics snapshot before any frames are computed.
  static const BlobStats empty = BlobStats(
    fps: 0.0,
    averageComputeTime: Duration.zero,
    particleCount: 0,
    isUsingWorker: false,
    adaptiveLevel: 0,
  );

  /// Frames rendered per second over the last reporting window.
  final double fps;

  /// Average time to compute one frame's particle positions.
  ///
  /// On the background isolate, this is the round trip from request to result.
  final Duration averageComputeTime;

  /// Number of particles being simulated.
  final int particleCount;

  /// Whether frames were computed on the background isolate rather than the
  /// UI thread (custom noise and Flutter Web compute on the UI thread).
  final bool isUsingWorker;

  /// How far adaptive performance has stepped quality down:
  /// 0 = full, 1 = interleaved frames, 2 = interleaved and capped to 30 fps.
  final int adaptiveLevel;

  /// Creates a statistics snapshot.
  const BlobStats({
    required this.fps,
    required this.averageComputeTime,
    required this.particleCount,
    required this.isUsingWorker,
    this.adaptiveLevel = 0,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BlobStats &&
          other.fps == fps &&
          other.averageComputeTime == averageComputeTime &&
          other.particleCount == particleCount &&
          other.isUsingWorker == isUsingWorker &&
          other.adaptiveLevel == adaptiveLevel;

  @override
  int get hashCode => Object.hash(
        fps,
        averageComputeTime,
        particleCount,
        isUsingWorker,
        adaptiveLevel,
      );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DoubleProperty('fps', fps))
      ..add(DiagnosticsProperty<Duration>(
          'averageComputeTime', averageComputeTime))
      ..add(IntProperty('particleCount', particleCount))
      ..add(FlagProperty('isUsingWorker',
          value: isUsingWorker, ifTrue: 'using worker'))
      ..add(IntProperty('adaptiveLevel', adaptiveLevel));
  }

  @override
  String toString({DiagnosticLevel minLevel = DiagnosticLevel.info}) =>
      'BlobStats(fps: ${fps.toStringAsFixed(1)}, '
      'compute: ${(averageComputeTime.inMicroseconds / 1000).toStringAsFixed(2)} ms, '
      'particles: $particleCount, worker: $isUsingWorker'
      '${adaptiveLevel > 0 ? ', adaptive level: $adaptiveLevel' : ''})';
}

/// Backwards compatibility alias for [BlobStats].
typedef BlobFrameStats = BlobStats;
