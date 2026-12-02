import 'dart:math' as math;

import 'package:flutter/foundation.dart' show visibleForTesting;

import 'blob_controller.dart';

/// Smooths raw microphone/audio levels using an attack/release envelope filter
/// and detects sudden energy spikes to drive [BlobController] automatically.
///
/// Ideal for AI voice assistants (speech amplitude / TTS levels) and live
/// music visualizers where raw PCM or FFT inputs flicker too rapidly.
///
/// ```dart
/// final smoother = BlobAudioSmoother();
/// // On each audio frame:
/// smoother.feedAmplitude(blobController, micVolume);
/// ```
class BlobAudioSmoother {
  /// Smoothing factor in `(0.0, 1.0]` applied when a band level rises.
  final double attack;

  /// Smoothing factor in `(0.0, 1.0]` applied when a band level falls.
  final double release;

  /// Whether sudden energy spikes automatically trigger [BlobController.audioPulse].
  final bool autoPulse;

  /// Minimum energy rise above the running baseline required to trigger a beat pulse.
  final double beatThreshold;

  /// Minimum interval between consecutive automatic beat pulses.
  final Duration beatCooldown;

  final double Function() _clock;

  double _bass = 0.0;
  double _mid = 0.0;
  double _treble = 0.0;
  double _energyAvg = 0.0;
  double _lastPulseTime = double.negativeInfinity;

  /// Creates an audio envelope smoother.
  BlobAudioSmoother({
    this.attack = 0.45,
    this.release = 0.12,
    this.autoPulse = true,
    this.beatThreshold = 0.22,
    this.beatCooldown = const Duration(milliseconds: 220),
    @visibleForTesting double Function()? clock,
  })  : assert(attack > 0.0 && attack <= 1.0,
            "BlobAudioSmoother: 'attack' must be in (0, 1]."),
        assert(release > 0.0 && release <= 1.0,
            "BlobAudioSmoother: 'release' must be in (0, 1]."),
        assert(beatThreshold > 0.0,
            "BlobAudioSmoother: 'beatThreshold' must be > 0."),
        _clock = clock ?? _defaultClock();

  static double Function() _defaultClock() {
    final watch = Stopwatch()..start();
    return () => watch.elapsedMicroseconds / 1e6;
  }

  /// Current smoothed bass level (`[0.0, 2.0]`).
  double get bass => _bass;

  /// Current smoothed mid-range level (`[0.0, 2.0]`).
  double get mid => _mid;

  /// Current smoothed treble level (`[0.0, 2.0]`).
  double get treble => _treble;

  double _smooth(double current, double target) {
    final double safe =
        target.isNaN || target.isInfinite ? 0.0 : target.clamp(0.0, 2.0);
    final double factor = safe > current ? attack : release;
    return current + (safe - current) * factor;
  }

  /// Smooths raw [bass], [mid], and [treble] levels (`0.0` to `2.0`), pushes
  /// them to [controller], and optionally triggers [BlobController.audioPulse]
  /// on sudden energy spikes.
  void update(
    BlobController controller, {
    double bass = 0.0,
    double mid = 0.0,
    double treble = 0.0,
  }) {
    _bass = _smooth(_bass, bass);
    _mid = _smooth(_mid, mid);
    _treble = _smooth(_treble, treble);

    controller.setAudioLevels(bass: _bass, mid: _mid, treble: _treble);

    final double energy = _bass * 0.5 + _mid * 0.35 + _treble * 0.15;
    final double delta = energy - _energyAvg;
    _energyAvg += delta * 0.12;

    if (autoPulse && delta >= beatThreshold) {
      final double now = _clock();
      final double cooldownSeconds = beatCooldown.inMicroseconds / 1e6;
      if (now - _lastPulseTime >= cooldownSeconds) {
        _lastPulseTime = now;
        final double strength = (delta / beatThreshold).clamp(0.4, 2.0);
        controller.audioPulse(strength);
      }
    }
  }

  /// Maps a single scalar speech or microphone [amplitude] (`0.0` to `1.0+`)
  /// into natural voice-reactive frequency bands and updates [controller].
  void feedAmplitude(BlobController controller, double amplitude) {
    final double safe = amplitude.isNaN || amplitude.isInfinite
        ? 0.0
        : amplitude.clamp(0.0, 2.0).toDouble();
    update(
      controller,
      bass: safe * 0.95,
      mid: safe * 0.75,
      treble: safe * 0.35,
    );
  }

  /// Splits normalized FFT [magnitudes] (`0.0` to `1.0+`) into bass, mid, and
  /// treble frequency zones, smooths them, and updates [controller].
  void feedSpectrum(BlobController controller, List<double> magnitudes) {
    if (magnitudes.isEmpty) {
      update(controller);
      return;
    }

    final int len = magnitudes.length;
    final int bassEnd = math.max(1, (len * 0.15).ceil());
    final int midEnd = math.max(bassEnd, (len * 0.50).ceil());

    double averageRange(int start, int end) {
      if (end <= start) return 0.0;
      double sum = 0.0;
      for (int i = start; i < end; i++) {
        final double v = magnitudes[i];
        if (!v.isNaN && !v.isInfinite && v > 0.0) {
          sum += v;
        }
      }
      return sum / (end - start);
    }

    final double b = averageRange(0, bassEnd);
    final double m = midEnd > bassEnd ? averageRange(bassEnd, midEnd) : b;
    final double t = len > midEnd ? averageRange(midEnd, len) : m;

    update(controller, bass: b, mid: m, treble: t);
  }

  /// Resets all smoothed levels and beat-detection state back to zero.
  void reset() {
    _bass = 0.0;
    _mid = 0.0;
    _treble = 0.0;
    _energyAvg = 0.0;
    _lastPulseTime = double.negativeInfinity;
  }
}
