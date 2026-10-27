import 'dart:math' as math;
import 'dart:typed_data';

/// Layout of the flat audio buffer handed to `BlobMath.projectParticles`.
///
/// An empty buffer means "no audio": projection takes its usual path.
abstract final class BlobAudioLayout {
  static const int bass = 0;
  static const int mid = 1;
  static const int treble = 2;

  /// Seconds on the audio clock (real time, independent of `motion.speed`).
  static const int clock = 3;

  /// First pulse slot. Each slot holds [pulseStride] floats:
  /// age in seconds, strength, and the x/y of its view-space origin.
  static const int pulses = 4;
  static const int pulseStride = 4;
  static const int maxPulses = 4;
  static const int length = pulses + pulseStride * maxPulses;

  /// Seconds a pulse stays on the surface before it is dropped.
  static const double pulseLifetime = 1.4;
}

/// Sound levels and beat ripples fed by the app, encoded once per frame.
class BlobAudioState {
  BlobAudioState({double Function()? clock})
      : _clock = clock ?? _stopwatchClock();

  final double Function() _clock;
  final Float32List _buffer = Float32List(BlobAudioLayout.length);
  static final Float32List _silent = Float32List(0);
  final math.Random _random = math.Random(7);

  double bass = 0.0;
  double mid = 0.0;
  double treble = 0.0;

  // Ring of pulses: start time on the audio clock, strength, origin x/y.
  final Float64List _pulseStart = Float64List(BlobAudioLayout.maxPulses)
    ..fillRange(0, BlobAudioLayout.maxPulses, double.negativeInfinity);
  final Float64List _pulseStrength = Float64List(BlobAudioLayout.maxPulses);
  final Float64List _pulseX = Float64List(BlobAudioLayout.maxPulses);
  final Float64List _pulseY = Float64List(BlobAudioLayout.maxPulses);
  int _nextPulse = 0;

  static double Function() _stopwatchClock() {
    final watch = Stopwatch()..start();
    return () => watch.elapsedMicroseconds / 1e6;
  }

  bool get _hasLevels => bass > 0.0 || mid > 0.0 || treble > 0.0;

  bool _hasLivePulse(double now) {
    for (int k = 0; k < BlobAudioLayout.maxPulses; k++) {
      if (_pulseStrength[k] > 0.0 &&
          now - _pulseStart[k] < BlobAudioLayout.pulseLifetime) {
        return true;
      }
    }
    return false;
  }

  /// Whether anything audible is still shaping the surface.
  bool get isActive => _hasLevels || _hasLivePulse(_clock());

  /// Starts a ripple near the point of the blob facing the camera. Each
  /// pulse lands slightly off-centre so consecutive beats do not overlap.
  void pulse(double strength) {
    final int k = _nextPulse;
    _nextPulse = (_nextPulse + 1) % BlobAudioLayout.maxPulses;
    final double angle = _random.nextDouble() * math.pi * 2.0;
    final double offset = 0.15 + _random.nextDouble() * 0.25;
    _pulseStart[k] = _clock();
    _pulseStrength[k] = strength;
    _pulseX[k] = math.cos(angle) * offset;
    _pulseY[k] = math.sin(angle) * offset;
  }

  void clear() {
    bass = 0.0;
    mid = 0.0;
    treble = 0.0;
    _pulseStrength.fillRange(0, BlobAudioLayout.maxPulses, 0.0);
  }

  /// The buffer for this frame, or an empty one when nothing is audible.
  Float32List encode() {
    final double now = _clock();
    if (!_hasLevels && !_hasLivePulse(now)) return _silent;
    _buffer[BlobAudioLayout.bass] = bass;
    _buffer[BlobAudioLayout.mid] = mid;
    _buffer[BlobAudioLayout.treble] = treble;
    // Wrapped like the animation clock to keep float32 precision.
    _buffer[BlobAudioLayout.clock] = now % (math.pi * 200.0);
    for (int k = 0; k < BlobAudioLayout.maxPulses; k++) {
      final int o = BlobAudioLayout.pulses + k * BlobAudioLayout.pulseStride;
      final double age = now - _pulseStart[k];
      final bool live =
          _pulseStrength[k] > 0.0 && age < BlobAudioLayout.pulseLifetime;
      _buffer[o] = live ? age : 0.0;
      _buffer[o + 1] = live ? _pulseStrength[k] : 0.0;
      _buffer[o + 2] = _pulseX[k];
      _buffer[o + 3] = _pulseY[k];
    }
    return _buffer;
  }
}
