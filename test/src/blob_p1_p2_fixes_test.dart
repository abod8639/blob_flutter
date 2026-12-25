import 'dart:async';
import 'dart:typed_data';

import 'package:blob_flutter/blob_flutter.dart';
import 'package:blob_flutter/src/interaction/blob_input_listener.dart';
import 'package:blob_flutter/src/interaction/blob_touch_manager.dart';
import 'package:blob_flutter/src/interaction/blob_visibility_manager.dart';
import 'package:blob_flutter/src/rendering/blob_painter.dart';
import 'package:blob_flutter/src/rendering/blob_particle_coordinator.dart';
import 'package:blob_flutter/src/rendering/blob_shader_coordinator.dart';
import 'package:blob_flutter/src/workers/blob_compute_params.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _DelayedWorker extends BlobWorker {
  final Completer<Float32List?> pending = Completer<Float32List?>();

  @override
  Future<void> init(
    Float32List baseSphere,
    int count, {
    int initialTopologyIndex = 0,
    void Function(BlobWorkerException error)? onError,
  }) async {}

  @override
  Future<Float32List?> compute(ProjectParamsFlat params,
          [Float32List? recycleBuffer]) =>
      pending.future;

  @override
  void dispose() {}
}

void main() {
  group('P1/P2 Regression Tests', () {
    test('#5 native worker clamps out-of-range noiseTypeIndex without hanging',
        () async {
      final worker = BlobWorker();
      final sphere = BlobMath.generateFibonacciSphere(16);
      await worker.init(sphere, 16);

      final res = await worker.compute(ProjectParamsFlat(
        count: 16,
        radius: 100.0,
        blobiness: 1.0,
        dispersion: 0.0,
        rotationX: 0.0,
        rotationY: 0.0,
        time: 0.5,
        viewportWidth: 200.0,
        viewportHeight: 200.0,
        encodedTouches: Float32List(0),
        autoRotationSpeed: 0.5,
        noiseFrequency: 1.0,
        viewDistance: 2.0,
        noiseTypeIndex: 999,
      ));

      expect(res, isNotNull);
      expect(res!.length, 32);
      worker.dispose();
    });

    test('#6 shader coordinator ignores load completion after dispose',
        () async {
      final coordinator = BlobShaderCoordinator();
      bool loadedCalled = false;
      coordinator.dispose();

      await coordinator.loadShader(
        silent: true,
        overrideAssetPath: 'does/not/exist.frag',
        onError: (_) {},
        onShaderLoaded: () => loadedCalled = true,
      );
      expect(loadedCalled, isFalse);
      expect(coordinator.shader, isNull);
    });

    test('#7 overshooting lerp curves never trigger assertions', () {
      const a = BlobStyle(
        shape: BlobShape(
          size: BlobSize.fixed(100),
          particleSize: 1.0,
          depthCueing: 0.0,
          cameraDistance: 1.0,
          noiseFrequency: 0.0,
        ),
        motion: BlobMotion(speed: 0.0, intensity: 0.0, inertia: 0.0),
        colors:
            BlobColors(flow: 0.0, shimmer: 0.0, opacity: 0.0, rimLight: 0.0),
        interaction: BlobInteraction(minScale: 0.1, maxScale: 2.0),
      );
      const b = BlobStyle(
        shape: BlobShape(
          size: BlobSize.fixed(200),
          particleSize: 5.0,
          depthCueing: 1.0,
          cameraDistance: 3.0,
          noiseFrequency: 10.0,
        ),
        motion: BlobMotion(speed: 2.0, intensity: 2.0, inertia: 0.99),
        colors:
            BlobColors(flow: 5.0, shimmer: 5.0, opacity: 1.0, rimLight: 2.0),
        interaction: BlobInteraction(minScale: 0.5, maxScale: 10.0),
      );

      expect(() => BlobStyle.lerp(a, b, -0.4), returnsNormally);
      expect(() => BlobStyle.lerp(a, b, 1.4), returnsNormally);
    });

    testWidgets(
        '#8 autoFit on 1x1 container does not loop or mutate shared controller',
        (tester) async {
      final external = BlobController(
        style: const BlobStyle(shape: BlobShape.fill(fitFactor: 0.85)),
      );
      int notifies = 0;
      external.addListener(() => notifies++);

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 1,
              height: 1,
              child: BlobFlutter.controlled(
                controller: external,
                playback: const BlobPlayback(autoPlay: false),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(notifies, 0);
      expect(external.radius, 150.0);
      external.dispose();
    });

    testWidgets('#9 stale worker result cannot overwrite renderStaticFrame',
        (tester) async {
      await tester.pumpWidget(const SizedBox());
      final context = tester.element(find.byType(SizedBox));

      final delayed = _DelayedWorker();
      final coordinator = BlobParticleCoordinator();
      coordinator.generateBuffers(16);
      coordinator.startWorker(
        particleCount: 16,
        workerFactory: () => delayed,
        onError: (_, __, {required isAsync}) {},
        onWorkerReady: () {},
      );
      await tester.pump();

      final controller = BlobController(
        style: const BlobStyle(shape: BlobShape(particleCount: 16)),
      );
      final touch = BlobTouchManager();

      coordinator.processTick(
        controller: controller,
        touchManager: touch,
        cachedSize: const Size(200, 200),
        time: 0.0,
        context: context,
        isStillMounted: true,
        onFrameUpdated: () {},
      );

      // Pause/static render runs while worker is still computing.
      coordinator.renderStaticFrame(
        controller: controller,
        touchManager: touch,
        cachedSize: const Size(200, 200),
        time: 1.0,
        context: context,
        onFrameUpdated: () {},
      );
      final staticSnapshot = Float32List.fromList(coordinator.projectedPoints);

      // Stale worker completes with sentinel values.
      final stale = Float32List(32)..fillRange(0, 32, -999.0);
      delayed.pending.complete(stale);
      await tester.pump();

      expect(coordinator.projectedPoints, staticSnapshot);
      coordinator.dispose();
      controller.dispose();
    });

    test(
        '#11 equality and hashCode contracts hold for Colors, Interaction, Playback',
        () {
      const solidA = BlobColors.solid(Color(0xFFFF0000));
      const solidB = BlobColors(
        gradient: LinearGradient(
          colors: [Color(0xFFFF0000), Color(0xFFFF0000)],
        ),
        flow: 0.0,
        shimmer: 0.0,
      );
      expect(solidA, equals(solidB));
      expect(solidA.hashCode, equals(solidB.hashCode));

      const iA =
          BlobInteraction(gestures: {BlobGesture.rotate, BlobGesture.zoom});
      const iB =
          BlobInteraction(gestures: {BlobGesture.zoom, BlobGesture.rotate});
      expect(iA, equals(iB));
      expect(iA.hashCode, equals(iB.hashCode));

      const pA = BlobPlayback(
          pauseWhen: {BlobPauseReason.idle, BlobPauseReason.offscreen});
      const pB = BlobPlayback(
          pauseWhen: {BlobPauseReason.offscreen, BlobPauseReason.idle});
      expect(pA, equals(pB));
      expect(pA.hashCode, equals(pB.hashCode));
    });

    testWidgets('#12 BlobVisibilityManager detects Offstage / IndexedStack',
        (tester) async {
      final manager = BlobVisibilityManager(onStateChanged: () {});
      late BuildContext childContext;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Offstage(
            offstage: true,
            child: Builder(builder: (ctx) {
              childContext = ctx;
              return const SizedBox(width: 50, height: 50);
            }),
          ),
        ),
      );
      expect(manager.isRenderObjectVisible(childContext), isFalse);
      manager.dispose();
    });

    test('#13 resetRotation restores style initialRotation', () {
      final controller = BlobController(
        style: const BlobStyle(
          shape: BlobShape(initialRotation: BlobRotation(x: 0.4, y: -0.6)),
          interaction: BlobInteraction(gestures: {BlobGesture.rotate}),
        ),
      );
      controller.addRotationImpulse(const Offset(50, 30));
      controller.resetRotation();
      expect(controller.rotationX, closeTo(0.4, 1e-9));
      expect(controller.rotationY, closeTo(-0.6, 1e-9));
      controller.dispose();
    });

    testWidgets(
        '#13 BlobInputListener hover exit preserves programmatic dispersion',
        (tester) async {
      final controller = BlobController(
        style: const BlobStyle(
          interaction: BlobInteraction(gestures: {BlobGesture.hover}),
        ),
      );
      controller.setDispersion(1.5);

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: BlobInputListener(
              controller: controller,
              hover: false,
              onTouchesChanged: (_) {},
              child: const SizedBox(width: 200, height: 200),
            ),
          ),
        ),
      );

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: const Offset(50, 50));
      await gesture.moveTo(const Offset(300, 300));
      await tester.pump();

      expect(controller.dispersion, 1.5);
      controller.dispose();
    });

    test(
        '#14 BlobAudioSmoother supports deterministic timestamps and single notify',
        () {
      final smoother = BlobAudioSmoother(
        attack: 0.5,
        release: 0.1,
        autoPulse: true,
        beatThreshold: 0.2,
      );
      final controller = BlobController();
      int notifications = 0;
      controller.addListener(() => notifications++);

      smoother.update(controller, bass: 1.5, timestamp: 0.0);
      expect(notifications, 1);

      final smoother120 =
          BlobAudioSmoother(attack: 0.5, release: 0.1, autoPulse: false);
      final smoother60 =
          BlobAudioSmoother(attack: 0.5, release: 0.1, autoPulse: false);
      final c1 = BlobController();
      final c2 = BlobController();

      // 2 ticks at 120Hz ~= 1 tick at 60Hz after initial sample.
      smoother60.update(c1, bass: 0.0, timestamp: 0.0);
      smoother60.update(c1, bass: 1.0, timestamp: 1 / 60);

      smoother120.update(c2, bass: 0.0, timestamp: 0.0);
      smoother120.update(c2, bass: 1.0, timestamp: 1 / 120);
      smoother120.update(c2, bass: 1.0, timestamp: 2 / 120);

      expect(smoother120.bass, closeTo(smoother60.bass, 1e-6));

      controller.dispose();
      c1.dispose();
      c2.dispose();
    });

    test('#18 copyWith supports exiting rainbow and clearing nullable fields',
        () {
      const rainbow = BlobColors.rainbow();
      final exited = rainbow.copyWith(isRainbow: false);
      expect(exited.isRainbow, isFalse);

      final clearedPerf = BlobPerformance.battery.copyWith(
        maxFrameRate: null,
        web: null,
      );
      expect(clearedPerf.maxFrameRate, isNull);
      expect(clearedPerf.web, isNull);

      final clearedPlayback = BlobPlayback(
        autoPlay: false,
        routeObserver: RouteObserver<ModalRoute<dynamic>>(),
      ).copyWith(autoPlay: null, routeObserver: null);
      expect(clearedPlayback.autoPlay, isNull);
      expect(clearedPlayback.routeObserver, isNull);
    });

    test(
        '#20 findConflictingParameters reports interactive and hitTestBehavior',
        () {
      final controller = BlobController();
      // ignore: deprecated_member_use_from_same_package
      final widget = BlobFlutter(
        controller: controller,
        interactive: false,
        hitTestBehavior: HitTestBehavior.opaque,
      );
      final conflicts = BlobFlutter.findConflictingParameters(widget);
      expect(conflicts, contains('interactive'));
      expect(conflicts, contains('hitTestBehavior'));
      controller.dispose();
    });

    test('#23 depth slices cover all particles with zero drops', () {
      final painter = BlobPainter(
        positions: Float32List(20 * 2),
        generation: 1,
        pointSize: 2.0,
        fallbackGradient: BlobColors.defaultGradient,
        enableDepthCueing: true,
        depthSliceCount: 6,
      );
      final slices = painter.getOrBuildSlices(20, 6);
      int totalPoints = 0;
      for (final s in slices) {
        expect(s.length % 2, 0);
        totalPoints += s.length ~/ 2;
      }
      expect(totalPoints, 20);
    });

    testWidgets('#28 semanticLabel is not swallowed by outer excludeSemantics',
        (tester) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(
            width: 200,
            height: 200,
            child: BlobFlutter(
              semanticLabel: 'My AI Orb',
              playback: BlobPlayback(autoPlay: false),
            ),
          ),
        ),
      );
      expect(find.bySemanticsLabel('My AI Orb'), findsOneWidget);
    });
  });
}
