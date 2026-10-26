// Exercises the deprecated per-property API on purpose to check compatibility.
// ignore_for_file: deprecated_member_use_from_same_package

import 'package:blob_flutter/src/blob_controller.dart';
import 'package:blob_flutter/src/blob_exception.dart';
import 'package:blob_flutter/src/blob_flutter_widget.dart';
import 'package:blob_flutter/src/blob_noise_type.dart';
import 'package:blob_flutter/src/blob_style.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _customNoise(
        double px, double py, double pz, double f, double t, double b) =>
    1.0 + 0.1 * px * t;

const BlobStyle _rich = BlobStyle(
  shape: BlobShape(
    particles: 1200,
    radius: 90.0,
    fitParent: true,
    fitFactor: 0.7,
    pointSize: 3.0,
    noise: BlobNoise.custom(_customNoise),
    frequency: 2.0,
    depth: 0.8,
    cameraDistance: 3.0,
    alignment: Alignment.topLeft,
    offset: Offset(4, -6),
    rotationX: 0.3,
    rotationY: -0.2,
  ),
  motion: BlobMotion(speed: 2.0, intensity: 1.5, spin: 1.0, inertia: 0.8),
  colors: BlobColors(
    gradient: RadialGradient(colors: [Colors.red, Colors.green]),
    flow: 2.0,
    shimmer: 0.5,
    isRainbow: true,
    blendMode: BlendMode.plus,
  ),
  interaction: BlobInteraction(
    rotate: true,
    zoom: true,
    hover: true,
    tilt: true,
    strength: 0.7,
    reach: 0.5,
    minZoom: 0.5,
    maxZoom: 4.0,
  ),
  performance: BlobPerformance(
    maxFps: 24,
    maxParticles: 1000,
    interleave: true,
    depthEffects: false,
    webMaxParticles: 800,
    webInterleave: false,
    adaptive: true,
  ),
);

Widget _host(Widget child) => MaterialApp(
      home: Scaffold(
        body: Center(child: SizedBox(width: 300, height: 300, child: child)),
      ),
    );

dynamic _state(WidgetTester tester) =>
    tester.state(find.byType(BlobFlutter)) as dynamic;

BlobController _ownedController(WidgetTester tester) =>
    _state(tester).controller as BlobController;

void main() {
  group('BlobStyle', () {
    test('value equality, hashCode and copyWith per group', () {
      expect(_rich, _rich.copyWith());
      expect(_rich.hashCode, _rich.copyWith().hashCode);

      final faster = _rich.copyWith(motion: _rich.motion.copyWith(speed: 3.0));
      expect(faster, isNot(_rich));
      expect(faster.motion.speed, 3.0);
      expect(faster.motion.intensity, 1.5);
      expect(faster.shape, same(_rich.shape));
    });

    test('lerp blends continuous values and switches discrete ones halfway',
        () {
      const a = BlobStyle(
        shape: BlobShape(radius: 100, particles: 1000),
        motion: BlobMotion(speed: 0),
        colors: BlobColors(
            gradient: LinearGradient(colors: [Colors.black, Colors.black])),
      );
      const b = BlobStyle(
        shape: BlobShape(radius: 200, particles: 3000, noise: BlobNoise.spiky),
        motion: BlobMotion(speed: 2),
        colors: BlobColors(
            gradient: LinearGradient(colors: [Colors.white, Colors.white])),
        performance: BlobPerformance.battery,
      );

      expect(BlobStyle.lerp(a, b, 0.0), same(a));
      expect(BlobStyle.lerp(a, b, 1.0), same(b));

      final quarter = BlobStyle.lerp(a, b, 0.25);
      expect(quarter.shape.radius, 125);
      expect(quarter.motion.speed, 0.5);
      expect(quarter.shape.particles, 1000);
      expect(quarter.shape.noise, BlobNoise.harmonic);
      expect(quarter.performance, BlobPerformance.balanced);

      final half = BlobStyle.lerp(a, b, 0.5);
      expect(half.shape.particles, 3000);
      expect(half.shape.noise, BlobNoise.spiky);
      expect(half.performance, BlobPerformance.battery);
      expect(half.colors.gradient.colors.first.r, closeTo(0.5, 0.01));
    });

    test('BlobNoise built-ins, custom functions and fromType', () {
      expect(BlobNoise.values, hasLength(8));
      expect(const BlobNoise.custom(_customNoise),
          const BlobNoise.custom(_customNoise));
      expect(const BlobNoise.custom(_customNoise), isNot(BlobNoise.harmonic));
      expect(BlobNoise.fromType(BlobNoiseType.vortex), BlobNoise.vortex);
      expect(BlobNoise.fromType(BlobNoiseType.custom, _customNoise).function,
          same(_customNoise));
      // Custom without a function falls back to the default algorithm.
      expect(BlobNoise.fromType(BlobNoiseType.custom), BlobNoise.harmonic);
    });

    test('BlobColors factories', () {
      final linear = BlobColors.linear([Colors.red, Colors.blue]);
      expect(linear.gradient, isA<LinearGradient>());
      expect(BlobColors.radial([Colors.red, Colors.blue]).gradient,
          isA<RadialGradient>());
      expect(BlobColors.sweep([Colors.red, Colors.blue]).gradient,
          isA<SweepGradient>());
      final solid = BlobColors.solid(Colors.red);
      expect(solid.flow, 0.0);
      expect(solid.gradient.colors, [Colors.red, Colors.red]);
      expect(const BlobColors.rainbow().isRainbow, isTrue);
    });

    test('interaction and performance presets', () {
      expect(BlobInteraction.none.enabled, isFalse);
      expect(BlobInteraction.touch, const BlobInteraction());
      expect(BlobInteraction.full.rotate && BlobInteraction.full.zoom, isTrue);

      expect(BlobPerformance.battery.maxFps, 30);
      expect(BlobPerformance.battery.depthEffects, isFalse);
      expect(BlobPerformance.quality.webMaxParticles, 6000);
      expect(BlobPerformance.auto.adaptive, isTrue);
      expect(BlobStyle.calm.performance.maxFps, 30);
      expect(BlobStyle.neon.colors.blendMode, BlendMode.plus);
      expect(const BlobShape.fill().fitParent, isTrue);
      expect(BlobMotion.still.speed, 0.0);
    });

    test('asserts on invalid values', () {
      expect(() => BlobShape(particles: 0), throwsAssertionError);
      expect(() => BlobShape(depth: 1.5), throwsAssertionError);
      expect(() => BlobMotion(inertia: 2), throwsAssertionError);
      expect(() => BlobPerformance(maxFps: 0), throwsAssertionError);
      expect(
          () => BlobInteraction(minZoom: 2, maxZoom: 1), throwsAssertionError);
    });

    test('BlobFrameStats toString is readable', () {
      const stats = BlobFrameStats(
        fps: 59.84,
        averageComputeTime: Duration(microseconds: 420),
        particleCount: 5000,
        isUsingWorker: true,
        adaptiveLevel: 1,
      );
      expect(stats.toString(), contains('fps: 59.8'));
      expect(stats.toString(), contains('0.42 ms'));
      expect(stats.toString(), contains('adaptive level: 1'));
    });
  });

  group('BlobController style API', () {
    test('round-trips every field of a style', () {
      final blob = BlobController(style: _rich, isPaused: true);
      expect(blob.style, _rich);
      expect(blob.isPaused, isTrue);
      blob.dispose();
    });

    test('plain constructor keeps the legacy defaults', () {
      final blob = BlobController();
      expect(blob.style,
          const BlobStyle(interaction: BlobInteraction(zoom: true)));
      expect(blob.gradient, isNull);
      blob.dispose();

      final styled = BlobController(style: const BlobStyle());
      expect(styled.style, const BlobStyle());
      styled.dispose();
    });

    test('deprecated constructor parameters override the style', () {
      final blob = BlobController(style: BlobStyle.calm, radius: 90.0);
      expect(blob.radius, 90.0);
      expect(blob.speed, BlobStyle.calm.motion.speed);
      blob.dispose();
    });

    test('group setters replace one group and notify once', () {
      final blob = BlobController(style: const BlobStyle());
      int notifications = 0;
      blob.addListener(() => notifications++);

      blob.motion = blob.motion.copyWith(speed: 2.0);
      expect(notifications, 1);
      expect(blob.speed, 2.0);
      expect(blob.style.motion.speed, 2.0);

      blob.colors = BlobColors.linear([Colors.red, Colors.blue]);
      blob.interaction = BlobInteraction.full;
      blob.performance = BlobPerformance.battery;
      blob.shape = blob.shape.copyWith(particles: 1234);
      expect(notifications, 5);
      expect(blob.dragRotation, isTrue);
      expect(blob.maxFps, 30);
      expect(blob.particleCount, 1234);

      blob.motion = blob.motion;
      expect(notifications, 5);
      blob.dispose();
    });

    test('update batches several group changes', () {
      final blob = BlobController(style: const BlobStyle());
      int notifications = 0;
      blob.addListener(() => notifications++);
      blob.update((b) {
        b.motion = b.motion.copyWith(speed: 2.0);
        b.colors = const BlobColors.rainbow();
        b.zoomTo(2.0);
      });
      expect(notifications, 1);
      expect(blob.isRainbowMode, isTrue);
      expect(blob.scale, 2.0);
      blob.dispose();
    });

    test('depth and flow keep their strength while switched off', () {
      final blob = BlobController(style: const BlobStyle());
      blob.shape = blob.shape.copyWith(depth: 0.7);
      blob.shape = blob.shape.copyWith(depth: 0.0);
      expect(blob.enableDepthCueing, isFalse);
      expect(blob.depthCueingFactor, 0.7);

      blob.colors = blob.colors.copyWith(flow: 2.5);
      blob.colors = blob.colors.copyWith(flow: 0.0);
      expect(blob.isColorAnimated, isFalse);
      expect(blob.colorAnimationSpeed, 2.5);
      blob.dispose();
    });

    test('custom noise function survives switching to a built-in', () {
      final blob = BlobController(
        style: const BlobStyle(
            shape: BlobShape(noise: BlobNoise.custom(_customNoise))),
      );
      blob.shape = blob.shape.copyWith(noise: BlobNoise.spiky);
      expect(blob.noiseType, BlobNoiseType.spiky);
      expect(blob.customNoise, same(_customNoise));
      blob.dispose();
    });

    test('performance.maxParticles caps the simulated particles', () {
      final blob = BlobController(
        style: const BlobStyle(
          shape: BlobShape(particles: 5000),
          performance: BlobPerformance(maxParticles: 1500),
        ),
      );
      expect(blob.particleCount, 5000);
      expect(blob.effectiveParticleCount, 1500);
      blob.dispose();
    });

    test('zoomTo clamps to the interaction zoom limits', () {
      final blob = BlobController(
        style: const BlobStyle(
            interaction: BlobInteraction(minZoom: 0.5, maxZoom: 2.0)),
      );
      blob.zoomTo(5.0);
      expect(blob.scale, 2.0);
      blob.zoomIn(-10);
      expect(blob.scale, 0.5);
      blob.setScale(1.5); // deprecated alias still works
      expect(blob.scale, 1.5);
      blob.dispose();
    });
  });

  group('BlobController.animateTo', () {
    testWidgets('interpolates over time and completes', (tester) async {
      final blob = BlobController(style: const BlobStyle());
      final target = blob.style.copyWith(
        shape: blob.shape.copyWith(radius: 250.0, noise: BlobNoise.spiky),
      );
      bool done = false;
      blob
          .animateTo(
            target,
            duration: const Duration(milliseconds: 100),
            curve: Curves.linear,
          )
          .then((_) => done = true);
      expect(blob.isAnimating, isTrue);

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 25));
      expect(blob.radius, closeTo(175.0, 1e-6));
      expect(blob.noiseType, BlobNoiseType.harmonic);

      await tester.pump(const Duration(milliseconds: 50));
      expect(blob.noiseType, BlobNoiseType.spiky);

      await tester.pump(const Duration(milliseconds: 50));
      expect(blob.style, target);
      expect(blob.isAnimating, isFalse);
      expect(done, isTrue);
      blob.dispose();
    });

    testWidgets('is interrupted by a new animation or a direct change',
        (tester) async {
      final blob = BlobController(style: const BlobStyle());
      bool firstDone = false;
      blob.animateTo(BlobStyle.neon).then((_) => firstDone = true);
      await tester.pump();

      blob.animateTo(BlobStyle.ocean);
      await tester.pump();
      expect(firstDone, isTrue);

      blob.motion = const BlobMotion(speed: 0.1);
      expect(blob.isAnimating, isFalse);
      await tester.pump(const Duration(seconds: 1));
      expect(blob.speed, 0.1);
      blob.dispose();
    });

    testWidgets('zero duration applies immediately; dispose completes',
        (tester) async {
      final blob = BlobController();
      await blob.animateTo(BlobStyle.calm, duration: Duration.zero);
      expect(blob.style, BlobStyle.calm);

      bool done = false;
      blob.animateTo(BlobStyle.neon).then((_) => done = true);
      await tester.pump();
      blob.dispose();
      await tester.pump();
      expect(done, isTrue);
    });
  });

  group('BlobFlutter style parameter', () {
    testWidgets('configures the owned controller', (tester) async {
      await tester.pumpWidget(_host(const BlobFlutter(
        style: BlobStyle(
          shape: BlobShape(radius: 120.0, noise: BlobNoise.vortex),
        ),
      )));
      final blob = _ownedController(tester);
      expect(blob.radius, 120.0);
      expect(blob.noiseType, BlobNoiseType.vortex);
      expect(blob.pinchToScale, isFalse);
    });

    testWidgets('deprecated parameters override style fields', (tester) async {
      const widget = BlobFlutter(
        style: BlobStyle(
          shape: BlobShape(radius: 120.0),
          motion: BlobMotion(speed: 2.0),
        ),
        radius: 90.0,
      );
      await tester.pumpWidget(_host(widget));
      expect(_ownedController(tester).radius, 90.0);
      expect(_ownedController(tester).speed, 2.0);
      expect(widget.effectiveStyle.shape.radius, 90.0);
      expect(widget.radius, 90.0);
    });

    testWidgets('updates apply only changed fields', (tester) async {
      const base = BlobStyle(shape: BlobShape(radius: 120.0));
      await tester.pumpWidget(_host(const BlobFlutter(style: base)));
      final blob = _ownedController(tester);
      blob.shape = blob.shape.copyWith(rotationX: 1.0);

      await tester.pumpWidget(_host(BlobFlutter(
        style: base.copyWith(motion: const BlobMotion(speed: 2.0)),
      )));
      expect(_ownedController(tester), same(blob));
      expect(blob.speed, 2.0);
      expect(blob.radius, 120.0);
      expect(blob.rotationX, 1.0);
    });

    testWidgets('style with an external controller is a conflict',
        (tester) async {
      final blob = BlobController();
      final errors = <BlobFlutterException>[];
      await tester.pumpWidget(_host(BlobFlutter(
        controller: blob,
        style: BlobStyle.neon,
        onError: (e, _) => errors.add(e),
      )));
      expect(errors.single, isA<BlobControllerConflictException>());
      expect(errors.single.message, contains('style'));
      expect(blob.blendMode, BlendMode.srcOver);
      blob.dispose();
    });

    testWidgets('BlobInteraction.none lets touches pass through',
        (tester) async {
      int taps = 0;
      final blob = BlobController(style: const BlobStyle());
      await tester.pumpWidget(MaterialApp(
        home: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => taps++,
              ),
            ),
            Positioned.fill(
              child: BlobFlutter(
                controller: blob,
                hitTestBehavior: HitTestBehavior.opaque,
              ),
            ),
          ],
        ),
      ));

      await tester.tapAt(const Offset(400, 300));
      expect(taps, 0);

      blob.interaction = BlobInteraction.none;
      await tester.pump();
      await tester.tapAt(const Offset(400, 300));
      expect(taps, 1);
      blob.dispose();
    });
  });

  testWidgets('onStats reports frame rate and compute time', (tester) async {
    final reports = <BlobFrameStats>[];
    await tester.pumpWidget(_host(BlobFlutter(
      autoPlay: true,
      style: const BlobStyle(
        shape: BlobShape(particles: 300, noise: BlobNoise.custom(_customNoise)),
      ),
      onStats: reports.add,
    )));
    for (int i = 0; i < 140; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    expect(reports, hasLength(2));
    expect(reports.first.fps, closeTo(62.5, 2.0));
    expect(reports.first.particleCount, 300);
    expect(reports.first.isUsingWorker, isFalse);
    expect(reports.first.averageComputeTime, greaterThan(Duration.zero));
  });

  group('adaptive performance', () {
    Future<dynamic> run(WidgetTester tester, BlobPerformance performance,
        List<BlobFrameStats> reports) async {
      await tester.pumpWidget(_host(BlobFlutter(
        autoPlay: true,
        style: BlobStyle(
          shape: const BlobShape(
              particles: 300, noise: BlobNoise.custom(_customNoise)),
          performance: performance,
        ),
        onStats: reports.add,
      )));
      return _state(tester);
    }

    testWidgets('steps down when frames exceed the budget', (tester) async {
      final previous = BlobFlutter.debugAdaptiveComputeBudget;
      BlobFlutter.debugAdaptiveComputeBudget = Duration.zero;
      addTearDown(() => BlobFlutter.debugAdaptiveComputeBudget = previous);

      final reports = <BlobFrameStats>[];
      final state = await run(tester, BlobPerformance.auto, reports);
      for (int i = 0; i < 200; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(state.adaptiveLevel, 1);

      for (int i = 0; i < 200; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(state.adaptiveLevel, 2);
      // Level 2 caps rendering at 30 fps.
      expect(reports.last.adaptiveLevel, 2);
      expect(reports.last.fps, closeTo(31.25, 2.0));

      // Leaving adaptive mode restores full quality.
      (state.controller as BlobController).performance =
          BlobPerformance.balanced;
      expect(state.adaptiveLevel, 0);
    });

    testWidgets('does nothing unless adaptive', (tester) async {
      final previous = BlobFlutter.debugAdaptiveComputeBudget;
      BlobFlutter.debugAdaptiveComputeBudget = Duration.zero;
      addTearDown(() => BlobFlutter.debugAdaptiveComputeBudget = previous);

      final reports = <BlobFrameStats>[];
      final state = await run(tester, BlobPerformance.balanced, reports);
      for (int i = 0; i < 300; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(state.adaptiveLevel, 0);
    });
  });
}
