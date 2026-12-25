import 'dart:math' as math;
import 'dart:typed_data';

import 'package:blob_flutter/blob_flutter.dart';
import 'package:blob_flutter/src/blob_audio.dart';
import 'package:blob_flutter/src/workers/blob_compute_params.dart';
import 'package:blob_flutter/src/workers/blob_worker_web.dart' as web_worker;
// ignore: deprecated_member_use
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BlobTopology & BlobMath.generateTopology', () {
    test('generates valid finite buffers for every topology and sample count',
        () {
      for (final topology in BlobTopology.values) {
        for (final count in [1, 7, 250]) {
          final pts = BlobMath.generateTopology(topology, count);
          expect(pts.length, count * 3);
          for (int i = 0; i < pts.length; i++) {
            expect(pts[i].isFinite, isTrue, reason: '$topology[$i]');
          }
        }
      }
    });

    test('each topology matches its expected 3D geometric bounds', () {
      const count = 300;

      final sphere = BlobMath.generateTopology(BlobTopology.sphere, count);
      for (int i = 0; i < count; i++) {
        final x = sphere[i * 3];
        final y = sphere[i * 3 + 1];
        final z = sphere[i * 3 + 2];
        final r = math.sqrt(x * x + y * y + z * z);
        expect(r, closeTo(1.0, 0.001));
      }

      final torus = BlobMath.generateTopology(BlobTopology.torus, count);
      for (int i = 0; i < count; i++) {
        final x = torus[i * 3];
        final y = torus[i * 3 + 1];
        final z = torus[i * 3 + 2];
        final xzR = math.sqrt(x * x + z * z);
        final tubeDist = math.sqrt((xzR - 0.70) * (xzR - 0.70) + y * y);
        expect(tubeDist, closeTo(0.30, 0.002));
      }

      final ring = BlobMath.generateTopology(BlobTopology.ring, count);
      for (int i = 0; i < count; i++) {
        final x = ring[i * 3];
        final y = ring[i * 3 + 1];
        final z = ring[i * 3 + 2];
        final rad = math.sqrt(x * x + z * z);
        expect(y.abs(), lessThanOrEqualTo(0.075));
        expect(rad, inInclusiveRange(0.57, 1.03));
      }

      final cube = BlobMath.generateTopology(BlobTopology.cube, count);
      for (int i = 0; i < count; i++) {
        final x = cube[i * 3].abs();
        final y = cube[i * 3 + 1].abs();
        final z = cube[i * 3 + 2].abs();
        expect(math.max(x, math.max(y, z)), closeTo(0.72, 0.001));
      }

      final helix = BlobMath.generateTopology(BlobTopology.helix, count);
      for (int i = 0; i < count; i++) {
        final x = helix[i * 3];
        final y = helix[i * 3 + 1];
        final z = helix[i * 3 + 2];
        final rad = math.sqrt(x * x + z * z);
        expect(y.abs(), lessThanOrEqualTo(0.92));
        expect(rad, inInclusiveRange(0.49, 0.61));
      }
    });

    test('generateTopology caches results and evicts oldest beyond limit', () {
      final first = BlobMath.generateTopology(BlobTopology.torus, 123);
      final second = BlobMath.generateTopology(BlobTopology.torus, 123);
      expect(identical(first, second), isTrue);

      for (int i = 0; i < 10; i++) {
        BlobMath.generateTopology(BlobTopology.ring, 200 + i);
      }
      final rebuilt = BlobMath.generateTopology(BlobTopology.torus, 123);
      expect(rebuilt, equals(first));
    });

    test('projectParticles handles all topologies with active audio buffer',
        () {
      final controller = BlobController()
        ..setAudioLevels(bass: 0.8, mid: 0.5, treble: 0.3)
        ..audioPulse(1.0);
      final audio = controller.audioBuffer();
      const count = 120;
      final out = Float32List(count * 2);

      for (final topology in BlobTopology.values) {
        final base = BlobMath.generateTopology(topology, count);
        BlobMath.projectParticles(
          count: count,
          radius: 100.0,
          blobiness: 1.0,
          dispersion: 0.2,
          rotationX: 0.2,
          rotationY: 0.4,
          time: 1.5,
          viewportWidth: 300,
          viewportHeight: 300,
          activeTouches: Float32List(0),
          baseSphere: base,
          projectedPoints: out,
          autoRotationSpeed: 0.5,
          noiseFrequency: 1.0,
          viewDistance: 2.0,
          audio: audio,
        );
        for (int i = 0; i < out.length; i++) {
          expect(out[i].isFinite, isTrue, reason: '$topology out[$i]');
        }
      }

      controller.dispose();
    });
  });

  group('BlobShape & Worker Topology Plumbing', () {
    test(
        'BlobShape supports topology in constructor, fill, copyWith, lerp, equality',
        () {
      const a = BlobShape(topology: BlobTopology.torus);
      const b = BlobShape.fill(topology: BlobTopology.helix);
      expect(a.topology, BlobTopology.torus);
      expect(b.topology, BlobTopology.helix);
      expect(a, isNot(equals(const BlobShape(topology: BlobTopology.cube))));
      expect(
          a.copyWith(topology: BlobTopology.ring).topology, BlobTopology.ring);
      expect(BlobShape.lerp(a, b, 0.2).topology, BlobTopology.torus);
      expect(BlobShape.lerp(a, b, 0.8).topology, BlobTopology.helix);
    });

    test(
        'ProjectParamsFlat round-trips topologyIndex and defaults legacy messages to 0',
        () {
      final params = ProjectParamsFlat(
        count: 64,
        radius: 100,
        blobiness: 1.0,
        dispersion: 0.0,
        rotationX: 0.0,
        rotationY: 0.0,
        time: 0.5,
        viewportWidth: 200,
        viewportHeight: 200,
        encodedTouches: Float32List(0),
        autoRotationSpeed: 0.5,
        noiseFrequency: 1.0,
        viewDistance: 2.0,
        noiseTypeIndex: 0,
        topologyIndex: BlobTopology.cube.index,
      );

      final buf = List<Object?>.filled(23, null);
      final restored = ProjectParamsFlat.fromMessage(params.toMessage(buf));
      expect(restored.topologyIndex, BlobTopology.cube.index);

      final legacyMsg = params.toMessage().sublist(0, 22);
      final restoredLegacy = ProjectParamsFlat.fromMessage(legacyMsg);
      expect(restoredLegacy.topologyIndex, 0);
    });

    test(
        'Native and Web BlobWorkers switch topologies dynamically without restart',
        () async {
      const count = 48;
      final sphere = BlobMath.generateTopology(BlobTopology.sphere, count);

      final native = BlobWorker();
      final web = web_worker.BlobWorker();
      await native.init(sphere, count);
      await web.init(sphere, count);

      try {
        for (final topology in [BlobTopology.ring, BlobTopology.helix]) {
          final params = ProjectParamsFlat(
            count: count,
            radius: 90.0,
            blobiness: 0.0,
            dispersion: 0.0,
            rotationX: 0.0,
            rotationY: 0.0,
            time: 0.0,
            viewportWidth: 300.0,
            viewportHeight: 300.0,
            encodedTouches: Float32List(0),
            autoRotationSpeed: 0.0,
            noiseFrequency: 1.0,
            viewDistance: 2.0,
            noiseTypeIndex: BlobNoiseType.harmonic.index,
            topologyIndex: topology.index,
            enableDepthSort: false,
          );
          final nativeRes = await native.compute(params);
          final webRes = await web.compute(params);
          expect(nativeRes, isNotNull);
          expect(webRes, isNotNull);
          expect(nativeRes!.length, count * 2);
          expect(webRes!.length, count * 2);
          for (int i = 0; i < count * 2; i++) {
            expect(nativeRes[i], closeTo(webRes[i], 0.001));
          }
        }
      } finally {
        native.dispose();
        web.dispose();
      }
    });
  });

  group('BlobAudioSmoother & AI Voice Assistant Presets', () {
    test(
        'BlobAudioSmoother applies attack/release smoothing and sanitizes invalid values',
        () {
      double now = 0.0;
      final smoother = BlobAudioSmoother(
        attack: 0.5,
        release: 0.1,
        autoPulse: false,
        clock: () => now,
      );
      final controller = BlobController();

      smoother.update(controller, bass: 1.0, mid: 0.5, treble: 0.2);
      expect(smoother.bass, closeTo(0.5, 0.001));
      expect(smoother.mid, closeTo(0.25, 0.001));
      expect(smoother.treble, closeTo(0.1, 0.001));
      expect(controller.isAudioActive, isTrue);

      // Release decays slower than attack rises (1 frame at 60 Hz).
      now += 1.0 / 60.0;
      smoother.update(controller, bass: 0.0, mid: 0.0, treble: 0.0);
      expect(smoother.bass, closeTo(0.45, 0.001));

      // NaN and Infinity do not corrupt state
      smoother.update(controller, bass: double.nan, mid: double.infinity);
      expect(smoother.bass.isFinite, isTrue);
      expect(smoother.mid.isFinite, isTrue);

      smoother.reset();
      expect(smoother.bass, 0.0);
      expect(smoother.mid, 0.0);
      expect(smoother.treble, 0.0);
      controller.dispose();
    });

    test(
        'BlobAudioSmoother autoPulse triggers on beat onset and respects cooldown',
        () {
      double now = 0.0;
      BlobController.debugAudioClock = () => now;
      final smoother = BlobAudioSmoother(
        attack: 1.0,
        release: 1.0,
        beatThreshold: 0.25,
        beatCooldown: const Duration(milliseconds: 200),
        clock: () => now,
      );
      final controller = BlobController();

      try {
        // Sudden loud spike triggers pulse slot 0
        smoother.update(controller, bass: 1.0, mid: 0.8, treble: 0.5);
        final buf1 = controller.audioBuffer();
        expect(buf1[BlobAudioLayout.pulses + 1], greaterThan(0.0));
        expect(buf1[BlobAudioLayout.pulses + BlobAudioLayout.pulseStride + 1],
            0.0);

        // Second spike inside cooldown (50 ms) should NOT trigger slot 1
        now = 0.05;
        smoother.update(controller, bass: 0.0);
        smoother.update(controller, bass: 1.5, mid: 1.2, treble: 1.0);
        final buf2 = controller.audioBuffer();
        expect(buf2[BlobAudioLayout.pulses + BlobAudioLayout.pulseStride + 1],
            0.0);

        // Spike after cooldown (300 ms) triggers slot 1
        now = 0.30;
        smoother.update(controller, bass: 0.0);
        smoother.update(controller, bass: 1.8, mid: 1.5, treble: 1.2);
        final buf3 = controller.audioBuffer();
        expect(
          buf3[BlobAudioLayout.pulses + BlobAudioLayout.pulseStride + 1],
          greaterThan(0.0),
        );
      } finally {
        BlobController.debugAudioClock = null;
        controller.dispose();
      }
    });

    test('BlobAudioSmoother feedAmplitude and feedSpectrum drive controller',
        () {
      final smoother =
          BlobAudioSmoother(attack: 1.0, release: 1.0, autoPulse: false);
      final controller = BlobController();

      smoother.feedAmplitude(controller, 1.0);
      expect(smoother.bass, closeTo(0.95, 0.001));
      expect(smoother.mid, closeTo(0.75, 0.001));
      expect(smoother.treble, closeTo(0.35, 0.001));

      smoother
          .feedSpectrum(controller, [0.9, 0.8, 0.4, 0.4, 0.2, 0.1, 0.1, 0.1]);
      expect(smoother.bass, greaterThan(0.5));
      expect(smoother.mid, greaterThan(0.1));
      expect(smoother.treble, greaterThan(0.0));

      smoother.feedSpectrum(controller, const []);
      expect(smoother.bass, 0.0);
      controller.dispose();
    });

    test(
        'AI assistant presets map all BlobAssistantState values and animate on controller',
        () async {
      for (final state in BlobAssistantState.values) {
        final preset = BlobStyle.fromAssistantState(state);
        expect(preset.shape.particleCount, greaterThan(0));
      }

      expect(BlobStyle.aiListening.shape.topology, BlobTopology.sphere);
      expect(BlobStyle.aiThinking.shape.topology, BlobTopology.sphere);
      expect(BlobStyle.aiSpeaking.shape.topology, BlobTopology.sphere);

      final controller = BlobController(style: BlobStyle.aiIdle);
      expect(controller.topology, BlobTopology.sphere);

      await controller.setAssistantState(
        BlobAssistantState.thinking,
        duration: Duration.zero,
      );
      expect(controller.style, BlobStyle.aiThinking);
      expect(controller.shape.noise, BlobNoise.vortex);

      await controller.setAssistantState(
        BlobAssistantState.listening,
        duration: Duration.zero,
      );
      expect(controller.style, BlobStyle.aiListening);
      expect(controller.shape.noise, BlobNoise.simplex);

      controller.dispose();
    });

    testWidgets(
        'BlobFlutter renders and updates across BlobTopology and AI assistant states',
        (tester) async {
      final controller = BlobController(style: BlobStyle.aiIdle);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter.controlled(controller: controller),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(BlobFlutter), findsOneWidget);

      for (final topology in BlobTopology.values) {
        controller.shape = controller.shape.copyWith(
          particleCount: 200,
          topology: topology,
        );
        await tester.pump();
      }

      final smoother = BlobAudioSmoother();
      smoother.feedAmplitude(controller, 0.8);
      await controller.setAssistantState(
        BlobAssistantState.speaking,
        duration: Duration.zero,
      );
      await tester.pump();
      expect(controller.style, BlobStyle.aiSpeaking);

      // Verify declarative widget rebuilds also rebase topology cleanly
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: BlobFlutter(
              style: BlobStyle(
                shape: BlobShape(
                  particleCount: 150,
                  topology: BlobTopology.helix,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final state = tester.state<State<BlobFlutter>>(find.byType(BlobFlutter));
      expect((state as dynamic).controller.topology, BlobTopology.helix);

      controller.dispose();
    });
  });
}
