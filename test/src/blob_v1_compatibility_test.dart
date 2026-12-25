// ignore_for_file: deprecated_member_use_from_same_package
// ignore: deprecated_member_use
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:blob_flutter/blob_flutter.dart';
import 'package:blob_flutter/src/legacy/blob_deprecation.dart';

void main() {
  group('v1.1.0 Backward Compatibility Guarantees', () {
    test(
        'Default legacy widget getters maintain non-nullable types and 1.1.0 defaults',
        () {
      const widget = BlobFlutter();

      // Assert non-nullable assignment (compile-time type guarantee)
      final bool interactive = widget.interactive;
      final HitTestBehavior hitTestBehavior = widget.hitTestBehavior;
      final bool autoPauseOffscreen = widget.autoPauseOffscreen;
      final bool autoPauseOnAppBackground = widget.autoPauseOnAppBackground;
      final bool autoPauseOnRouteChange = widget.autoPauseOnRouteChange;
      final bool? autoPlay = widget.autoPlay;
      final int maxWebParticles = widget.maxWebParticles;
      final int particleCount = widget.particleCount;
      final double radius = widget.radius;
      final double pointSize = widget.pointSize;
      final double speed = widget.speed;
      final bool autoFit = widget.autoFit;
      final double radiusFactor = widget.radiusFactor;

      expect(interactive, isTrue);
      expect(hitTestBehavior, HitTestBehavior.translucent);
      expect(autoPauseOffscreen, isTrue);
      expect(autoPauseOnAppBackground, isTrue);
      expect(autoPauseOnRouteChange, isTrue);
      expect(autoPlay, isNull);
      expect(maxWebParticles, 3000);
      expect(particleCount, 5000);
      expect(radius, 150.0);
      expect(pointSize, 2.0);
      expect(speed, 1.0);
      expect(autoFit, isFalse);
      expect(radiusFactor, 0.85);
    });

    test(
        'BlobFlutter legacy getters reflect passed legacy constructor parameters',
        () {
      const widget = BlobFlutter(
        interactive: false,
        hitTestBehavior: HitTestBehavior.translucent,
        autoPauseOffscreen: false,
        autoPauseOnAppBackground: false,
        autoPauseOnRouteChange: false,
        autoPlay: true,
        maxWebParticles: 1200,
        particleCount: 1500,
        radius: 220.0,
        pointSize: 3.5,
        speed: 2.5,
        autoFit: true,
        radiusFactor: 0.90,
      );

      expect(widget.interactive, isFalse);
      expect(widget.hitTestBehavior, HitTestBehavior.translucent);
      expect(widget.autoPauseOffscreen, isFalse);
      expect(widget.autoPauseOnAppBackground, isFalse);
      expect(widget.autoPauseOnRouteChange, isFalse);
      expect(widget.autoPlay, isTrue);
      expect(widget.maxWebParticles, 1200);
      expect(widget.particleCount, 1500);
      expect(widget.radius, 220.0);
      expect(widget.pointSize, 3.5);
      expect(widget.speed, 2.5);
      expect(widget.autoFit, isTrue);
      expect(widget.radiusFactor, 0.90);
      expect(widget.effectiveStyle.performance.web?.maxParticles, 1200);
    });

    test('BlobController maxWebParticles clamps effectiveParticleCount on web',
        () {
      final controller = BlobController(
        particleCount: 5000,
        maxWebParticles: 2000,
      );

      try {
        expect(controller.particleCount, 5000);
        expect(controller.maxWebParticles, 2000);
        // On native (non-web), particleCount is not clamped
        expect(controller.effectiveParticleCount, 5000);

        // When web mode is active, particle count is clamped by maxWebParticles
        BlobController.debugOverrideIsWeb = true;
        expect(controller.effectiveParticleCount, 2000);

        // Update via setter
        controller.setMaxWebParticles(1500);
        expect(controller.maxWebParticles, 1500);
        expect(controller.effectiveParticleCount, 1500);

        // Update via property setter
        controller.maxWebParticles = 800;
        expect(controller.maxWebParticles, 800);
        expect(controller.effectiveParticleCount, 800);

        // Setting maxWebParticles above particleCount doesn't inflate count
        controller.setMaxWebParticles(10000);
        expect(controller.effectiveParticleCount, 5000);

        // Null maxWebParticles removes clamping
        controller.setMaxWebParticles(null);
        expect(controller.maxWebParticles, isNull);
        expect(controller.effectiveParticleCount, 5000);
      } finally {
        BlobController.debugOverrideIsWeb = false;
        controller.dispose();
      }
    });

    test(
        'BlobController class body directly exposes all deprecated methods and getters',
        () {
      final controller = BlobController();
      expect(controller.particleCount, 5000);
      expect(controller.radius, 150.0);
      expect(controller.speed, 1.0);
      expect(controller.tapScaleFactor, 0.4);
      expect(controller.touchRadiusFactor, 0.3);

      controller.setParticleCount(1200);
      expect(controller.particleCount, 1200);

      controller.setRadius(180.0);
      expect(controller.radius, 180.0);

      controller.setSpeed(1.8);
      expect(controller.speed, 1.8);

      controller.setTapScaleFactor(0.75);
      expect(controller.tapScaleFactor, 0.75);

      controller.setTouchRadiusFactor(0.5);
      expect(controller.touchRadiusFactor, 0.5);

      controller.dispose();
    });

    testWidgets('BlobFlutter accepts and runs with all v1.1.0 flat parameters',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BlobFlutter(
              key: const ValueKey('v1_blob'),
              pointSize: 2.0,
              particleCount: 500,
              noiseType: BlobNoiseType.harmonic,
              depthCueingFactor: 0.4,
              customNoise: null,
              autoFit: false,
              autoPauseOffscreen: true,
              autoPauseOnAppBackground: true,
              autoPauseOnRouteChange: true,
              autoPlay: false,
              colorAnimationSpeed: 1.0,
              dragRotation: false,
              enableDepthCueing: true,
              enableDepthSort: true,
              errorBuilder: (context, error) => const SizedBox(),
              gradient: const LinearGradient(colors: [Colors.blue, Colors.red]),
              hitTestBehavior: HitTestBehavior.translucent,
              hover: false,
              hoverRotation: false,
              interactive: true,
              isColorAnimated: true,
              isComplex: false,
              maxWebParticles: 2500,
              onError: (error, stack) {},
              pinchToScale: false,
              radius: 100.0,
              radiusFactor: 0.85,
              rotationX: 0.0,
              rotationY: 0.0,
              routeObserver: null,
              silentErrorLogging: true,
              speed: 1.0,
              tapScaleFactor: 0.4,
              testShaderAssetPath: null,
              touchRadiusFactor: 0.3,
              waveIntensity: 1.0,
              webTemporalInterleaving: true,
              workerFactory: null,
            ),
          ),
        ),
      );

      await tester.pump();
      expect(find.byKey(const ValueKey('v1_blob')), findsOneWidget);
      expect(find.byType(BlobFlutter), findsOneWidget);

      final widget = tester.widget<BlobFlutter>(find.byType(BlobFlutter));
      expect(widget.maxWebParticles, 2500);
      expect(widget.interactive, isTrue);
      expect(widget.hitTestBehavior, HitTestBehavior.translucent);
      expect(widget.autoPauseOffscreen, isTrue);
      expect(widget.autoPlay, isFalse);
    });

    test('BlobPerformance.copyWith preserves web maxParticles override', () {
      const perf = BlobPerformance(
        web: BlobPerformanceOverride(maxParticles: 1500),
      );
      expect(perf.web?.maxParticles, 1500);
      final copied = perf.copyWith(adaptive: true);
      expect(copied.web?.maxParticles, 1500);
      expect(copied.adaptive, isTrue);
    });

    test(
        'Every BlobFlutter legacy getter and BlobController legacy method works with debugDeprecationWarnings enabled',
        () {
      final previousEnabled = BlobFlutter.debugDeprecationWarnings;
      final previousLog = BlobDeprecation.debugLog;
      BlobDeprecation.debugReset();
      BlobDeprecation.debugLog = (_) {};
      BlobFlutter.debugDeprecationWarnings = true;

      try {
        double customFn(double px, double py, double pz, double f, double t,
                double b) =>
            1.0;

        final widget = BlobFlutter(
          particleCount: 1200,
          radius: 100.0,
          autoFit: true,
          radiusFactor: 0.75,
          enableDepthSort: false,
          enableDepthCueing: false,
          depthCueingFactor: 0.6,
          pointSize: 3.0,
          rotationX: 0.2,
          rotationY: 0.4,
          noiseType: BlobNoiseType.vortex,
          customNoise: customFn,
          gradient: const LinearGradient(colors: [Colors.red, Colors.blue]),
          isComplex: true,
          webTemporalInterleaving: false,
          maxWebParticles: 1800,
          autoPlay: false,
          autoPauseOffscreen: false,
          autoPauseOnAppBackground: false,
          autoPauseOnRouteChange: false,
          interactive: false,
          hitTestBehavior: HitTestBehavior.opaque,
        );

        expect(widget.particleCount, 1200);
        expect(widget.radius, 100.0);
        expect(widget.autoFit, isTrue);
        expect(widget.radiusFactor, 0.75);
        expect(widget.enableDepthSort, isFalse);
        expect(widget.enableDepthCueing, isFalse);
        expect(widget.depthCueingFactor, 0.6);
        expect(widget.pointSize, 3.0);
        expect(widget.rotationX, 0.2);
        expect(widget.rotationY, 0.4);
        expect(widget.noiseType, BlobNoiseType.vortex);
        expect(widget.customNoise, customFn);
        expect(widget.gradient, isA<LinearGradient>());
        expect(widget.isComplex, isTrue);
        expect(widget.webTemporalInterleaving, isFalse);
        expect(widget.maxWebParticles, 1800);
        expect(widget.autoPlay, isFalse);
        expect(widget.autoPauseOffscreen, isFalse);
        expect(widget.autoPauseOnAppBackground, isFalse);
        expect(widget.autoPauseOnRouteChange, isFalse);
        expect(widget.interactive, isFalse);
        expect(widget.hitTestBehavior, HitTestBehavior.opaque);
        expect(widget.speed, 1.0);
        // When interactive is false, effectiveStyle maps to BlobInteraction.none (sensitivity = 0.0).
        expect(widget.tapScaleFactor, 0.0);
        expect(const BlobFlutter().tapScaleFactor, 0.4);
        expect(widget.touchRadiusFactor, 0.3);
        expect(widget.isColorAnimated, isTrue);
        expect(widget.colorAnimationSpeed, 1.0);
        expect(widget.waveIntensity, 1.0);
        expect(widget.hover, isFalse);
        expect(widget.dragRotation, isFalse);
        expect(widget.hoverRotation, isFalse);
        expect(widget.pinchToScale, isFalse);

        final controller = BlobController(
          particleCount: 2000,
          radius: 120.0,
          pointSize: 2.5,
          speed: 1.5,
          autoFit: true,
          radiusFactor: 0.8,
          enableDepthSort: true,
          enableDepthCueing: true,
          depthCueingFactor: 0.5,
          isComplex: true,
          webTemporalInterleaving: true,
          maxWebParticles: 2500,
          blobiness: 1.2,
          dispersion: 0.3,
          noiseFrequency: 1.4,
          noiseType: BlobNoiseType.simplex,
          customNoise: customFn,
          rotationX: 0.1,
          rotationY: 0.2,
          isPaused: false,
        );

        controller.pause();
        expect(controller.isPaused, isTrue);
        controller.resume();
        expect(controller.isPaused, isFalse);
        controller.setIsPaused(true);
        expect(controller.isPaused, isTrue);
        controller.setIsPaused(false);

        controller.setParticleCount(3000);
        expect(controller.particleCount, 3000);
        controller.setAutoFit(false);
        expect(controller.autoFit, isFalse);
        controller.setRadiusFactor(0.9);
        expect(controller.radiusFactor, 0.9);
        controller.setEnableDepthSort(false);
        expect(controller.enableDepthSort, isFalse);
        controller.setEnableDepthCueing(false);
        expect(controller.enableDepthCueing, isFalse);
        controller.setDepthCueingFactor(0.25);
        expect(controller.depthCueingFactor, 0.25);
        controller.setIsComplex(false);
        expect(controller.isComplex, isFalse);
        controller.setWebTemporalInterleaving(false);
        expect(controller.webTemporalInterleaving, isFalse);
        controller.setMaxWebParticles(1500);
        expect(controller.maxWebParticles, 1500);
        controller.maxWebParticles = 1200;
        expect(controller.maxWebParticles, 1200);
        controller.setBlobiness(2.5);
        expect(controller.blobiness, 2.5);
        controller.setSpeed(3.0);
        expect(controller.speed, 3.0);
        controller.setRotationX(0.3);
        controller.setRotationY(0.4);
        expect(controller.rotationX, 0.3);
        expect(controller.rotationY, 0.4);
        controller.setRotation(x: 0.5, y: 0.6);
        expect(controller.baseRotationX, 0.5);
        expect(controller.baseRotationY, 0.6);
        controller.setDispersion(1.2);
        expect(controller.dispersion, 1.2);
        controller.setNoiseFrequency(2.2);
        expect(controller.noiseFrequency, 2.2);
        controller.setNoiseType(BlobNoiseType.cellular);
        expect(controller.noiseType, BlobNoiseType.cellular);
        controller.setCustomNoise(customFn, switchToCustom: true);
        expect(controller.noiseType, BlobNoiseType.custom);
        expect(controller.customNoise, customFn);
        controller.setIsRainbowMode(true);
        expect(controller.isRainbowMode, isTrue);
        controller.zoomIn(0.2);
        expect(controller.scale, closeTo(1.2, 0.001));
        controller.zoomOut(0.1);
        expect(controller.scale, closeTo(1.1, 0.001));
        controller.setScale(2.0);
        expect(controller.scale, 2.0);
        controller.setScaleLimits(minScale: 0.5, maxScale: 3.0);
        expect(controller.minScale, 0.5);
        expect(controller.maxScale, 3.0);
        controller.applyScaleFactor(2.0);
        expect(controller.scale, 3.0);
        controller.setCenterOffset(const Offset(10, 20));
        expect(controller.centerOffset, const Offset(10, 20));
        controller.setAlignment(Alignment.topLeft);
        expect(controller.alignment, Alignment.topLeft);
        controller.setPinchToScale(false);
        expect(controller.pinchToScale, isFalse);
        controller.setDampingFactor(0.8);
        expect(controller.dampingFactor, 0.8);
        controller.setAutoRotationSpeed(1.5);
        expect(controller.autoRotationSpeed, 1.5);
        controller.setViewDistance(3.0);
        expect(controller.viewDistance, 3.0);
        controller.setIsColorAnimated(false);
        expect(controller.isColorAnimated, isFalse);
        controller.setColorAnimationSpeed(2.0);
        expect(controller.colorAnimationSpeed, 2.0);
        controller.setWaveIntensity(2.5);
        expect(controller.waveIntensity, 2.5);
        controller.setGradient(
            const LinearGradient(colors: [Colors.green, Colors.yellow]));
        expect(controller.gradient, isA<LinearGradient>());
        controller.setHover(true);
        expect(controller.hover, isTrue);
        controller.setIsHoverEnabled(false);
        expect(controller.hover, isFalse);
        controller.setDragRotation(true);
        expect(controller.dragRotation, isTrue);
        controller.setHoverRotation(true);
        expect(controller.hoverRotation, isTrue);
        controller.addRotationImpulse(const Offset(10, 10));
        expect(controller.applyDamping(), isTrue);
        controller.resetAll();
        expect(controller.scale, 1.0);
        expect(controller.dispersion, 0.0);
        expect(controller.rotationX, 0.0);
        expect(controller.rotationY, 0.0);
        expect(controller.centerOffset, Offset.zero);

        controller.dispose();
      } finally {
        BlobFlutter.debugDeprecationWarnings = previousEnabled;
        BlobDeprecation.debugLog = previousLog;
        BlobDeprecation.debugReset();
      }
    });

    testWidgets(
        'silentErrorLogging: true suppresses FlutterError.reportError and onError accepts v1.1.0 nullable StackTrace signature',
        (tester) async {
      final controller = BlobController();
      final oldOnError = FlutterError.onError;
      FlutterErrorDetails? reported;
      FlutterError.onError = (details) {
        reported = details;
      };

      void v1OnErrorHandler(BlobFlutterException error, StackTrace? stack) {}

      try {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: BlobFlutter(
                controller: controller,
                radius: 100.0,
                silentErrorLogging: true,
                onError: v1OnErrorHandler,
              ),
            ),
          ),
        );

        expect(reported, isNull);
      } finally {
        FlutterError.onError = oldOnError;
        controller.dispose();
      }
    });

    testWidgets(
        'BlobFlutter updates owned controller dynamically when v1.1.0 flat parameters change',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: BlobFlutter(
              particleCount: 600,
              radius: 80.0,
              pointSize: 2.0,
              speed: 1.0,
              noiseType: BlobNoiseType.harmonic,
              autoPlay: false,
            ),
          ),
        ),
      );

      final state = tester.state<State<BlobFlutter>>(find.byType(BlobFlutter));
      final dynamic dynState = state;
      final BlobController owned = dynState.controller as BlobController;
      expect(owned.particleCount, 600);
      expect(owned.radius, 80.0);
      expect(owned.speed, 1.0);
      expect(owned.noiseType, BlobNoiseType.harmonic);
      expect(owned.isPaused, isTrue);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: BlobFlutter(
              particleCount: 900,
              radius: 120.0,
              pointSize: 3.5,
              speed: 2.2,
              noiseType: BlobNoiseType.vortex,
              isComplex: true,
              enableDepthSort: false,
              enableDepthCueing: false,
              depthCueingFactor: 0.7,
              maxWebParticles: 1500,
              autoPlay: true,
            ),
          ),
        ),
      );

      expect(owned.particleCount, 900);
      expect(owned.radius, 120.0);
      expect(owned.pointSize, 3.5);
      expect(owned.speed, 2.2);
      expect(owned.noiseType, BlobNoiseType.vortex);
      expect(owned.isComplex, isTrue);
      expect(owned.enableDepthSort, isFalse);
      expect(owned.enableDepthCueing, isFalse);
      expect(owned.depthCueingFactor, 0.7);
      expect(owned.maxWebParticles, 1500);
      expect(owned.isPaused, isFalse);
    });

    test(
        'effectiveStyle overrides radiusFactor on BlobSizeFit and creates web override when null',
        () {
      const widget = BlobFlutter(
        style: BlobStyle(
          shape: BlobShape.fill(fitFactor: 0.9),
          performance: BlobPerformance(web: null),
        ),
        radiusFactor: 0.65,
        webTemporalInterleaving: false,
        maxWebParticles: 1200,
      );

      final effective = widget.effectiveStyle;
      expect(effective.shape.size, isA<BlobSizeFit>());
      expect((effective.shape.size as BlobSizeFit).factor, 0.65);
      expect(effective.performance.web, isNotNull);
      expect(effective.performance.web!.temporalInterleaving, isFalse);
      expect(effective.performance.web!.maxParticles, 1200);
    });
  });
}
