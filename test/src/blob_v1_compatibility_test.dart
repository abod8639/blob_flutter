import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:blob_flutter/blob_flutter.dart';

void main() {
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
            maxWebParticles: 3000,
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
  });
}

