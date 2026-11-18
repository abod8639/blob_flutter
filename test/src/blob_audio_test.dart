import 'dart:math' as math;
import 'dart:typed_data';

import 'package:blob_flutter/blob_flutter.dart' as web;
import 'package:blob_flutter/src/blob_audio.dart';
import 'package:blob_flutter/src/blob_controller.dart';
import 'package:blob_flutter/src/blob_math.dart';
import 'package:blob_flutter/src/blob_noise_type.dart';
import 'package:blob_flutter/src/workers/blob_compute_params.dart';
import 'package:flutter_test/flutter_test.dart';

/// Audio buffer with the given levels and pulses (age, strength, origin).
Float32List _audio({
  double bass = 0.0,
  double mid = 0.0,
  double treble = 0.0,
  double clock = 1.0,
  List<(double, double, double, double)> pulses = const [],
}) {
  final a = Float32List(BlobAudioLayout.length);
  a[BlobAudioLayout.bass] = bass;
  a[BlobAudioLayout.mid] = mid;
  a[BlobAudioLayout.treble] = treble;
  a[BlobAudioLayout.clock] = clock;
  for (int k = 0; k < pulses.length; k++) {
    final o = BlobAudioLayout.pulses + k * BlobAudioLayout.pulseStride;
    a[o] = pulses[k].$1;
    a[o + 1] = pulses[k].$2;
    a[o + 2] = pulses[k].$3;
    a[o + 3] = pulses[k].$4;
  }
  return a;
}

Float32List _project(
  Float32List sphere, {
  Float32List? audio,
  double blobiness = 1.0,
  BlobNoiseType noiseType = BlobNoiseType.harmonic,
}) {
  final count = sphere.length ~/ 3;
  final out = Float32List(count * 2);
  BlobMath.projectParticles(
    count: count,
    radius: 100.0,
    blobiness: blobiness,
    dispersion: 0.0,
    rotationX: 0.0,
    rotationY: 0.0,
    time: 0.7,
    viewportWidth: 400.0,
    viewportHeight: 400.0,
    activeTouches: Float32List(0),
    baseSphere: sphere,
    projectedPoints: out,
    autoRotationSpeed: 0.0,
    noiseFrequency: 1.0,
    viewDistance: 2.0,
    noiseType: noiseType,
    audio: audio,
  );
  return out;
}

void main() {
  final sphere = BlobMath.generateFibonacciSphere(800);
  final count = sphere.length ~/ 3;

  double meanAndSpread(Float32List audio, {required bool spread}) {
    double sum = 0.0, sumSq = 0.0;
    for (int i = 0; i < count; i++) {
      final d = BlobMath.audioDisplacementForTesting(
          audio, sphere[i * 3], sphere[i * 3 + 1], sphere[i * 3 + 2]);
      sum += d;
      sumSq += d * d;
    }
    final mean = sum / count;
    return spread ? math.sqrt(sumSq / count - mean * mean) : mean;
  }

  group('audio deformation', () {
    test('silence leaves the projection untouched', () {
      final plain = _project(sphere);
      expect(_project(sphere, audio: Float32List(0)), plain);
    });

    test('bass swells the whole body', () {
      final mean = meanAndSpread(_audio(bass: 1.0), spread: false);
      expect(mean, greaterThan(0.04));
      expect(mean, lessThan(0.12));
    });

    test('mids ripple the surface without inflating it', () {
      final audio = _audio(mid: 1.0);
      expect(meanAndSpread(audio, spread: false).abs(), lessThan(0.01));
      expect(meanAndSpread(audio, spread: true), greaterThan(0.015));
    });

    test('highs are a finer, smaller shimmer than mids', () {
      final mid = meanAndSpread(_audio(mid: 1.0), spread: true);
      final treble = meanAndSpread(_audio(treble: 1.0), spread: true);
      expect(treble, lessThan(mid));
      expect(treble, greaterThan(0.005));

      // Finer: neighbouring particles differ more relative to the amplitude.
      double roughness(Float32List audio) {
        double diff = 0.0, mag = 0.0;
        for (int i = 1; i < count; i++) {
          final a = BlobMath.audioDisplacementForTesting(
              audio, sphere[i * 3], sphere[i * 3 + 1], sphere[i * 3 + 2]);
          final b = BlobMath.audioDisplacementForTesting(
              audio, sphere[i * 3 - 3], sphere[i * 3 - 2], sphere[i * 3 - 1]);
          diff += (a - b).abs();
          mag += a.abs();
        }
        return diff / mag;
      }

      expect(roughness(_audio(treble: 1.0)),
          greaterThan(roughness(_audio(mid: 1.0))));
    });

    test('a beat travels as a ring away from the point facing the camera', () {
      double at(double age, double angle) =>
          BlobMath.audioDisplacementForTesting(
            _audio(pulses: [(age, 1.0, 0.0, 0.0)]),
            math.sin(angle),
            0.0,
            -math.cos(angle),
          );

      // The crest sits at 0.12 + 2.6 * age radians from the origin.
      const early = 0.1, late = 0.4;
      final crestEarly = 0.12 + 2.6 * early;
      final crestLate = 0.12 + 2.6 * late;
      expect(at(early, crestEarly), greaterThan(0.03));
      expect(at(early, crestEarly), greaterThan(at(early, crestLate)));
      expect(at(late, crestLate), greaterThan(at(late, crestEarly)));
      // It fades as it spreads, and is gone after its lifetime.
      expect(at(late, crestLate), lessThan(at(early, crestEarly)));
      expect(at(BlobAudioLayout.pulseLifetime + 0.1, 1.0), 0.0);
      // The far side is untouched while the ring is still in front.
      expect(at(early, math.pi), closeTo(0.0, 1e-9));
    });

    test('the ring starts where the camera looks, however the blob turns', () {
      const rotY = 1.2;
      // Object-space point that faces the camera after rotating by rotY.
      final fx = math.sin(rotY), fz = -math.cos(rotY);
      final audio = _audio(pulses: [(0.05, 1.0, 0.0, 0.0)]);
      // At the very start the crest is next to the origin: the facing point
      // rises while the opposite side does not move.
      final facing = BlobMath.audioDisplacementForTesting(audio, fx, 0.0, fz,
          rotationY: rotY);
      final opposite = BlobMath.audioDisplacementForTesting(
          audio, -fx, 0.0, -fz,
          rotationY: rotY);
      expect(facing.abs(), greaterThan(opposite.abs()));
      expect(opposite, closeTo(0.0, 1e-9));
    });

    test('loud audio never folds particles through the centre', () {
      final loud = _audio(
        bass: 2.0,
        mid: 2.0,
        treble: 2.0,
        pulses: [for (int k = 0; k < 4; k++) (0.05 * k, 2.0, 0.0, 0.0)],
      );
      final out = _project(sphere, audio: loud, blobiness: 6.0);
      for (int i = 0; i < count; i++) {
        final x = sphere[i * 3];
        if (x.abs() < 0.05) continue;
        // Without a camera rotation, x keeps its sign unless the radius
        // went negative.
        expect((out[i * 2] - 200.0) * x, greaterThan(0.0),
            reason: 'particle $i flipped through the centre');
      }
    });

    test('the wave carpet reacts too', () {
      final plain = _project(sphere, noiseType: BlobNoiseType.wave);
      final loud = _project(sphere,
          noiseType: BlobNoiseType.wave,
          audio: _audio(mid: 1.0, pulses: [(0.2, 1.0, 0.0, 0.0)]));
      expect(loud, isNot(equals(plain)));
    });
  });

  group('BlobController audio', () {
    late double now;
    setUp(() {
      now = 10.0;
      BlobController.debugAudioClock = () => now;
    });
    tearDown(() => BlobController.debugAudioClock = null);

    test('is silent until levels or pulses arrive', () {
      final c = BlobController();
      expect(c.isAudioActive, isFalse);
      expect(c.audioBuffer(), isEmpty);
      c.dispose();
    });

    test('levels are clamped and encoded', () {
      final c = BlobController();
      c.setAudioLevels(bass: 3.0, mid: 0.5, treble: -1.0);
      final a = c.audioBuffer();
      expect(a, hasLength(BlobAudioLayout.length));
      expect(a[BlobAudioLayout.bass], 2.0);
      expect(a[BlobAudioLayout.mid], 0.5);
      expect(a[BlobAudioLayout.treble], 0.0);
      expect(a[BlobAudioLayout.clock], closeTo(10.0, 1e-4));
      c.dispose();
    });

    test('pulses age on the audio clock and expire', () {
      final c = BlobController();
      c.audioPulse(0.8);
      now += 0.25;
      final a = c.audioBuffer();
      expect(a[BlobAudioLayout.pulses], closeTo(0.25, 1e-6));
      expect(a[BlobAudioLayout.pulses + 1], closeTo(0.8, 1e-6));
      expect(c.isAudioActive, isTrue);

      now += BlobAudioLayout.pulseLifetime;
      expect(c.isAudioActive, isFalse);
      expect(c.audioBuffer(), isEmpty);
      c.dispose();
    });

    test('a fifth pulse replaces the oldest', () {
      final c = BlobController();
      for (int k = 0; k < 5; k++) {
        c.audioPulse(1.0);
        now += 0.1;
      }
      final a = c.audioBuffer();
      final ages = [
        for (int k = 0; k < BlobAudioLayout.maxPulses; k++)
          a[BlobAudioLayout.pulses + k * BlobAudioLayout.pulseStride],
      ]..sort();
      expect(ages[0], closeTo(0.1, 1e-6));
      expect(ages[3], closeTo(0.4, 1e-6));
      c.dispose();
    });

    test('notifies only when sound starts, not on every frame', () {
      final c = BlobController();
      int notifications = 0;
      c.addListener(() => notifications++);
      c.setAudioLevels(bass: 0.5);
      c.setAudioLevels(bass: 0.6);
      c.audioPulse();
      expect(notifications, 1);
      c.clearAudio();
      expect(notifications, 2);
      expect(c.isAudioActive, isFalse);
      c.dispose();
    });

    test('zero-strength pulses are ignored', () {
      final c = BlobController();
      c.audioPulse(0.0);
      expect(c.isAudioActive, isFalse);
      c.dispose();
    });
  });

  group('audio across the worker boundary', () {
    ProjectParamsFlat params(Float32List? audio) => ProjectParamsFlat(
          count: count,
          radius: 100.0,
          blobiness: 1.0,
          dispersion: 0.0,
          rotationX: 0.0,
          rotationY: 0.0,
          time: 0.5,
          viewportWidth: 400.0,
          viewportHeight: 400.0,
          encodedTouches: Float32List(0),
          autoRotationSpeed: 0.0,
          noiseFrequency: 1.0,
          viewDistance: 2.0,
          noiseTypeIndex: BlobNoiseType.harmonic.index,
          webTemporalInterleaving: false,
          enableDepthSort: false,
          audio: audio,
        );

    test('survives the isolate message round trip', () {
      final audio = _audio(bass: 0.7, pulses: [(0.3, 1.0, 0.1, -0.2)]);
      final restored = ProjectParamsFlat.fromMessage(
          params(audio).toMessage(List<Object?>.filled(22, null)));
      expect(restored.audio, audio);
      expect(ProjectParamsFlat.fromMessage(params(null).toMessage()).audio,
          isEmpty);
    });

    test('older messages without audio still decode', () {
      final message = params(null).toMessage()..removeLast();
      expect(ProjectParamsFlat.fromMessage(message).audio, isEmpty);
    });

    test('the web worker applies the audio', () async {
      final worker = web.BlobWorker();
      await worker.init(sphere, count);
      final silent =
          Float32List.fromList((await worker.compute(params(null)))!);
      final loud = (await worker.compute(params(_audio(bass: 1.0))))!;
      expect(loud, isNot(equals(silent)));
      worker.dispose();
    });
  });
}
