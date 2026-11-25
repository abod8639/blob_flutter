// ignore: deprecated_member_use
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:blob_flutter/blob_flutter.dart';

void main() {
  group('v1.1.0 Backward Compatibility Guarantees', () {
    test('Default legacy widget getters maintain non-nullable types and 1.1.0 defaults', () {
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

    test('BlobFlutter legacy getters reflect passed legacy constructor parameters', () {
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
      expect(widget.effectiveStyle.performance.webMaxParticles, 1200);
    });

    test('BlobController maxWebParticles clamps effectiveParticleCount on web', () {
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

    test('BlobController class body directly exposes all deprecated methods and getters', () {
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

    test('BlobPerformance.copyWith preserves webMaxParticles with web override', () {
      const perf = BlobPerformance(
        web: BlobPerformanceOverride(maxParticles: 1500),
      );
      expect(perf.webMaxParticles, 1500);
      final copied = perf.copyWith(adaptive: true);
      expect(copied.webMaxParticles, 1500);
      expect(copied.adaptive, isTrue);
    });
  });
}
