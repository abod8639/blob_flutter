import 'dart:math' as math;
import 'dart:typed_data';

import 'package:blob_flutter/src/blob_compute_params.dart';
import 'package:blob_flutter/src/blob_controller.dart';
import 'package:blob_flutter/src/blob_flutter_widget.dart';
import 'package:blob_flutter/src/blob_math.dart';
import 'package:blob_flutter/src/blob_noise_type.dart';
import 'package:blob_flutter/src/blob_painter.dart';
import 'package:blob_flutter/src/blob_particle_coordinator.dart';
import 'package:blob_flutter/src/blob_touch_manager.dart';
import 'package:blob_flutter/src/blob_visibility_manager.dart';
import 'package:blob_flutter/src/blob_worker_native.dart' as native;
import 'package:blob_flutter/src/blob_worker_web.dart' as web;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _customNoise(
        double px, double py, double pz, double f, double t, double b) =>
    1.0 + 0.1 * px * t;

ProjectParamsFlat _params({
  required int count,
  required double time,
  bool isComplex = false,
  bool webTemporalInterleaving = false,
  bool enableDepthSort = false,
}) {
  return ProjectParamsFlat(
    count: count,
    radius: 100.0,
    blobiness: 1.0,
    dispersion: 0.0,
    rotationX: 0.0,
    rotationY: 0.0,
    time: time,
    viewportWidth: 400.0,
    viewportHeight: 400.0,
    encodedTouches: Float32List(0),
    autoRotationSpeed: 0.5,
    noiseFrequency: 1.0,
    viewDistance: 2.0,
    noiseTypeIndex: BlobNoiseType.harmonic.index,
    isComplex: isComplex,
    webTemporalInterleaving: webTemporalInterleaving,
    enableDepthSort: enableDepthSort,
  );
}

Widget _host(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: Center(child: SizedBox(width: 300, height: 300, child: child)),
    ),
  );
}

dynamic _state(WidgetTester tester) =>
    tester.state(find.byType(BlobFlutter)) as dynamic;

BlobPainter _painter(WidgetTester tester) {
  final customPaint = tester.widget<CustomPaint>(
    find.descendant(
      of: find.byType(BlobFlutter),
      matching: find.byType(CustomPaint),
    ),
  );
  return customPaint.painter! as BlobPainter;
}

void main() {
  group('BlobController', () {
    test('applyDamping decays by elapsed time, not by frame count', () {
      final at60Hz = BlobController(dampingFactor: 0.9);
      final at120Hz = BlobController(dampingFactor: 0.9);
      at60Hz.addRotationImpulse(const Offset(10, 20));
      at120Hz.addRotationImpulse(const Offset(10, 20));

      for (int i = 0; i < 30; i++) {
        at60Hz.applyDamping(1 / 60);
      }
      for (int i = 0; i < 60; i++) {
        at120Hz.applyDamping(1 / 120);
      }

      expect(at120Hz.rotationX, closeTo(at60Hz.rotationX, 1e-9));
      expect(at120Hz.rotationY, closeTo(at60Hz.rotationY, 1e-9));
      // 30 frames at 60 Hz with dampingFactor 0.9 per frame.
      expect(at60Hz.rotationX, closeTo(0.1 * math.pow(0.9, 30), 1e-9));
    });

    test('maxFps getter, setter and validation', () {
      final controller = BlobController(maxFps: 30);
      expect(controller.maxFps, 30);

      int notifications = 0;
      controller.addListener(() => notifications++);
      controller.setMaxFps(30);
      expect(notifications, 0);
      controller.setMaxFps(null);
      expect(controller.maxFps, isNull);
      expect(notifications, 1);

      expect(() => BlobController(maxFps: 0), throwsAssertionError);
      expect(() => controller.setMaxFps(-1), throwsAssertionError);
      controller.dispose();
    });

    test('depth sort and cueing are only effective together', () {
      for (final sort in [true, false]) {
        for (final cueing in [true, false]) {
          final c = BlobController(
            enableDepthSort: sort,
            enableDepthCueing: cueing,
          );
          expect(c.effectiveDepthSort, sort && cueing);
          expect(c.effectiveDepthCueing, sort && cueing);
          c.dispose();
        }
      }
    });
  });

  group('Workers', () {
    test('native worker keeps interleaved particles from the latest frame',
        () async {
      const count = 40;
      final worker = native.BlobWorker();
      await worker.init(BlobMath.generateFibonacciSphere(count), count);

      // Mimic the coordinator's double buffering: frame N recycles frame N-2.
      final f0 = Float32List.fromList((await worker
          .compute(_params(count: count, time: 0.0, isComplex: true)))!);
      final f1 = Float32List.fromList((await worker
          .compute(_params(count: count, time: 1.0, isComplex: true)))!);
      final f2 = (await worker.compute(
          _params(count: count, time: 2.0, isComplex: true), f0))!;

      // Frame 2 only refreshes even particles; odd particle 1 must hold its
      // frame-1 position, not the two-frame-old position from the recycled buffer.
      expect(f2[2], f1[2]);
      expect(f2[3], f1[3]);
      expect(f2[2], isNot(f0[2]));
      // Even particle 2 is refreshed (particle 0 sits on the pole, so its x is fixed).
      expect(f2[4] != f1[4] || f2[5] != f1[5], isTrue);

      worker.dispose();
    });

    test('web worker honors webTemporalInterleaving', () async {
      const count = 40;
      final worker = web.BlobWorker();
      await worker.init(BlobMath.generateFibonacciSphere(count), count);

      final f0 = Float32List.fromList((await worker.compute(
          _params(count: count, time: 0.0, webTemporalInterleaving: true)))!);
      final f1 = (await worker.compute(
          _params(count: count, time: 1.0, webTemporalInterleaving: true)))!;

      // Second frame only updates odd particles.
      expect(f1[0], f0[0]);
      expect(f1[1], f0[1]);
      expect(f1[2], isNot(f0[2]));

      worker.dispose();
    });
  });

  testWidgets('worker params skip depth sort when depth-cueing is off',
      (tester) async {
    await tester.pumpWidget(const SizedBox());
    final context = tester.element(find.byType(SizedBox));
    final coordinator = BlobParticleCoordinator()..generateBuffers(10);

    ProjectParamsFlat build(BlobController c) => coordinator.buildWorkerParams(
          controller: c,
          touchManager: BlobTouchManager(),
          cachedSize: const Size(100, 100),
          time: 0.0,
          context: context,
        );

    expect(build(BlobController(enableDepthCueing: false)).enableDepthSort,
        isFalse);
    expect(build(BlobController()).enableDepthSort, isTrue);
    coordinator.dispose();
  });

  group('BlobFlutter', () {
    testWidgets('swapping to an owned controller keeps customNoise',
        (tester) async {
      final external = BlobController();
      await tester.pumpWidget(_host(BlobFlutter(
        controller: external,
        silentErrorLogging: true,
      )));
      await tester.pumpWidget(_host(const BlobFlutter(
        noiseType: BlobNoiseType.custom,
        customNoise: _customNoise,
      )));

      final BlobController owned = _state(tester).controller;
      expect(owned, isNot(same(external)));
      expect(owned.customNoise, same(_customNoise));
      expect(owned.noiseType, BlobNoiseType.custom);
      external.dispose();
    });

    testWidgets('maxFps throttles computed frames', (tester) async {
      await tester.pumpWidget(_host(const BlobFlutter(
        noiseType: BlobNoiseType.custom,
        customNoise: _customNoise,
        maxFps: 30,
      )));
      await tester.pump();
      final state = _state(tester);
      final painter = _painter(tester);

      final rendered = <int>[];
      for (final ms in [0, 16, 33, 50, 66, 83, 100]) {
        final before = painter.generation;
        state.onTickForTesting(Duration(milliseconds: ms));
        if (painter.generation != before) rendered.add(ms);
      }
      // 60 Hz vsync throttled to 30 fps: every second vsync.
      expect(rendered, [0, 33, 66, 100]);
    });

    testWidgets('without maxFps every vsync is computed', (tester) async {
      await tester.pumpWidget(_host(const BlobFlutter(
        noiseType: BlobNoiseType.custom,
        customNoise: _customNoise,
      )));
      await tester.pump();
      final state = _state(tester);
      final painter = _painter(tester);

      final start = painter.generation;
      for (final ms in [0, 16, 33, 50]) {
        state.onTickForTesting(Duration(milliseconds: ms));
      }
      expect(painter.generation - start, 4);
    });

    testWidgets('maxFps from widget reaches owned controller and updates',
        (tester) async {
      await tester.pumpWidget(_host(const BlobFlutter(maxFps: 24)));
      expect((_state(tester).controller as BlobController).maxFps, 24);
      await tester.pumpWidget(_host(const BlobFlutter(maxFps: 60)));
      expect((_state(tester).controller as BlobController).maxFps, 60);
    });

    testWidgets('maxFps is reported as conflicting with a controller',
        (tester) async {
      final controller = BlobController();
      final errors = <Object>[];
      await tester.pumpWidget(_host(BlobFlutter(
        controller: controller,
        maxFps: 30,
        onError: (e, _) => errors.add(e),
      )));
      expect(
          BlobFlutter.findConflictingParameters(
              BlobFlutter(controller: controller, maxFps: 30)),
          contains('maxFps'));
      expect(errors, isNotEmpty);
      controller.dispose();
    });

    testWidgets('stops ticking when idle and wakes on controller change',
        (tester) async {
      await tester.pumpWidget(_host(const BlobFlutter(
        autoPlay: true,
        speed: 0.0,
        particleCount: 300,
      )));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));

      final state = _state(tester);
      expect(state.isIdle, isTrue);
      expect(state.isTickerActive, isFalse);

      (state.controller as BlobController).setBlobiness(2.0);
      expect(state.isIdle, isFalse);
      expect(state.isTickerActive, isTrue);

      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      expect(state.isIdle, isTrue);
    });

    testWidgets('pointer down wakes an idle blob until released',
        (tester) async {
      await tester.pumpWidget(_host(const BlobFlutter(
        autoPlay: true,
        speed: 0.0,
        particleCount: 300,
      )));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      final state = _state(tester);
      expect(state.isIdle, isTrue);

      final gesture =
          await tester.startGesture(tester.getCenter(find.byType(BlobFlutter)));
      await tester.pump(const Duration(milliseconds: 16));
      expect(state.isIdle, isFalse);
      expect(state.isTickerActive, isTrue);

      await gesture.up();
      for (int i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(state.isIdle, isTrue);
      expect(state.isTickerActive, isFalse);
    });

    testWidgets('autoPauseWhenIdle: false keeps ticking', (tester) async {
      await tester.pumpWidget(_host(const BlobFlutter(
        autoPlay: true,
        speed: 0.0,
        particleCount: 300,
        autoPauseWhenIdle: false,
      )));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));

      final state = _state(tester);
      expect(state.isIdle, isFalse);
      expect(state.isTickerActive, isTrue);
    });

    testWidgets('moving blobs never go idle', (tester) async {
      await tester.pumpWidget(_host(const BlobFlutter(
        autoPlay: true,
        particleCount: 300,
      )));
      for (int i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final state = _state(tester);
      expect(state.isIdle, isFalse);
      expect(state.isTickerActive, isTrue);
    });

    testWidgets('keeps a single painter instance across frames',
        (tester) async {
      await tester.pumpWidget(_host(const BlobFlutter(
        autoPlay: true,
        noiseType: BlobNoiseType.custom,
        customNoise: _customNoise,
        particleCount: 300,
      )));
      await tester.pump();
      final first = _painter(tester);
      final firstGeneration = first.generation;

      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));

      expect(_painter(tester), same(first));
      expect(first.generation, greaterThan(firstGeneration));
    });

    testWidgets('depth-cueing is disabled on the painter without depth sort',
        (tester) async {
      await tester.pumpWidget(_host(const BlobFlutter(
        enableDepthSort: false,
        enableDepthCueing: true,
      )));
      await tester.pump();
      expect(_painter(tester).enableDepthCueing, isFalse);
    });
  });

  testWidgets('offscreen detection follows outer scrollables when nested',
      (tester) async {
    final outer = ScrollController();
    final manager = BlobVisibilityManager(onStateChanged: () {});

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        // Non-lazy outer scroll keeps the inner element mounted while offscreen.
        body: SingleChildScrollView(
          controller: outer,
          child: Column(children: [
            SizedBox(
              height: 100,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  Builder(builder: (context) {
                    manager.updateDependencies(
                      context: context,
                      autoPauseOffscreen: true,
                    );
                    return const SizedBox(width: 100, height: 100);
                  }),
                ],
              ),
            ),
            const SizedBox(height: 3000),
          ]),
        ),
      ),
    ));
    await tester.pump();
    expect(manager.isOffscreen, isFalse);

    outer.jumpTo(1500);
    await tester.pump();
    expect(manager.isOffscreen, isTrue);

    outer.jumpTo(0);
    await tester.pump();
    expect(manager.isOffscreen, isFalse);

    manager.dispose();
    outer.dispose();
  });
}
