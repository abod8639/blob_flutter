// Variant for the current source: adds scenarios for features 1.1.0 lacks.
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:blob_flutter/blob_flutter.dart';
import 'package:flutter/widgets.dart';

import 'bench.dart';

const String kLibraryLabel = 'current';

/// Synthetic 120 BPM track: a kick-driven bass, a drifting mid, noisy highs
/// and one beat pulse per kick, sent the way an audio app would.
Driver _audioDriver(BlobController controller) {
  Timer? timer;
  final watch = Stopwatch();
  final random = math.Random(1);
  int lastBeat = -1;
  return Driver(
    start: () {
      watch.start();
      timer = Timer.periodic(const Duration(milliseconds: 16), (_) {
        final double t = watch.elapsedMicroseconds / 1e6;
        final int beat = (t / 0.5).floor();
        final double sinceKick = t - beat * 0.5;
        controller.setAudioLevels(
          bass: 0.3 + 0.9 * math.exp(-sinceKick * 8),
          mid: 0.5 + 0.3 * math.sin(t * 2.3),
          treble: 0.2 + 0.3 * random.nextDouble(),
        );
        if (beat != lastBeat) {
          lastBeat = beat;
          controller.audioPulse(0.8);
        }
      });
    },
    stop: () => timer?.cancel(),
    dispose: controller.dispose,
  );
}

List<Scenario> variantScenarios(Size screen) => [
      Scenario(
        id: 'audio',
        group: 'Current only (10k)',
        label: 'audio reactive (120 BPM synthetic)',
        setup: () {
          final controller = BlobController(
              style: const BlobStyle(shape: BlobShape(particles: 10000)));
          return (
            child: BlobFlutter(controller: controller),
            driver: _audioDriver(controller),
          );
        },
      ),
      Scenario(
        id: 'adaptive-20k',
        group: 'Current only',
        label: 'BlobPerformance.auto, 20000',
        setup: () => (
          child: const BlobFlutter(
            style: BlobStyle(
              shape: BlobShape(particles: 20000),
              performance: BlobPerformance.auto,
            ),
          ),
          driver: null,
        ),
      ),
      Scenario(
        id: 'maxfps-30',
        group: 'Current only (10k)',
        label: 'maxFps: 30',
        setup: () => (
          child: const BlobFlutter(
            style: BlobStyle(
              shape: BlobShape(particles: 10000),
              performance: BlobPerformance(maxFps: 30),
            ),
          ),
          driver: null,
        ),
      ),
      Scenario(
        id: 'battery-preset',
        group: 'Current only',
        label: 'BlobPerformance.battery (30 fps, ≤2500 particles)',
        setup: () => (
          child: const BlobFlutter(
            style: BlobStyle(performance: BlobPerformance.battery),
          ),
          driver: null,
        ),
      ),
    ];

List<KernelCase> variantKernel() {
  const int count = 10000;
  final sphere = BlobMath.generateFibonacciSphere(count);
  final out = Float32List(count * 2);
  final depths = Float32List(count);
  // Levels, clock and four live pulses: the busiest audio frame.
  final audio = Float32List(20)
    ..setAll(0, [1.0, 0.8, 0.5, 3.0])
    ..setAll(4, [0.1, 1.0, 0.2, 0.1, 0.4, 0.8, -0.2, 0.3])
    ..setAll(12, [0.7, 0.6, 0.1, -0.3, 1.0, 0.5, 0.3, 0.2]);
  return [
    KernelCase(
      id: 'project+audio',
      count: count,
      noise: BlobNoiseType.harmonic.name,
      run: (t) => BlobMath.projectParticles(
        count: count,
        radius: 150,
        blobiness: 1.0,
        dispersion: 0.0,
        rotationX: 0.2,
        rotationY: 0.1,
        time: t,
        viewportWidth: 400,
        viewportHeight: 800,
        activeTouches: Float32List(0),
        baseSphere: sphere,
        projectedPoints: out,
        autoRotationSpeed: 0.5,
        noiseFrequency: 1.0,
        viewDistance: 2.0,
        depths: depths,
        audio: audio,
      ),
    ),
  ];
}
