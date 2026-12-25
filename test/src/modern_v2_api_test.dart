// ignore: deprecated_member_use
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:blob_flutter/blob_flutter.dart';
import 'package:blob_flutter/extensions.dart';

void main() {
  group('Modern v2.0 API - BlobSize', () {
    test('BlobSize.fixed resolves to fixed radius regardless of parent size',
        () {
      const size = BlobSize.fixed(120.0);
      expect(size.resolve(const Size(200, 400)), 120.0);
      expect(size.resolve(const Size(800, 600)), 120.0);
      expect(size.toString(), 'BlobSize.fixed(120.0)');
      expect(size, equals(const BlobSize.fixed(120.0)));
      expect(size.hashCode, equals(const BlobSize.fixed(120.0).hashCode));
      expect(size, isNot(equals(const BlobSize.fixed(100.0))));
    });

    test('BlobSize.fit resolves dynamically based on parent min dimension', () {
      const size = BlobSize.fit(factor: 0.8);
      // min(200, 400) / 2 = 100 * 0.8 = 80.0
      expect(size.resolve(const Size(200, 400)), closeTo(80.0, 0.001));
      // min(600, 300) / 2 = 150 * 0.8 = 120.0
      expect(size.resolve(const Size(600, 300)), closeTo(120.0, 0.001));
      expect(size.toString(), 'BlobSize.fit(factor: 0.8)');
      expect(size, equals(const BlobSize.fit(factor: 0.8)));
      expect(size.hashCode, equals(const BlobSize.fit(factor: 0.8).hashCode));
    });
  });

  group('Modern v2.0 API - BlobRotation', () {
    test('initializes and lerps smoothly', () {
      const rotA = BlobRotation(x: 0.2, y: 0.4);
      const rotB = BlobRotation(x: 1.0, y: 1.2);
      expect(BlobRotation.zero, const BlobRotation(x: 0.0, y: 0.0));
      expect(rotA.toString(), 'BlobRotation(x: 0.2, y: 0.4)');
      expect(rotA, equals(const BlobRotation(x: 0.2, y: 0.4)));

      final mid = BlobRotation.lerp(rotA, rotB, 0.5);
      expect(mid.x, closeTo(0.6, 0.001));
      expect(mid.y, closeTo(0.8, 0.001));

      expect(BlobRotation.lerp(rotA, rotB, 0.0), rotA);
      expect(BlobRotation.lerp(rotA, rotB, 1.0), rotB);
    });
  });

  group('Modern v2.0 API - BlobPlayback', () {
    test('defaults and presets', () {
      const pb = BlobPlayback();
      expect(pb.pauseWhen, contains(BlobPauseReason.offscreen));
      expect(pb.pauseWhen, contains(BlobPauseReason.appInBackground));
      expect(pb.pauseWhen, contains(BlobPauseReason.routeCovered));
      expect(pb.pauseWhen, contains(BlobPauseReason.idle));
      expect(pb.respectReducedMotion, isTrue);

      const continuous = BlobPlayback.continuous;
      expect(continuous.pauseWhen, isEmpty);
      expect(continuous.respectReducedMotion, isFalse);

      final copy = pb.copyWith(
        pauseWhen: {BlobPauseReason.offscreen},
        respectReducedMotion: false,
      );
      expect(copy.pauseWhen, {BlobPauseReason.offscreen});
      expect(copy.respectReducedMotion, isFalse);
    });
  });

  group('Modern v2.0 API - BlobController', () {
    test('play, pause, toggle and isPlaying properties', () {
      final controller = BlobController();
      expect(controller.isPlaying, isTrue);

      controller.pause();
      expect(controller.isPlaying, isFalse);

      controller.play();
      expect(controller.isPlaying, isTrue);

      controller.toggle();
      expect(controller.isPlaying, isFalse);

      controller.toggle();
      expect(controller.isPlaying, isTrue);

      controller.resetView();
      expect(controller.scale, 1.0);
      expect(controller.rotationX, 0.0);
      expect(controller.rotationY, 0.0);
      expect(controller.centerOffset, Offset.zero);

      controller.dispose();
    });

    test('stats ValueListenable notifies on updateStats', () {
      final controller = BlobController();
      expect(controller.stats.value, equals(BlobStats.empty));

      const newStats = BlobStats(
        fps: 59.8,
        averageComputeTime: Duration(milliseconds: 16),
        particleCount: 4200,
        isUsingWorker: true,
        adaptiveLevel: 0,
      );

      bool notified = false;
      controller.stats.addListener(() {
        notified = true;
      });

      controller.updateStats(newStats);
      expect(notified, isTrue);
      expect(controller.stats.value, equals(newStats));
      expect(controller.stats.value.fps, closeTo(59.8, 0.01));

      controller.dispose();
    });
  });

  group('Modern v2.0 API - BlobFlutter.controlled', () {
    testWidgets('renders properly with clean canonical controlled setup',
        (tester) async {
      final routeObserver = RouteObserver<ModalRoute<void>>();
      final controller = BlobController(
        style: const BlobStyle(
          colors: BlobColors(
            gradient:
                RadialGradient(colors: [Colors.red, Colors.green, Colors.blue]),
            flow: 0.1,
            shimmer: 0.1,
            blendMode: BlendMode.color,
          ),
          interaction: BlobInteraction.touch,
          motion: BlobMotion(speed: 1, intensity: 1, spin: 0.5, inertia: 0.92),
        ),
      );

      void handleStats(BlobStats stats) {}
      void handleError(BlobFlutterException error, StackTrace stack) {}

      await tester.pumpWidget(
        MaterialApp(
          navigatorObservers: [routeObserver],
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 300,
                height: 300,
                child: BlobFlutter.controlled(
                  controller: controller,
                  playback: BlobPlayback(routeObserver: routeObserver),
                  onStats: handleStats,
                  onError: handleError,
                  errorBuilder: BlobErrorView.builder,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(BlobFlutter), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);

      controller.dispose();
    });
  });

  group('Modern v2.0 API - BlobErrorView and callbacks', () {
    testWidgets('BlobErrorView renders error message', (tester) async {
      const error = BlobFlutterException(
        message: 'Test rendering pipeline failure',
        details: 'Shader uniform buffer overflow',
      );
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: BlobErrorView(error: error),
          ),
        ),
      );

      expect(find.text('Blob Rendering Error'), findsOneWidget);
      expect(find.textContaining('Shader uniform buffer overflow'),
          findsOneWidget);
    });

    testWidgets('BlobErrorView.builder tear-off builds widget', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => BlobErrorView.builder(
                context,
                const BlobFlutterException(
                  message: 'Shader error',
                  details: 'Compilation failed',
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Blob Rendering Error'), findsOneWidget);
      expect(find.textContaining('Compilation failed'), findsOneWidget);
    });

    testWidgets('BlobErrorView.hidden renders an empty box', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => BlobErrorView.hidden(
                context,
                Exception('Ignored error'),
              ),
            ),
          ),
        ),
      );

      expect(find.byType(SizedBox), findsWidgets);
      expect(find.text('Blob Rendering Error'), findsNothing);
    });

    test('BlobErrorHandler.ignore suppresses errors without throwing', () {
      expect(
        () => BlobErrorHandler.ignore(Exception('test'), StackTrace.empty),
        returnsNormally,
      );
    });
  });

  group('Modern v2.0 API - BlobPerformance and BlobColors presets', () {
    test('BlobPerformance presets and getters', () {
      expect(BlobPerformance.high.temporalInterleaving, isFalse);
      expect(BlobPerformance.high.allowDepthCueing, isTrue);
      expect(BlobPerformance.high.maxFrameRate, isNull);
      expect(BlobPerformance.high.depthSliceCount, 12);
      expect(BlobPerformance.high.glowPasses, 2);
      expect(BlobPerformance.high.lightingQuality, 2);

      expect(BlobPerformance.low.temporalInterleaving, isTrue);
      expect(BlobPerformance.low.allowDepthCueing, isTrue);
      expect(BlobPerformance.low.maxFrameRate, 60);
      expect(BlobPerformance.low.depthSliceCount, 4);
      expect(BlobPerformance.low.glowPasses, 1);
      expect(BlobPerformance.low.lightingQuality, 1);

      expect(BlobPerformance.battery.temporalInterleaving, isTrue);
      expect(BlobPerformance.battery.allowDepthCueing, isFalse);
      expect(BlobPerformance.battery.maxFrameRate, 30);

      expect(BlobPerformance.quality.temporalInterleaving, isFalse);
      expect(BlobPerformance.quality.allowDepthCueing, isTrue);
      expect(BlobPerformance.quality.maxFrameRate, isNull);
      expect(BlobPerformance.quality.web?.temporalInterleaving, isFalse);

      final webPerf = BlobPerformance.web(temporalInterleaving: true);
      expect(webPerf.web?.temporalInterleaving, isTrue);

      const nestedWeb = BlobPerformance(
        maxFrameRate: 60,
        temporalInterleaving: false,
        web: BlobPerformanceOverride(temporalInterleaving: true),
      );
      expect(nestedWeb.web?.temporalInterleaving, isTrue);

      // Verify resolve()
      final resolvedWeb = nestedWeb.resolve(isWeb: true);
      expect(resolvedWeb.temporalInterleaving, isTrue);
      expect(resolvedWeb.maxFrameRate, 60);

      final resolvedNative = nestedWeb.resolve(isWeb: false);
      expect(resolvedNative.temporalInterleaving, isFalse);
      expect(resolvedNative.maxFrameRate, 60);
    });

    test('BlobColors named constructors', () {
      final rainbow = BlobColors.rainbow();
      expect(rainbow.isRainbow, isTrue);
      expect(rainbow.blendMode, BlendMode.srcOver);

      final solid = BlobColors.solid(Colors.cyan);
      expect(solid.gradient.colors, [Colors.cyan, Colors.cyan]);

      final linear = BlobColors.linear([Colors.red, Colors.blue]);
      expect(linear.gradient, isA<LinearGradient>());

      final radial = BlobColors.radial([Colors.green, Colors.yellow]);
      expect(radial.gradient, isA<RadialGradient>());

      final sweep = BlobColors.sweep([Colors.purple, Colors.orange]);
      expect(sweep.gradient, isA<SweepGradient>());
    });

    test('BlobInteraction gestures and presets', () {
      expect(BlobInteraction.none.gestures, isEmpty);
      expect(BlobInteraction.none.sensitivity, 0.0);

      expect(BlobInteraction.touch.gestures, isEmpty);
      expect(BlobInteraction.touch.sensitivity, closeTo(0.4, 0.001));

      expect(BlobInteraction.full.gestures, contains(BlobGesture.rotate));
      expect(BlobInteraction.full.gestures, contains(BlobGesture.zoom));
      expect(BlobInteraction.full.gestures, contains(BlobGesture.hover));
      expect(BlobInteraction.full.gestures, contains(BlobGesture.tilt));
    });
  });

  group('Modern v2.0 API - BlobContextX extension', () {
    testWidgets('BlobContextX provides isBlobReducedMotion', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                final reduced = context.isBlobReducedMotion;
                return Text('Reduced: $reduced');
              },
            ),
          ),
        ),
      );

      expect(find.text('Reduced: false'), findsOneWidget);
    });
  });

  group('Modern v2.0 API - Assertions & Validation', () {
    test('BlobColors asserts flow and shimmer in [0.0, 5.0]', () {
      expect(
        () => BlobColors(flow: -0.1),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => BlobColors(flow: 5.1),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => BlobColors(shimmer: -0.1),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => BlobColors(shimmer: 5.1),
        throwsA(isA<AssertionError>()),
      );
      expect(
        const BlobColors(flow: 0.0, shimmer: 5.0).flow,
        0.0,
      );
    });

    test('BlobMotion asserts inertia in [0.0, 1.0)', () {
      expect(
        () => BlobMotion(inertia: -0.1),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => BlobMotion(inertia: 1.0),
        throwsA(isA<AssertionError>()),
      );
      expect(
        const BlobMotion(inertia: 0.95).inertia,
        0.95,
      );
    });

    test('BlobShape depthCueing', () {
      const shape = BlobShape(depthCueing: 0.6);
      expect(shape.depthCueing, 0.6);
    });

    testWidgets('BlobFlutter asserts when mixing playback and flat parameters',
        (tester) async {
      expect(
        () => BlobFlutter(
          playback: const BlobPlayback(),
          autoPauseOffscreen: false,
        ),
        throwsA(isA<AssertionError>()),
      );

      expect(
        () => BlobFlutter(
          playback: const BlobPlayback(),
          routeObserver: RouteObserver<ModalRoute<void>>(),
        ),
        throwsA(isA<AssertionError>()),
      );

      // Using only playback succeeds
      final widget = BlobFlutter(
        playback: const BlobPlayback(
          pauseWhen: {BlobPauseReason.offscreen},
          respectReducedMotion: false,
        ),
      );
      expect(widget.playback.pauseWhen, {BlobPauseReason.offscreen});
      expect(widget.playback.respectReducedMotion, isFalse);
    });

    test('BlobShape assertions on invalid bounds', () {
      expect(() => BlobShape(particleCount: 0), throwsA(isA<AssertionError>()));
      expect(
          () => BlobShape(particleSize: 0.0), throwsA(isA<AssertionError>()));
      expect(
          () => BlobShape(cameraDistance: 0.0), throwsA(isA<AssertionError>()));
      expect(
          () => BlobShape(depthCueing: -0.1), throwsA(isA<AssertionError>()));
      expect(() => BlobShape(depthCueing: 1.1), throwsA(isA<AssertionError>()));
      expect(
          () => BlobShape.fill(fitFactor: 0.0), throwsA(isA<AssertionError>()));
      expect(
          () => BlobShape.fill(fitFactor: 2.1), throwsA(isA<AssertionError>()));
    });

    test('BlobMotion assertions on invalid bounds', () {
      expect(() => BlobMotion(speed: -0.1), throwsA(isA<AssertionError>()));
      expect(() => BlobMotion(intensity: -0.5), throwsA(isA<AssertionError>()));
    });

    test('BlobPerformance and BlobPerformanceOverride assertions', () {
      expect(() => BlobPerformance(maxFrameRate: 0),
          throwsA(isA<AssertionError>()));
      expect(() => BlobPerformanceOverride(maxFrameRate: -10),
          throwsA(isA<AssertionError>()));
    });
  });

  group('Modern v2.0 API - Equality, HashCode & CopyWith', () {
    test('BlobMotion equality, hashCode and copyWith', () {
      const a = BlobMotion(speed: 1.2, intensity: 0.8, spin: 0.4, inertia: 0.9);
      const b = BlobMotion(speed: 1.2, intensity: 0.8, spin: 0.4, inertia: 0.9);
      const c = BlobMotion(speed: 1.5, intensity: 0.8, spin: 0.4, inertia: 0.9);

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(c)));

      final copy = a.copyWith(speed: 2.0);
      expect(copy.speed, 2.0);
      expect(copy.intensity, a.intensity);
      expect(copy.spin, a.spin);
      expect(copy.inertia, a.inertia);
    });

    test('BlobColors const linear and solid equality and hashCode', () {
      const colA = BlobColors.linear([Color(0xFF00F5D4), Color(0xFF7B2CBF)]);
      const colB = BlobColors.linear([Color(0xFF00F5D4), Color(0xFF7B2CBF)]);
      const colC = BlobColors.linear([Color(0xFF000000), Color(0xFFFFFFFF)]);
      const solid = BlobColors.solid(Colors.red);

      expect(colA, equals(colB));
      expect(colA.hashCode, equals(colB.hashCode));
      expect(colA, isNot(equals(colC)));
      expect(solid, equals(const BlobColors.solid(Colors.red)));

      final copy = colA.copyWith(flow: 2.0);
      expect(copy.flow, 2.0);
      expect(copy.shimmer, colA.shimmer);
      expect(copy.blendMode, colA.blendMode);
    });

    test('BlobPerformanceOverride copyWith and toString', () {
      const overrideA = BlobPerformanceOverride(
        maxFrameRate: 60,
        temporalInterleaving: true,
      );
      const overrideB = BlobPerformanceOverride(
        maxFrameRate: 60,
        temporalInterleaving: true,
      );
      expect(overrideA, equals(overrideB));
      expect(overrideA.hashCode, equals(overrideB.hashCode));

      final copy = overrideA.copyWith(maxFrameRate: 30);
      expect(copy.maxFrameRate, 30);
      expect(copy.temporalInterleaving, isTrue);
      expect(overrideA.toString(), contains('maxFrameRate: 60'));
    });

    test('BlobStyle const constructor with BlobColors.linear and equality', () {
      const styleA = BlobStyle(
        shape: BlobShape(particleCount: 3000),
        colors: BlobColors.linear([Color(0xFF00F5D4), Color(0xFF7B2CBF)]),
        motion: BlobMotion(speed: 1.5),
        interaction: BlobInteraction.full,
        performance: BlobPerformance.battery,
      );

      const styleB = BlobStyle(
        shape: BlobShape(particleCount: 3000),
        colors: BlobColors.linear([Color(0xFF00F5D4), Color(0xFF7B2CBF)]),
        motion: BlobMotion(speed: 1.5),
        interaction: BlobInteraction.full,
        performance: BlobPerformance.battery,
      );

      expect(styleA, equals(styleB));
      expect(styleA.hashCode, equals(styleB.hashCode));

      final modified = styleA.copyWith(motion: const BlobMotion(speed: 2.5));
      expect(styleA, isNot(equals(modified)));
      expect(modified.motion.speed, 2.5);
      expect(modified.shape, styleA.shape);
    });
  });

  group('Modern v2.0 API - Accessibility & Semantics', () {
    testWidgets(
        'BlobFlutter renders ExcludeSemantics when semanticLabel is null',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: BlobFlutter(
              style: BlobStyle.calm,
            ),
          ),
        ),
      );

      expect(
        find.descendant(
          of: find.byType(BlobFlutter),
          matching: find.byType(ExcludeSemantics),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
        'BlobFlutter renders Semantics with custom label when semanticLabel is provided',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: BlobFlutter(
              semanticLabel: 'Glowing dynamic orb',
              style: BlobStyle.neon,
            ),
          ),
        ),
      );

      final semanticsFinder = find.descendant(
        of: find.byType(BlobFlutter),
        matching: find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == 'Glowing dynamic orb',
        ),
      );
      expect(semanticsFinder, findsOneWidget);
    });
  });
}
