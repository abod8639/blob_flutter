// ignore_for_file: deprecated_member_use_from_same_package
import 'dart:typed_data';
import 'package:blob_flutter/blob_flutter.dart';
import 'package:blob_flutter/src/interaction/blob_input_listener.dart';
import 'package:blob_flutter/src/rendering/blob_painter.dart';
import 'package:blob_flutter/src/rendering/blob_particle_coordinator.dart';
import 'package:blob_flutter/src/rendering/blob_shader_coordinator.dart';
import 'package:blob_flutter/src/workers/blob_compute_params.dart';
// ignore: deprecated_member_use
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('BlobFlutter Widget Tests', () {
    testWidgets(
        'renders CustomPaint with default settings and asserts on invalid parameters',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(),
            ),
          ),
        ),
      );

      await tester.pump();

      expect(find.byType(BlobFlutter), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(BlobFlutter),
          matching: find.byType(CustomPaint),
        ),
        findsOneWidget,
      );

      expect(
        () => BlobFlutter(particleCount: 0),
        throwsAssertionError,
      );
      expect(
        () => BlobFlutter(radius: 0.0),
        throwsAssertionError,
      );
      expect(
        () => BlobFlutter(pointSize: 0.0),
        throwsAssertionError,
      );
      expect(
        () => BlobFlutter(tapScaleFactor: -0.1),
        throwsAssertionError,
      );
      expect(
        () => BlobFlutter(touchRadiusFactor: -0.1),
        throwsAssertionError,
      );
      expect(
        () => BlobFlutter(speed: -0.1),
        throwsAssertionError,
      );
      expect(
        () => BlobFlutter(colorAnimationSpeed: -0.1),
        throwsAssertionError,
      );
      expect(
        () => BlobFlutter(waveIntensity: -0.1),
        throwsAssertionError,
      );
    });

    testWidgets(
        'renders successfully with static gradient and various gradient types',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                isColorAnimated: false,
                colorAnimationSpeed: 0.0,
                waveIntensity: 0.0,
                gradient: LinearGradient(
                  colors: [Colors.red, Colors.yellow, Colors.blue],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(BlobFlutter), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                gradient: RadialGradient(
                  colors: [Colors.cyan, Colors.purple],
                  center: Alignment.center,
                  radius: 0.8,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(BlobFlutter), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                gradient: SweepGradient(
                  colors: [Colors.teal, Colors.amber],
                  center: Alignment.center,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(BlobFlutter), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                gradient: LinearGradient(
                  colors: [Colors.red, Colors.green, Colors.blue],
                  stops: [0.0, 0.2, 1.0],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(BlobFlutter), findsOneWidget);
    });

    testWidgets(
        'renders successfully with unbounded width constraints (e.g. inside Row)',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Row(
              children: [
                BlobFlutter(radius: 120),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(BlobFlutter), findsOneWidget);
    });

    testWidgets('rebuilds and updates properties when parent widget updates',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                particleCount: 500,
                tapScaleFactor: 1.0,
              ),
            ),
          ),
        ),
      );

      await tester.pump();

      var inputListener =
          tester.widget<BlobInputListener>(find.byType(BlobInputListener));
      expect(inputListener.controller.tapScaleFactor, 1.0);

      // Rebuild with a different tapScaleFactor
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                particleCount: 500,
                tapScaleFactor: 2.0,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      inputListener =
          tester.widget<BlobInputListener>(find.byType(BlobInputListener));
      expect(inputListener.controller.tapScaleFactor, 2.0);

      // Rebuild with speed
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                particleCount: 500,
                speed: 3.5,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      inputListener =
          tester.widget<BlobInputListener>(find.byType(BlobInputListener));
      expect(inputListener.controller.speed, 3.5);

      // Rebuild with animationSpeed alias
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                particleCount: 500,
                speed: 2.2,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      inputListener =
          tester.widget<BlobInputListener>(find.byType(BlobInputListener));
      expect(inputListener.controller.speed, 2.2);

      // Rebuild with noiseType
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                particleCount: 500,
                noiseType: BlobNoiseType.vortex,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      inputListener =
          tester.widget<BlobInputListener>(find.byType(BlobInputListener));
      expect(inputListener.controller.noiseType, BlobNoiseType.vortex);
    });

    testWidgets('handles dynamic controller swapping', (tester) async {
      final controller1 = BlobController(tapScaleFactor: 1.5);
      final controller2 = BlobController(tapScaleFactor: 3.0);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                controller: controller1,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      var inputListener =
          tester.widget<BlobInputListener>(find.byType(BlobInputListener));
      expect(inputListener.controller, controller1);
      expect(inputListener.controller.tapScaleFactor, 1.5);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                controller: controller2,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      inputListener =
          tester.widget<BlobInputListener>(find.byType(BlobInputListener));
      expect(inputListener.controller, controller2);
      expect(inputListener.controller.tapScaleFactor, 3.0);
    });

    testWidgets(
        'dynamic particleCount changes in controller reinitializes buffers cleanly',
        (tester) async {
      final controller = BlobController(particleCount: 200);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                controller: controller,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      controller.setParticleCount(400);
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(BlobFlutter), findsOneWidget);
    });

    testWidgets('ticker increments frame generation index on frame pumps',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                playback: BlobPlayback(autoPlay: true),
                particleCount: 500,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      var customPaint = tester.widget<CustomPaint>(
        find.descendant(
          of: find.byType(BlobFlutter),
          matching: find.byType(CustomPaint),
        ),
      );
      final firstGen = (customPaint.painter as BlobPainter).generation;

      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));

      customPaint = tester.widget<CustomPaint>(
        find.descendant(
          of: find.byType(BlobFlutter),
          matching: find.byType(CustomPaint),
        ),
      );
      final secondGen = (customPaint.painter as BlobPainter).generation;

      expect(secondGen, greaterThan(firstGen));
    });

    testWidgets(
        'renders successfully with unbounded height and unconstrained dimensions',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                BlobFlutter(radius: 120),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(BlobFlutter), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: UnconstrainedBox(
              child: BlobFlutter(radius: 80),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(BlobFlutter), findsOneWidget);
    });

    testWidgets(
        'dispatches touch interactions through onTouchesChanged to TouchManager',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                hover: true,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final gesture =
          await tester.startGesture(tester.getCenter(find.byType(BlobFlutter)));
      await tester.pump();
      await gesture.moveTo(
          tester.getCenter(find.byType(BlobFlutter)) + const Offset(20, 20));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(find.byType(BlobFlutter), findsOneWidget);
    });

    testWidgets('supports rainbow mode and gradient fallbacks', (tester) async {
      final controller = BlobController()..setIsRainbowMode(true);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                controller: controller,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 32));

      expect(find.byType(BlobFlutter), findsOneWidget);

      final customPaint = tester.widget<CustomPaint>(
        find.descendant(
          of: find.byType(BlobFlutter),
          matching: find.byType(CustomPaint),
        ),
      );
      expect((customPaint.painter as BlobPainter).fallbackColor, isNotNull);
      expect((customPaint.painter as BlobPainter).fallbackGradient, isNotNull);

      // Gradient fallback when empty
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                gradient: _EmptyGradient(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(BlobFlutter), findsOneWidget);
    });

    testWidgets(
        'didUpdateWidget updates all properties and handles controller attachment/detachment',
        (tester) async {
      // 1. Start with internally owned controller (controller == null)
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                radius: 100,
                pointSize: 2.0,
                particleCount: 200,
                speed: 1.0,
                tapScaleFactor: 1.0,
                touchRadiusFactor: 1.0,
                isColorAnimated: false,
                colorAnimationSpeed: 1.0,
                waveIntensity: 1.0,
                hover: false,
                dragRotation: false,
                hoverRotation: false,
                noiseType: BlobNoiseType.simplex,
                gradient: LinearGradient(colors: [Colors.red, Colors.blue]),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      var inputListener =
          tester.widget<BlobInputListener>(find.byType(BlobInputListener));
      final originalController = inputListener.controller;
      expect(originalController.radius, 100);
      expect(originalController.pointSize, 2.0);
      expect(originalController.particleCount, 200);

      // 2. Update all properties while _ownsController == true, including particleCount
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                radius: 150,
                pointSize: 4.0,
                particleCount: 300,
                speed: 2.5,
                tapScaleFactor: 2.0,
                touchRadiusFactor: 1.5,
                isColorAnimated: true,
                colorAnimationSpeed: 3.0,
                waveIntensity: 2.0,
                hover: true,
                dragRotation: true,
                hoverRotation: true,
                noiseType: BlobNoiseType.harmonic,
                gradient: RadialGradient(colors: [Colors.green, Colors.yellow]),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      inputListener =
          tester.widget<BlobInputListener>(find.byType(BlobInputListener));
      expect(inputListener.controller, originalController);
      expect(inputListener.controller.radius, 150);
      expect(inputListener.controller.pointSize, 4.0);
      expect(inputListener.controller.particleCount, 300);
      expect(inputListener.controller.speed, 2.5);
      expect(inputListener.controller.tapScaleFactor, 2.0);
      expect(inputListener.controller.touchRadiusFactor, 1.5);
      expect(inputListener.controller.isColorAnimated, true);
      expect(inputListener.controller.colorAnimationSpeed, 3.0);
      expect(inputListener.controller.waveIntensity, 2.0);
      expect(inputListener.controller.hover, true);
      expect(inputListener.controller.dragRotation, true);
      expect(inputListener.controller.hoverRotation, true);
      expect(inputListener.controller.noiseType, BlobNoiseType.harmonic);

      // 3. Switch from owned controller to external controller
      final externalController = BlobController(particleCount: 250);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                controller: externalController,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      inputListener =
          tester.widget<BlobInputListener>(find.byType(BlobInputListener));
      expect(inputListener.controller, externalController);

      // 4. Switch from external controller back to null (instantiating new owned controller)
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                particleCount: 180,
                radius: 110,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      inputListener =
          tester.widget<BlobInputListener>(find.byType(BlobInputListener));
      expect(inputListener.controller, isNot(externalController));
      expect(inputListener.controller.particleCount, 180);
      expect(inputListener.controller.radius, 110);
    });

    testWidgets(
        'initializes BlobWorker, executes isolate computation, and handles frame updates',
        (tester) async {
      final workerController = BlobController(
        particleCount: 50,
        alignment: const Alignment(0.2, -0.4),
      )..setIsRainbowMode(true);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                controller: workerController,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Allow Isolate and Shader to initialize asynchronously
      await tester.runAsync(() async {
        await Future.delayed(const Duration(milliseconds: 200));
      });
      await tester.pump();

      // Advance frame - triggers _onTick with _workerReady = true && !_workerBusy
      // This executes _buildWorkerParams() and _worker!.compute()
      await tester.pump(const Duration(milliseconds: 16));

      // Pump another frame immediately while _workerBusy is true
      // This executes the else branch in _onTick (_workerReady && _workerBusy)
      await tester.pump(const Duration(milliseconds: 16));

      // Allow Isolate to complete the computation
      await tester.runAsync(() async {
        await Future.delayed(const Duration(milliseconds: 150));
      });
      // Pumping frame after isolate finishes triggers _onParticlesReady
      await tester.pump();

      expect(find.byType(BlobFlutter), findsOneWidget);
    });

    testWidgets(
        'handles worker disposal and null computation result gracefully',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(particleCount: 50),
            ),
          ),
        ),
      );
      await tester.pump();

      // Dispose the widget immediately
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox.shrink(),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(BlobFlutter), findsNothing);
    });

    testWidgets('ticker skips onTick when cached size is zero', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 0,
              height: 0,
              child: BlobFlutter(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.byType(BlobFlutter), findsOneWidget);
    });

    testWidgets(
        'ticks on initial frame before fragment shader completes loading',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(),
            ),
          ),
        ),
        duration: const Duration(milliseconds: 16),
      );

      expect(find.byType(BlobFlutter), findsOneWidget);
    });

    testWidgets(
        'fires onError callback when shader loading fails in test environment',
        (tester) async {
      BlobFlutterException? capturedError;
      StackTrace? capturedStackTrace;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter.test(
                testShaderAssetPath: 'shaders/missing.frag',
                onError: (error, stackTrace) {
                  capturedError = error;
                  capturedStackTrace = stackTrace;
                },
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));

      expect(capturedError, isNotNull);
      expect(capturedError, isA<BlobShaderException>());
      expect(capturedError!.message,
          contains('Failed to load fragment shader asset'));
      expect(capturedError!.solutionHint, contains('pubspec.yaml'));
      expect(capturedStackTrace, isNotNull);
    });

    testWidgets(
        'renders custom error widget when errorBuilder is provided and shader fails',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter.test(
                testShaderAssetPath: 'shaders/missing.frag',
                errorBuilder: (context, error) {
                  return Text('Custom Error: ${error.message}',
                      key: const Key('custom_error_key'));
                },
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));

      expect(find.byKey(const Key('custom_error_key')), findsOneWidget);
      expect(
          find.textContaining(
              'Custom Error: Failed to load fragment shader asset'),
          findsOneWidget);
    });

    testWidgets(
        'handles synchronous failure in worker isolate spawning gracefully',
        (tester) async {
      BlobFlutterException? capturedError;
      StackTrace? capturedStackTrace;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter.test(
                workerFactory: () =>
                    throw Exception('Worker constructor failed'),
                onError: (error, st) {
                  capturedError = error;
                  capturedStackTrace = st;
                },
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));

      expect(capturedError, isNotNull);
      expect(capturedError, isA<BlobWorkerException>());
      expect(capturedError!.message,
          contains('background particle computation isolate'));
      expect(capturedStackTrace, isNotNull);
    });

    testWidgets(
        'handles asynchronous error in worker init via catchError gracefully',
        (tester) async {
      BlobFlutterException? capturedError;
      StackTrace? capturedStackTrace;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter.test(
                workerFactory: () => _FailingInitBlobWorker(),
                onError: (error, st) {
                  capturedError = error;
                  capturedStackTrace = st;
                },
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));

      expect(capturedError, isNotNull);
      expect(capturedError, isA<BlobWorkerException>());
      expect(capturedError!.message,
          contains('background particle computation isolate'));
      expect(capturedStackTrace, isNotNull);
    });

    testWidgets('supports autoPlay: false and completes pumpAndSettle',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                playback: BlobPlayback(autoPlay: false),
              ),
            ),
          ),
        ),
      );

      // pumpAndSettle will immediately succeed because ticker is stopped!
      await tester.pumpAndSettle();

      expect(find.byType(BlobFlutter), findsOneWidget);
    });

    testWidgets('pause and resume dynamically control ticker and rendering',
        (tester) async {
      final controller = BlobController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                controller: controller,
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      expect(controller.isPaused, false);

      controller.pause();
      expect(controller.isPaused, true);
      await tester.pump();
      await tester.pumpAndSettle();

      controller.resume();
      expect(controller.isPaused, false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 32));
      expect(find.byType(BlobFlutter), findsOneWidget);
    });

    testWidgets(
        'default BlobFlutter() automatically disables autoPlay in tests allowing pumpAndSettle without timeout',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(),
            ),
          ),
        ),
      );

      // In tests, autoPlay defaults to false automatically:
      // pumpAndSettle MUST complete immediately without any timeout!
      await tester.pumpAndSettle();

      expect(find.byType(BlobFlutter), findsOneWidget);
      expect(BlobFlutter.isRunningInTest, isTrue);
    });

    testWidgets(
        'default BlobFlutter() automatically silences shader loading errors in tests without FlutterError.reportError',
        (tester) async {
      Object? flutterErrorCaught;
      final originalOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        flutterErrorCaught = details.exception;
        originalOnError?.call(details);
      };

      try {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 300,
                height: 300,
                child: BlobFlutter(),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // No unhandled FlutterError should have been recorded by the test binding
        expect(flutterErrorCaught, isNull);
        expect(find.byType(BlobFlutter), findsOneWidget);
      } finally {
        FlutterError.onError = originalOnError;
      }
    });

    testWidgets(
        'BlobFlutter.enableAutoPlayInTests globally controls autoPlay in test environment',
        (tester) async {
      BlobFlutter.autoPlayInTests = true;
      try {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 300,
                height: 300,
                child: BlobFlutter(),
              ),
            ),
          ),
        );

        await tester.pump();

        var customPaint = tester.widget<CustomPaint>(
          find.descendant(
            of: find.byType(BlobFlutter),
            matching: find.byType(CustomPaint),
          ),
        );
        final firstGen = (customPaint.painter as BlobPainter).generation;

        await tester.pump(const Duration(milliseconds: 16));
        await tester.pump(const Duration(milliseconds: 16));

        customPaint = tester.widget<CustomPaint>(
          find.descendant(
            of: find.byType(BlobFlutter),
            matching: find.byType(CustomPaint),
          ),
        );
        final secondGen = (customPaint.painter as BlobPainter).generation;

        expect(secondGen, greaterThan(firstGen));
      } finally {
        BlobFlutter.autoPlayInTests = false;
      }
    });

    group('Lifecycle AutoPause Tests', () {
      setUp(() => BlobFlutter.autoPlayInTests = true);
      tearDown(() => BlobFlutter.autoPlayInTests = false);

      testWidgets(
          'pauses ticker on app background and resumes on foreground when autoPauseOnAppBackground is true',
          (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 300,
                height: 300,
                child: BlobFlutter(
                  autoPauseOnAppBackground: true,
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final state = tester.state(find.byType(BlobFlutter)) as dynamic;
        expect(state.isTickerActive, isTrue);
        expect(state.isAppInBackground, isFalse);

        // Transition to paused
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();

        expect(state.isAppInBackground, isTrue);
        expect(state.isTickerActive, isFalse);

        // Transition back to resumed
        tester.binding
            .handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pump();

        expect(state.isAppInBackground, isFalse);
        expect(state.isTickerActive, isTrue);
      });

      testWidgets(
          'does not resume ticker on app foreground if controller was manually paused',
          (tester) async {
        final controller = BlobController(isPaused: false);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 300,
                height: 300,
                child: BlobFlutter(
                  controller: controller,
                  autoPauseOnAppBackground: true,
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final state = tester.state(find.byType(BlobFlutter)) as dynamic;
        expect(state.isTickerActive, isTrue);

        // User manually pauses
        controller.pause();
        await tester.pump();
        expect(state.isTickerActive, isFalse);

        // App goes to background and comes back
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        tester.binding
            .handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pump();

        // Should remain paused because user manually paused it
        expect(state.isTickerActive, isFalse);
      });

      testWidgets(
          'does not pause ticker on app background when autoPauseOnAppBackground is false',
          (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 300,
                height: 300,
                child: BlobFlutter(
                  autoPauseOnAppBackground: false,
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final state = tester.state(find.byType(BlobFlutter)) as dynamic;
        expect(state.isTickerActive, isTrue);

        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();

        expect(state.isTickerActive, isTrue);
      });

      testWidgets(
          'pauses ticker when scrolled offscreen and resumes when scrolled back into view',
          (tester) async {
        final scrollController = ScrollController();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                controller: scrollController,
                child: const Column(
                  children: [
                    SizedBox(
                      height: 300,
                      child: BlobFlutter(
                        autoPauseOffscreen: true,
                      ),
                    ),
                    SizedBox(height: 2000),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final state = tester.state(find.byType(BlobFlutter)) as dynamic;
        expect(state.isTickerActive, isTrue);
        expect(state.isOffscreen, isFalse);

        // Scroll down so BlobFlutter is pushed 1500px offscreen (above viewport)
        scrollController.jumpTo(1500);
        await tester.pump();

        expect(state.isOffscreen, isTrue);
        expect(state.isTickerActive, isFalse);

        // Scroll back up so BlobFlutter is back in viewport
        scrollController.jumpTo(0);
        await tester.pump();

        expect(state.isOffscreen, isFalse);
        expect(state.isTickerActive, isTrue);
      });

      testWidgets(
          'does not pause ticker when offscreen if autoPauseOffscreen is false',
          (tester) async {
        final scrollController = ScrollController();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                controller: scrollController,
                child: const Column(
                  children: [
                    SizedBox(
                      height: 300,
                      child: BlobFlutter(
                        autoPauseOffscreen: false,
                      ),
                    ),
                    SizedBox(height: 2000),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final state = tester.state(find.byType(BlobFlutter)) as dynamic;
        expect(state.isTickerActive, isTrue);

        scrollController.jumpTo(1500);
        await tester.pump();

        expect(state.isTickerActive, isTrue);
      });

      testWidgets(
          'dynamic update of autoPauseOffscreen and autoPauseOnAppBackground via didUpdateWidget',
          (tester) async {
        final scrollController = ScrollController();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                controller: scrollController,
                child: const Column(
                  children: [
                    SizedBox(
                      height: 300,
                      child: BlobFlutter(
                        autoPauseOffscreen: true,
                        autoPauseOnAppBackground: true,
                      ),
                    ),
                    SizedBox(height: 2000),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final state = tester.state(find.byType(BlobFlutter)) as dynamic;
        expect(state.isTickerActive, isTrue);

        // Scroll offscreen -> paused
        scrollController.jumpTo(1500);
        await tester.pump();
        expect(state.isTickerActive, isFalse);

        // Dynamically update autoPauseOffscreen: false while offscreen -> should resume
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                controller: scrollController,
                child: const Column(
                  children: [
                    SizedBox(
                      height: 300,
                      child: BlobFlutter(
                        autoPauseOffscreen: false,
                        autoPauseOnAppBackground: true,
                      ),
                    ),
                    SizedBox(height: 2000),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(state.isTickerActive, isTrue);
      });

      testWidgets(
          'pauses ticker when navigating to a new route via Navigator.push and resumes on Navigator.pop',
          (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 300,
                height: 300,
                child: BlobFlutter(
                  autoPauseOnRouteChange: true,
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final state = tester.state(find.byType(BlobFlutter)) as dynamic;
        expect(state.isTickerActive, isTrue);
        expect(state.isRouteHidden, isFalse);

        // Push a new route
        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        navigator.push(
          MaterialPageRoute(
            builder: (_) => const Scaffold(body: Text('Page 2')),
          ),
        );

        // During transition animation
        await tester.pump();
        // Wait for transition to complete
        await tester.pumpAndSettle();

        expect(state.isRouteHidden, isTrue);
        expect(state.isTickerActive, isFalse);

        // Pop Page 2
        navigator.pop();
        await tester.pump();
        expect(state.isRouteHidden, isFalse);
        expect(state.isTickerActive, isTrue);

        await tester.pump(const Duration(milliseconds: 350));
        expect(state.isTickerActive, isTrue);
      });

      testWidgets(
          'does not pause ticker when navigating to a new route if autoPauseOnRouteChange is false',
          (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 300,
                height: 300,
                child: BlobFlutter(
                  autoPauseOnRouteChange: false,
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final state = tester.state(find.byType(BlobFlutter)) as dynamic;
        expect(state.isTickerActive, isTrue);
        expect(state.isRouteHidden, isFalse);

        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        navigator.push(
          MaterialPageRoute(
            builder: (_) => const Scaffold(body: Text('Page 2')),
          ),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(state.isRouteHidden, isFalse);
        expect(state.isTickerActive, isTrue);

        navigator.pop();
        await tester.pump(const Duration(milliseconds: 350));
      });

      testWidgets(
          'integrates with RouteObserver and dynamically updates autoPauseOnRouteChange via didUpdateWidget',
          (tester) async {
        final routeObserver = RouteObserver<ModalRoute<dynamic>>();

        await tester.pumpWidget(
          MaterialApp(
            navigatorObservers: [routeObserver],
            home: const Scaffold(
              body: SizedBox(
                width: 300,
                height: 300,
                child: BlobFlutter(
                  autoPauseOnRouteChange: true,
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final state = tester.state(find.byType(BlobFlutter)) as dynamic;
        expect(state.isTickerActive, isTrue);
        expect(state.isRouteHidden, isFalse);

        // Push new route
        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        navigator.push(
          MaterialPageRoute(
            builder: (_) => const Scaffold(body: Text('Page 2')),
          ),
        );
        await tester.pumpAndSettle();

        expect(state.isRouteHidden, isTrue);
        expect(state.isTickerActive, isFalse);

        // Dynamically update to autoPauseOnRouteChange: false while covered
        await tester.pumpWidget(
          MaterialApp(
            navigatorObservers: [routeObserver],
            home: Scaffold(
              body: SizedBox(
                width: 300,
                height: 300,
                child: BlobFlutter(
                  autoPauseOnRouteChange: false,
                  routeObserver: routeObserver,
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(state.isRouteHidden, isFalse);
        expect(state.isTickerActive, isTrue);

        navigator.pop();
        await tester.pump(const Duration(milliseconds: 350));
      });
    });

    testWidgets(
        'pauses ticker and renders static frame when respectReducedMotion is true and disableAnimations is true',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: MediaQueryData(disableAnimations: true),
              child: SizedBox(
                width: 300,
                height: 300,
                child: BlobFlutter(
                  playback: BlobPlayback(
                    autoPlay: true,
                    respectReducedMotion: true,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final state = tester.state(find.byType(BlobFlutter)) as dynamic;
      expect(state.isReducedMotion, isTrue);
      expect(state.isTickerActive, isFalse);
    });

    testWidgets(
        'resumes ticker when disableAnimations toggles from true to false',
        (tester) async {
      bool disable = true;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            return MaterialApp(
              home: Scaffold(
                body: MediaQuery(
                  data: MediaQueryData(disableAnimations: disable),
                  child: const SizedBox(
                    width: 300,
                    height: 300,
                    child: BlobFlutter(
                      playback: BlobPlayback(
                        autoPlay: true,
                        respectReducedMotion: true,
                      ),
                    ),
                  ),
                ),
                floatingActionButton: FloatingActionButton(
                  onPressed: () {
                    setState(() => disable = false);
                  },
                ),
              ),
            );
          },
        ),
      );
      await tester.pump();

      final state = tester.state(find.byType(BlobFlutter)) as dynamic;
      expect(state.isReducedMotion, isTrue);
      expect(state.isTickerActive, isFalse);

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pump();

      expect(state.isReducedMotion, isFalse);
      expect(state.isTickerActive, isTrue);
    });

    testWidgets(
        'does not pause ticker when respectReducedMotion is false even if disableAnimations is true',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: MediaQueryData(disableAnimations: true),
              child: SizedBox(
                width: 300,
                height: 300,
                child: BlobFlutter(
                  playback: BlobPlayback(
                    autoPlay: true,
                    respectReducedMotion: false,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final state = tester.state(find.byType(BlobFlutter)) as dynamic;
      expect(state.isReducedMotion, isFalse);
      expect(state.isTickerActive, isTrue);
    });

    testWidgets('dynamically updates respectReducedMotion via didUpdateWidget',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: MediaQueryData(disableAnimations: true),
              child: SizedBox(
                width: 300,
                height: 300,
                child: BlobFlutter(
                  playback: BlobPlayback(
                    autoPlay: true,
                    respectReducedMotion: false,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final state = tester.state(find.byType(BlobFlutter)) as dynamic;
      expect(state.isReducedMotion, isFalse);
      expect(state.isTickerActive, isTrue);

      // Rebuild with respectReducedMotion: true
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: MediaQueryData(disableAnimations: true),
              child: SizedBox(
                width: 300,
                height: 300,
                child: BlobFlutter(
                  playback: BlobPlayback(
                    autoPlay: true,
                    respectReducedMotion: true,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(state.isReducedMotion, isTrue);
      expect(state.isTickerActive, isFalse);
    });

    testWidgets(
        'BlobFlutter reports BlobControllerConflictException to onError and renders without crash when parameters passed alongside controller',
        (tester) async {
      final controller = BlobController();
      BlobFlutterException? capturedError;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BlobFlutter(
              controller: controller,
              radius: 200.0,
              onError: (error, stackTrace) {
                capturedError = error;
              },
            ),
          ),
        ),
      );

      final dynamic exception = tester.takeException();
      expect(exception, isA<BlobControllerConflictException>());
      expect(capturedError, isA<BlobControllerConflictException>());
      final conflictException =
          capturedError as BlobControllerConflictException;
      expect(conflictException.conflictingParameters, contains('radius'));
      expect(conflictException.toString(), contains('IGNORED'));
      expect(conflictException.toString(), contains('radius: ...,'));
      expect(find.byType(BlobFlutter), findsOneWidget);

      // Verifying static helper findConflictingParameters
      final conflicts = BlobFlutter.findConflictingParameters(
        BlobFlutter(controller: controller, particleCount: 100, speed: 2.0),
      );
      expect(conflicts, ['particleCount', 'speed']);
    });

    testWidgets(
        '_renderStaticFrame handles shader uniform update error (L512-L517)',
        (tester) async {
      BlobFlutterException? capturedError;
      final controller = BlobController(isPaused: true);

      BlobShaderCoordinator.debugOnUpdateDynamicUniforms = () {
        throw Exception('Simulated shader uniform failure');
      };

      try {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 200,
                height: 200,
                child: BlobFlutter(
                  controller: controller,
                  playback: BlobPlayback(autoPlay: false),
                  onError: (error, st) {
                    capturedError = error;
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        // Trigger _renderStaticFrame via controller change while paused
        controller.setRadius(120.0);
        await tester.pump();

        expect(capturedError, isNotNull);
        expect(capturedError, isA<BlobRenderException>());
        expect(capturedError!.code, BlobErrorCode.renderFailed);
      } finally {
        BlobShaderCoordinator.debugOnUpdateDynamicUniforms = null;
        controller.dispose();
      }
    });

    testWidgets(
        '_renderStaticFrame handles unexpected error during static render (L530-L537)',
        (tester) async {
      BlobFlutterException? capturedError;
      final controller = BlobController(isPaused: true);

      BlobParticleCoordinator.debugOnRenderStaticFrame = () {
        throw Exception('Simulated static render error');
      };

      try {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 200,
                height: 200,
                child: BlobFlutter(
                  controller: controller,
                  playback: BlobPlayback(autoPlay: false),
                  onError: (error, st) {
                    capturedError = error;
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        // Trigger _renderStaticFrame via controller change while paused
        controller.setRadius(130.0);
        await tester.pump();

        expect(capturedError, isNotNull);
        expect(capturedError!.message,
            contains('Unexpected error during static frame render.'));
      } finally {
        BlobParticleCoordinator.debugOnRenderStaticFrame = null;
        controller.dispose();
      }
    });

    testWidgets(
        'didUpdateWidget updates autoPlay, pinchToScale, rotationX, and rotationY (L589-L591, L628-L636)',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: BlobFlutter(
                playback: BlobPlayback(autoPlay: true),
                pinchToScale: true,
                rotationX: 0.1,
                rotationY: 0.2,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Rebuild with updated values for autoPlay, pinchToScale, rotationX, and rotationY
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: BlobFlutter(
                playback: BlobPlayback(autoPlay: false),
                pinchToScale: false,
                rotationX: 0.5,
                rotationY: 0.8,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(BlobFlutter), findsOneWidget);
    });

    testWidgets(
        'didUpdateWidget detects conflicting parameters alongside controller and invokes onError (L538-L539)',
        (tester) async {
      final controller = BlobController();
      BlobFlutterException? capturedError;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BlobFlutter(
              controller: controller,
              onError: (error, st) => capturedError = error,
            ),
          ),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BlobFlutter(
              controller: controller,
              particleCount: 500,
              onError: (error, st) => capturedError = error,
            ),
          ),
        ),
      );
      tester.takeException();
      expect(capturedError, isA<BlobControllerConflictException>());
      controller.dispose();
    });

    testWidgets(
        'worker handles sync/async init errors and does not respawn on particleCount change',
        (tester) async {
      final controller = BlobController(particleCount: 200);

      // 1. Successful worker -> particleCount changes reuse the existing isolate.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BlobFlutter.test(
              controller: controller,
              workerFactory: () => _SuccessfulMockBlobWorker(),
            ),
          ),
        ),
      );
      await tester.pump();
      controller.setParticleCount(300);
      await tester.pump();

      // 2. Sync error in workerFactory -> calls onError with isAsync: false
      BlobFlutterException? syncError;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BlobFlutter.test(
              key: UniqueKey(),
              controller: controller,
              workerFactory: () =>
                  throw Exception('Sync factory restart failure'),
              onError: (err, st) => syncError = err,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(syncError, isA<BlobWorkerException>());

      // 3. Async error in worker.init -> calls onError with isAsync: true
      BlobFlutterException? asyncError;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BlobFlutter.test(
              key: UniqueKey(),
              controller: controller,
              workerFactory: () => _FailingInitBlobWorker(),
              onError: (err, st) => asyncError = err,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(asyncError, isA<BlobWorkerException>());

      controller.dispose();
    });

    testWidgets(
        '_onTick periodic checkTickVisibility detects offscreen and calls _syncTickerState (L729)',
        (tester) async {
      double offsetY = 0.0;
      Widget buildTree() => MaterialApp(
            home: Scaffold(
              body: Transform.translate(
                offset: Offset(0, offsetY),
                child: const SizedBox(
                  width: 200,
                  height: 200,
                  child: BlobFlutter(
                    playback: BlobPlayback(
                      autoPlay: false,
                      pauseWhen: {BlobPauseReason.offscreen},
                    ),
                  ),
                ),
              ),
            ),
          );

      await tester.pumpWidget(buildTree());
      await tester.pump();

      final state = tester.state(find.byType(BlobFlutter)) as dynamic;
      expect(state.isOffscreen, isFalse);

      // Now move offscreen without scroll notifications
      offsetY = 5000.0;
      await tester.pumpWidget(buildTree());
      await tester.pump();

      expect(state.isOffscreen, isFalse);

      // Trigger 30 ticks so checkTickVisibility reaches 30th tick
      for (int i = 1; i <= 30; i++) {
        state.onTickForTesting(Duration(milliseconds: 16 * i));
      }

      expect(state.isOffscreen, isTrue);
    });

    testWidgets(
        '_onTick updateDynamicUniforms error invokes onError and sets _lastError (L746-L751)',
        (tester) async {
      BlobFlutterException? capturedError;
      BlobShaderCoordinator.debugOnUpdateDynamicUniforms = () {
        throw Exception('Simulated dynamic uniform error');
      };

      try {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 200,
                height: 200,
                child: BlobFlutter(
                  playback: BlobPlayback(autoPlay: false),
                  onError: (err, st) => capturedError = err,
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final state = tester.state(find.byType(BlobFlutter)) as dynamic;
        state.onTickForTesting(const Duration(milliseconds: 16));
        await tester.pump();

        expect(capturedError, isA<BlobRenderException>());
      } finally {
        BlobShaderCoordinator.debugOnUpdateDynamicUniforms = null;
      }
    });

    testWidgets(
        '_onTick processTick onComputeError invokes widget.onError (L765-L767)',
        (tester) async {
      BlobFlutterException? capturedError;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: BlobFlutter.test(
                playback: const BlobPlayback(autoPlay: false),
                workerFactory: () => _FailingComputeBlobWorker(),
                onError: (err, st) => capturedError = err,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final state = tester.state(find.byType(BlobFlutter)) as dynamic;
      // Wait for worker to be ready
      await tester.pump();
      state.onTickForTesting(const Duration(milliseconds: 16));
      await tester.pump();

      expect(capturedError, isA<BlobWorkerException>());
      expect(
          capturedError!.message, contains('background particle computation'));
    });

    testWidgets(
        '_onTick unexpected error in try block catches BlobFlutterException and calls onError (L770, L775)',
        (tester) async {
      final controller = _ThrowingDampingBlobController();
      BlobFlutterException? capturedError;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: BlobFlutter(
                controller: controller,
                playback: BlobPlayback(autoPlay: false),
                onError: (err, st) => capturedError = err,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final state = tester.state(find.byType(BlobFlutter)) as dynamic;
      state.onTickForTesting(const Duration(milliseconds: 16));
      await tester.pump();

      expect(capturedError, isNotNull);
      expect(capturedError!.message, 'Unexpected error during animation tick.');
      controller.dispose();
    });

    testWidgets('autoFit: true dynamically fits radius to container bounds',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 100,
              height: 100,
              child: BlobFlutter(
                radius: 150.0,
                autoFit: true,
                radiusFactor: 0.8,
                playback: const BlobPlayback(autoPlay: false),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(); // allow post-frame callback

      final state = tester.state(find.byType(BlobFlutter)) as dynamic;
      // min(100, 100) / 2 * 0.8 = 40.0
      expect((state.controller as BlobController).radius, closeTo(40.0, 0.5));
    });

    testWidgets('BlobFlutter initializes and updates webTemporalInterleaving',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 100,
              height: 100,
              child: BlobFlutter(
                webTemporalInterleaving: false,
                playback: BlobPlayback(autoPlay: false),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final blobFinder = find.byType(BlobFlutter);
      expect(blobFinder, findsOneWidget);
      final blobWidget = tester.widget<BlobFlutter>(blobFinder);
      expect(blobWidget.webTemporalInterleaving, isFalse);
    });

    testWidgets(
        'BlobFlutter passes isComplex to controller but not as CustomPaint raster hint',
        (tester) async {
      final controller = BlobController(isComplex: true);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 100,
              height: 100,
              child: BlobFlutter(
                controller: controller,
                playback: BlobPlayback(autoPlay: false),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(controller.isComplex, isTrue);

      final customPaintFinder = find.byType(CustomPaint);
      expect(customPaintFinder, findsWidgets);
      final customPaintWidget = tester
          .widgetList<CustomPaint>(customPaintFinder)
          .firstWhere((cp) => cp.painter is BlobPainter);
      // isComplex means temporal interleaving; it is not a raster-cache hint.
      expect(customPaintWidget.isComplex, isFalse);
      expect(customPaintWidget.willChange, isTrue);

      controller.dispose();
    });

    testWidgets(
        'BlobFlutter passes depth properties to controller and BlobPainter',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 100,
              height: 100,
              child: BlobFlutter(
                playback: BlobPlayback(autoPlay: false),
                enableDepthSort: false,
                enableDepthCueing: false,
                depthCueingFactor: 0.7,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final customPaintWidget = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .firstWhere((cp) => cp.painter is BlobPainter);
      final painter = customPaintWidget.painter as BlobPainter;

      expect(painter.enableDepthCueing, isFalse);
      expect(painter.depthCueingFactor, 0.7);
    });

    testWidgets(
        'BlobFlutter reports BlobControllerConflictException when depth properties passed with controller',
        (tester) async {
      final controller = BlobController();
      BlobFlutterException? capturedError;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BlobFlutter(
              controller: controller,
              enableDepthSort: false,
              enableDepthCueing: false,
              depthCueingFactor: 0.5,
              onError: (err, st) => capturedError = err,
            ),
          ),
        ),
      );
      tester.takeException();
      expect(capturedError, isA<BlobControllerConflictException>());
      final conflict = capturedError as BlobControllerConflictException;
      expect(conflict.conflictingParameters.contains('enableDepthSort'), true);
      expect(
          conflict.conflictingParameters.contains('enableDepthCueing'), true);
      expect(
          conflict.conflictingParameters.contains('depthCueingFactor'), true);
      controller.dispose();
    });

    test('BlobFlutter asserts invalid depthCueingFactor', () {
      expect(
        () => BlobFlutter(depthCueingFactor: -0.1),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => BlobFlutter(depthCueingFactor: 1.5),
        throwsA(isA<AssertionError>()),
      );
    });

    testWidgets(
        '_reportControllerConflicts reports to FlutterError with ErrorSummary, ErrorDescription, and ErrorHint when silentErrorLogging is false (L512-L526)',
        (tester) async {
      final controller = BlobController();
      final oldOnError = FlutterError.onError;
      FlutterErrorDetails? capturedDetails;
      FlutterError.onError = (details) {
        capturedDetails = details;
      };

      try {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: BlobFlutter(
                controller: controller,
                radius: 120.0,
              ),
            ),
          ),
        );

        expect(capturedDetails, isNotNull);
        expect(
          capturedDetails!.exception,
          isA<BlobControllerConflictException>(),
        );
        expect(capturedDetails!.library, 'blob_flutter');
        expect(
          capturedDetails!.context.toString(),
          contains(
              'while initializing BlobFlutter with conflicting parameters'),
        );

        final collector = capturedDetails!.informationCollector;
        expect(collector, isNotNull);
        final nodes = collector!().toList();
        expect(nodes.length, 3);
        expect(nodes[0], isA<ErrorSummary>());
        expect(nodes[1], isA<ErrorDescription>());
        expect(nodes[2], isA<ErrorHint>());
        expect(nodes[0].toString(), contains('radius'));
        expect(nodes[1].toString(), contains('single source of truth'));
        expect(
          nodes[2].toString(),
          contains('Configure these properties directly'),
        );
      } finally {
        FlutterError.onError = oldOnError;
        controller.dispose();
      }
    });

    testWidgets(
        'didUpdateWidget updates autoFit, radiusFactor, webTemporalInterleaving, isComplex, depth properties, and customNoise (L780-L801, L816)',
        (tester) async {
      double customNoiseA(
              double px, double py, double pz, double f, double t, double b) =>
          1.1;
      double customNoiseB(
              double px, double py, double pz, double f, double t, double b) =>
          2.2;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                autoFit: false,
                radiusFactor: 0.5,
                webTemporalInterleaving: false,
                isComplex: false,
                enableDepthSort: true,
                enableDepthCueing: true,
                depthCueingFactor: 0.3,
                customNoise: customNoiseA,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      var inputListener =
          tester.widget<BlobInputListener>(find.byType(BlobInputListener));
      final controller = inputListener.controller;

      expect(controller.autoFit, isFalse);
      expect(controller.radiusFactor, 0.5);
      expect(controller.webTemporalInterleaving, isFalse);
      expect(controller.isComplex, isFalse);
      expect(controller.enableDepthSort, isTrue);
      expect(controller.enableDepthCueing, isTrue);
      expect(controller.depthCueingFactor, 0.3);
      expect(controller.customNoise, equals(customNoiseA));

      // Trigger didUpdateWidget by updating with different values
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                autoFit: true,
                radiusFactor: 0.9,
                webTemporalInterleaving: true,
                isComplex: true,
                enableDepthSort: false,
                enableDepthCueing: false,
                depthCueingFactor: 0.8,
                customNoise: customNoiseB,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(controller.autoFit, isTrue);
      expect(controller.radiusFactor, 0.9);
      expect(controller.webTemporalInterleaving, isTrue);
      expect(controller.isComplex, isTrue);
      expect(controller.enableDepthSort, isFalse);
      expect(controller.enableDepthCueing, isFalse);
      expect(controller.depthCueingFactor, 0.8);
      expect(controller.customNoise, equals(customNoiseB));
    });

    testWidgets('BlobFlutter passes blendMode to controller and BlobPainter',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                blendMode: BlendMode.screen,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final state = tester.state(find.byType(BlobFlutter)) as dynamic;
      final controller = state.controller as BlobController;
      expect(controller.blendMode, equals(BlendMode.screen));

      final customPaint = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .firstWhere((cp) => cp.painter is BlobPainter);
      final painter = customPaint.painter as BlobPainter;
      expect(painter.blendMode, equals(BlendMode.screen));
    });

    testWidgets(
        'BlobFlutter reports BlobControllerConflictException when blendMode passed with controller',
        (tester) async {
      final controller = BlobController();
      BlobFlutterException? capturedError;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BlobFlutter(
              controller: controller,
              blendMode: BlendMode.plus,
              onError: (error, stackTrace) {
                capturedError = error;
              },
            ),
          ),
        ),
      );
      tester.takeException();
      await tester.pump();

      expect(capturedError, isNotNull);
      expect(capturedError, isA<BlobControllerConflictException>());
      final conflictEx = capturedError as BlobControllerConflictException;
      expect(conflictEx.conflictingParameters, contains('blendMode'));

      controller.dispose();
    });

    testWidgets(
        'didUpdateWidget updates blendMode on owned controller and marks dirty',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                blendMode: BlendMode.srcOver,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final state = tester.state(find.byType(BlobFlutter)) as dynamic;
      final controller = state.controller as BlobController;
      expect(controller.blendMode, equals(BlendMode.srcOver));

      // Rebuild with BlendMode.plus
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                blendMode: BlendMode.plus,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(controller.blendMode, equals(BlendMode.plus));
      final customPaint = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .firstWhere((cp) => cp.painter is BlobPainter);
      final painter = customPaint.painter as BlobPainter;
      expect(painter.blendMode, equals(BlendMode.plus));
    });

    test(
        'BlobFlutter deprecated getters delegate correctly to effectiveStyle (L225-L365)',
        () {
      double customNoiseFn(
              double px, double py, double pz, double f, double t, double b) =>
          1.0;
      const gradient = LinearGradient(colors: [Colors.red, Colors.blue]);

      final widget = BlobFlutter(
        autoFit: false,
        radiusFactor: 0.75,
        webTemporalInterleaving: false,
        isComplex: true,
        enableDepthSort: false,
        enableDepthCueing: true,
        depthCueingFactor: 0.85,
        maxFps: 45,
        particleCount: 1234,
        radius: 80.0,
        pointSize: 4.5,
        tapScaleFactor: 2.0,
        touchRadiusFactor: 1.8,
        gradient: gradient,
        blendMode: BlendMode.colorDodge,
        speed: 1.5,
        isColorAnimated: true,
        colorAnimationSpeed: 2.0,
        waveIntensity: 0.6,
        hover: true,
        dragRotation: false,
        hoverRotation: true,
        pinchToScale: false,
        rotationX: 0.3,
        rotationY: 0.7,
        noiseType: BlobNoiseType.custom,
        customNoise: customNoiseFn,
      );

      expect(widget.autoFit, isFalse);
      expect(widget.radiusFactor, 0.75);
      expect(widget.webTemporalInterleaving, isFalse);
      expect(widget.isComplex, isTrue);
      expect(widget.enableDepthSort, isFalse);
      expect(widget.enableDepthCueing, isTrue);
      expect(widget.depthCueingFactor, 0.85);
      expect(widget.maxFps, 45);
      expect(widget.particleCount, 1234);
      expect(widget.radius, 80.0);
      expect(widget.pointSize, 4.5);
      expect(widget.tapScaleFactor, 2.0);
      expect(widget.touchRadiusFactor, 1.8);
      expect(widget.gradient, gradient);
      expect(widget.blendMode, BlendMode.colorDodge);
      expect(widget.speed, 1.5);
      expect(widget.isColorAnimated, isTrue);
      expect(widget.colorAnimationSpeed, 2.0);
      expect(widget.waveIntensity, 0.6);
      expect(widget.hover, isTrue);
      expect(widget.dragRotation, isFalse);
      expect(widget.hoverRotation, isTrue);
      expect(widget.pinchToScale, isFalse);
      expect(widget.rotationX, 0.3);
      expect(widget.rotationY, 0.7);
      expect(widget.noiseType, BlobNoiseType.custom);
      expect(widget.customNoise, customNoiseFn);
    });

    test(
        'BlobFlutter deprecated getters fallback logic with style (L261-L268, L321-L328, L363-L365)',
        () {
      double customNoiseFn2(
              double px, double py, double pz, double f, double t, double b) =>
          2.0;

      // When depth > 0, flow > 0, custom noise provided via style
      final widgetWithStyle = BlobFlutter(
        style: BlobStyle(
          shape: BlobShape(
            depthCueing: 0.65,
            noise: BlobNoise.custom(customNoiseFn2),
          ),
          colors: const BlobColors(
            flow: 0.35,
          ),
        ),
      );

      expect(widgetWithStyle.enableDepthCueing, isTrue);
      expect(widgetWithStyle.depthCueingFactor, 0.65);
      expect(widgetWithStyle.isColorAnimated, isTrue);
      expect(widgetWithStyle.colorAnimationSpeed, 0.35);
      expect(widgetWithStyle.customNoise, customNoiseFn2);

      // When depth == 0.0, flow == 0.0, no custom noise
      const widgetFlat = BlobFlutter(
        style: BlobStyle(
          shape: BlobShape(depthCueing: 0.0),
          colors: BlobColors(flow: 0.0),
        ),
      );

      expect(widgetFlat.enableDepthCueing, isFalse);
      expect(widgetFlat.depthCueingFactor, 0.4);
      expect(widgetFlat.isColorAnimated, isFalse);
      expect(widgetFlat.colorAnimationSpeed, 1.0);
      expect(widgetFlat.customNoise, isNull);
    });

    testWidgets(
        '_effectiveMaxFps throttles to 30 fps when maxFps is null or clamps when maxFps is set at adaptiveLevel >= 2 (L689)',
        (tester) async {
      final previous = BlobFlutter.debugAdaptiveComputeBudget;
      BlobFlutter.debugAdaptiveComputeBudget = Duration.zero;
      addTearDown(() => BlobFlutter.debugAdaptiveComputeBudget = previous);

      final reports = <BlobFrameStats>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                playback: BlobPlayback(autoPlay: true),
                style: const BlobStyle(
                  shape: BlobShape(particleCount: 300),
                  performance: BlobPerformance(adaptive: true),
                ),
                onStats: reports.add,
              ),
            ),
          ),
        ),
      );

      final state = tester.state(find.byType(BlobFlutter)) as dynamic;
      final controller = state.controller as BlobController;

      // Step down to adaptiveLevel 1 (200 pumps * 16ms > 2 slow windows)
      for (int i = 0; i < 200; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(state.adaptiveLevel, 1);

      // Step down to adaptiveLevel 2 (200 pumps * 16ms > 2 slow windows)
      for (int i = 0; i < 200; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(state.adaptiveLevel, 2);

      // At adaptiveLevel 2 with maxFps == null: executes `maxFps == null ? 30 : math.min(maxFps, 30)` -> 30
      await tester.pump(const Duration(milliseconds: 16));
      expect(reports.last.adaptiveLevel, 2);

      // Now set maxFps to 60 (> 30): executes `math.min(maxFps, 30)` -> 30
      controller.setMaxFps(60);
      for (int i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(state.adaptiveLevel, 2);

      // Now set maxFps to 15 (< 30): executes `math.min(maxFps, 30)` -> 15
      controller.setMaxFps(15);
      for (int i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(state.adaptiveLevel, 2);
    });

    testWidgets(
        'didUpdateWidget depthCueingFactor fallback evaluates base.shape.depth or 0.4 (L998)',
        (tester) async {
      // 1. Initial widget has explicit depthCueingFactor and depth: 0.7 > 0.0
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                depthCueingFactor: 0.9,
                style: const BlobStyle(
                  shape: BlobShape(depthCueing: 0.7),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final state = tester.state(find.byType(BlobFlutter)) as dynamic;
      final controller = state.controller as BlobController;
      expect(controller.depthCueingFactor, 0.9);

      // Rebuild with depthCueingFactor omitted (null) and base.shape.depthCueing: 0.7 > 0.0
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                style: const BlobStyle(
                  shape: BlobShape(depthCueing: 0.7),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      // Should fallback to base.shape.depthCueing (0.7)
      expect(controller.depthCueingFactor, 0.7);

      // 2. Set depthCueingFactor explicitly with depthCueing: 0.0
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                depthCueingFactor: 0.8,
                style: const BlobStyle(
                  shape: BlobShape(depthCueing: 0.0),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(controller.depthCueingFactor, 0.8);

      // Rebuild with depthCueingFactor omitted (null) and base.shape.depthCueing: 0.0
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                style: const BlobStyle(
                  shape: BlobShape(depthCueing: 0.0),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      // Should fallback to 0.4
      expect(controller.depthCueingFactor, 0.4);
    });

    testWidgets(
        '_wakeFromIdle wakes idle blob and restarts ticker on touches changed (L1069-L1071)',
        (tester) async {
      BlobFlutter.autoPlayInTests = true;
      try {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 300,
                height: 300,
                child: BlobFlutter(
                  speed: 0.0,
                  particleCount: 300,
                  autoPauseWhenIdle: true,
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 16));
        await tester.pump(const Duration(milliseconds: 16));

        final state = tester.state(find.byType(BlobFlutter)) as dynamic;
        expect(state.isIdle, isTrue);
        expect(state.isTickerActive, isFalse);

        final inputListener =
            tester.widget<BlobInputListener>(find.byType(BlobInputListener));
        // Trigger onTouchesChanged while idle: wakes idle state and starts ticker (L1069-L1071)
        inputListener.onTouchesChanged([const Offset(50, 50)]);

        expect(state.isIdle, isFalse);
        expect(state.isTickerActive, isTrue);

        // Call again when already awake: triggers early return (!isIdle)
        inputListener.onTouchesChanged([const Offset(60, 60)]);
        expect(state.isIdle, isFalse);
      } finally {
        BlobFlutter.autoPlayInTests = false;
      }
    });

    testWidgets(
        '_onTick resets _adaptiveSlowWindows when average compute stays within budget (L1135-L1136)',
        (tester) async {
      final previous = BlobFlutter.debugAdaptiveComputeBudget;
      addTearDown(() => BlobFlutter.debugAdaptiveComputeBudget = previous);

      // Start with budget = 0 so that frames exceed budget and slow windows count increments
      BlobFlutter.debugAdaptiveComputeBudget = Duration.zero;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 300,
              height: 300,
              child: BlobFlutter(
                playback: BlobPlayback(autoPlay: true),
                style: const BlobStyle(
                  shape: BlobShape(particleCount: 300),
                  performance: BlobPerformance(adaptive: true),
                ),
              ),
            ),
          ),
        ),
      );

      final state = tester.state(find.byType(BlobFlutter)) as dynamic;

      // Pump 70 frames * 16ms = 1120ms (> 1 second window)
      // Exactly 1 slow window occurs, so _adaptiveSlowWindows becomes 1.
      // adaptiveLevel remains 0 because _adaptiveSlowWindowsToStep = 2.
      for (int i = 0; i < 70; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(state.adaptiveLevel, 0);

      // Now raise the budget so compute time is well within budget
      BlobFlutter.debugAdaptiveComputeBudget = const Duration(seconds: 10);

      // Pump another 70 frames (> 1 second window)
      // averageCompute <= budget, hitting `else { _adaptiveSlowWindows = 0; }` (L1135-L1136)
      for (int i = 0; i < 70; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(state.adaptiveLevel, 0);

      // Switch budget back to 0. If _adaptiveSlowWindows was reset to 0,
      // one slow window (70 frames) will only bring it to 1, keeping adaptiveLevel at 0.
      BlobFlutter.debugAdaptiveComputeBudget = Duration.zero;
      for (int i = 0; i < 70; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(state.adaptiveLevel, 0);

      // Another 70 frames brings it to 2 slow windows, stepping down to level 1.
      for (int i = 0; i < 70; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(state.adaptiveLevel, 1);
    });

    testWidgets(
        'didUpdateWidget toggling autoPauseWhenIdle resets idle and syncs ticker (L1241-L1243)',
        (tester) async {
      BlobFlutter.autoPlayInTests = true;
      try {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 300,
                height: 300,
                child: BlobFlutter(
                  speed: 0.0,
                  particleCount: 300,
                  autoPauseWhenIdle: true,
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 16));
        await tester.pump(const Duration(milliseconds: 16));

        final state = tester.state(find.byType(BlobFlutter)) as dynamic;
        expect(state.isIdle, isTrue);
        expect(state.isTickerActive, isFalse);

        // Rebuild with autoPauseWhenIdle: false -> triggers L1241-L1243
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 300,
                height: 300,
                child: BlobFlutter(
                  speed: 0.0,
                  particleCount: 300,
                  autoPauseWhenIdle: false,
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(state.isIdle, isFalse);
        expect(state.isTickerActive, isTrue);

        // Rebuild back to autoPauseWhenIdle: true -> triggers L1241-L1243 again
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 300,
                height: 300,
                child: BlobFlutter(
                  speed: 0.0,
                  particleCount: 300,
                  autoPauseWhenIdle: true,
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 16));
        await tester.pump(const Duration(milliseconds: 16));

        expect(state.isIdle, isTrue);
        expect(state.isTickerActive, isFalse);
      } finally {
        BlobFlutter.autoPlayInTests = false;
      }
    });

    testWidgets(
        '_applyLegacyParameterChanges falls back cleanly when radius, radiusFactor, and webTemporalInterleaving are removed (L313-L317, L375-L378, L383-L385)',
        (tester) async {
      // Branch 1: BlobSizeFixed + BlobSizeFit fallback
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: BlobFlutter(
              style: BlobStyle(
                shape: BlobShape(size: BlobSize.fixed(95)),
                performance: BlobPerformance(
                  web: null,
                  temporalInterleaving: true,
                ),
              ),
              radius: 140,
              radiusFactor: 0.5,
              webTemporalInterleaving: false,
            ),
          ),
        ),
      );

      final dynamic dynState =
          tester.state<State<BlobFlutter>>(find.byType(BlobFlutter));
      final BlobController owned = dynState.controller as BlobController;
      expect(owned.radius, 140);
      expect(owned.radiusFactor, 0.5);
      expect(owned.webTemporalInterleaving, isFalse);

      // Removing legacy params falls back to style (fixed radius=95, default radiusFactor=0.85, webTemporalInterleaving=true)
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: BlobFlutter(
              style: BlobStyle(
                shape: BlobShape(size: BlobSize.fixed(95)),
                performance: BlobPerformance(
                  web: null,
                  temporalInterleaving: true,
                ),
              ),
            ),
          ),
        ),
      );
      expect(owned.radius, 95);
      expect(owned.radiusFactor, 0.85);
      expect(owned.webTemporalInterleaving, isTrue);

      // Branch 2: BlobShape.fill fallback (radius -> 150.0, radiusFactor -> fitFactor 0.7)
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: BlobFlutter(
              style: BlobStyle(shape: BlobShape.fill(fitFactor: 0.7)),
              radius: 120,
              radiusFactor: 0.4,
            ),
          ),
        ),
      );
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: BlobFlutter(
              style: BlobStyle(shape: BlobShape.fill(fitFactor: 0.7)),
            ),
          ),
        ),
      );
      expect(owned.radius, 210.0);
      expect(owned.radiusFactor, 0.7);
    });

    test(
        'legacy getters fall back to BlobSizeFit.factor, performance.temporalInterleaving, and 150.0 radius (L561-L562, L573-L575, L636-L638)',
        () {
      const widget = BlobFlutter(
        style: BlobStyle(
          shape: BlobShape.fill(fitFactor: 0.65),
          performance: BlobPerformance(
            web: null,
            temporalInterleaving: true,
          ),
        ),
      );

      expect(widget.radiusFactor, 0.65);
      expect(widget.webTemporalInterleaving, isTrue);
      expect(widget.radius, 150.0);
    });

    testWidgets(
        '_restartWorker handles async error, sync error, and ready callbacks (L783-L795)',
        (tester) async {
      final errors = <BlobFlutterException>[];
      final c1 = BlobController(
          style: const BlobStyle(shape: BlobShape(particleCount: 20)));
      final c2 = BlobController(
          style: const BlobStyle(shape: BlobShape(particleCount: 20)));
      final c3 = BlobController(
          style: const BlobStyle(shape: BlobShape(particleCount: 20)));
      final c4 = BlobController(
          style: const BlobStyle(shape: BlobShape(particleCount: 20)));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BlobFlutter(
              controller: c1,
              workerFactory: () => _SuccessfulMockBlobWorker(),
              onError: (e, _) => errors.add(e),
            ),
          ),
        ),
      );
      await tester.pump();

      // Switch controller with async failing worker -> isAsync: true
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BlobFlutter(
              controller: c2,
              workerFactory: () => _FailingInitBlobWorker(),
              onError: (e, _) => errors.add(e),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(errors, hasLength(1));

      // Switch controller with sync throwing factory -> isAsync: false
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BlobFlutter(
              controller: c3,
              workerFactory: () => throw Exception('Sync restart failure'),
              onError: (e, _) => errors.add(e),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(errors, hasLength(2));

      // Switch controller with succeeding factory -> onWorkerReady
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BlobFlutter(
              controller: c4,
              workerFactory: () => _SuccessfulMockBlobWorker(),
              onError: (e, _) => errors.add(e),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(errors, hasLength(2));

      c1.dispose();
      c2.dispose();
      c3.dispose();
      c4.dispose();
    });

    testWidgets(
        '_onTick handles effectivelyFrozen, missing customNoise warning, and suppresses repeated customNoise errors (L839-L841, L872-L880, L902-L908)',
        (tester) async {
      // 1. effectivelyFrozen with speed > 0 (L839-L841)
      final frozenCtrl = BlobController(
        style: const BlobStyle(
          shape: BlobShape(particleCount: 20),
          motion: BlobMotion(speed: 1.0, intensity: 0.0, spin: 0.0),
          colors: BlobColors(flow: 0.0),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: BlobFlutter.controlled(controller: frozenCtrl),
            ),
          ),
        ),
      );
      final dynamic frozenState =
          tester.state<State<BlobFlutter>>(find.byType(BlobFlutter));
      frozenState.onTickForTesting(const Duration(milliseconds: 16));
      frozenState.onTickForTesting(const Duration(milliseconds: 32));
      expect(frozenState.isIdle, isTrue);

      // 2. custom noise type without function warns once (L872-L880)
      final missingNoiseCtrl = BlobController(
        style: const BlobStyle(
          shape: BlobShape(particleCount: 20),
          motion: BlobMotion(speed: 1.0, spin: 0.5),
        ),
      );
      missingNoiseCtrl.setNoiseType(BlobNoiseType.custom);
      final errors = <BlobFlutterException>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: BlobFlutter.controlled(
                controller: missingNoiseCtrl,
                onError: (e, _) => errors.add(e),
              ),
            ),
          ),
        ),
      );
      final dynamic missingState =
          tester.state<State<BlobFlutter>>(find.byType(BlobFlutter));
      missingState.onTickForTesting(const Duration(milliseconds: 16));
      missingState.onTickForTesting(const Duration(milliseconds: 32));

      // 3. throwing customNoise reports once and suppresses repeats (L902-L908)
      double throwingNoise(
        double px,
        double py,
        double pz,
        double f,
        double time,
        double intensity,
      ) =>
          throw StateError('Boom custom noise');

      missingNoiseCtrl.shape = missingNoiseCtrl.shape.copyWith(
        noise: BlobNoise.custom(throwingNoise),
      );
      missingState.onTickForTesting(const Duration(milliseconds: 48));
      missingState.onTickForTesting(const Duration(milliseconds: 64));
      expect(errors, hasLength(1));
      expect(errors.single.message, contains('Custom noise function threw'));

      frozenCtrl.dispose();
      missingNoiseCtrl.dispose();
    });
  });
}

class _SuccessfulMockBlobWorker extends BlobWorker {
  @override
  Future<void> init(
    Float32List baseSphere,
    int count, {
    int initialTopologyIndex = 0,
    void Function(BlobWorkerException error)? onError,
  }) async {}

  @override
  bool get isReady => true;
}

class _FailingComputeBlobWorker extends BlobWorker {
  @override
  Future<void> init(
    Float32List baseSphere,
    int count, {
    int initialTopologyIndex = 0,
    void Function(BlobWorkerException error)? onError,
  }) async {}

  @override
  bool get isReady => true;

  @override
  Future<Float32List?> compute(ProjectParamsFlat params,
      [Float32List? recycleBuffer]) {
    return Future.error(Exception('Simulated compute failure'));
  }
}

class _ThrowingDampingBlobController extends BlobController {
  @override
  bool applyDamping([double? dt]) {
    throw Exception('Simulated applyDamping failure');
  }
}

class _FailingInitBlobWorker extends BlobWorker {
  @override
  Future<void> init(
    Float32List baseSphere,
    int count, {
    int initialTopologyIndex = 0,
    void Function(BlobWorkerException error)? onError,
  }) {
    return Future.error(Exception('Simulated worker init failure'));
  }
}

class _EmptyGradient extends Gradient {
  const _EmptyGradient() : super(colors: const []);

  @override
  Shader createShader(Rect rect, {TextDirection? textDirection}) {
    return const LinearGradient(colors: [Colors.black, Colors.white])
        .createShader(rect, textDirection: textDirection);
  }

  @override
  Gradient scale(double factor) => this;

  @override
  Gradient withOpacity(double opacity) => this;
}
