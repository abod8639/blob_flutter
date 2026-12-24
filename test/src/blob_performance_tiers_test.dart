import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:blob_flutter/blob_flutter.dart';
import 'package:blob_flutter/src/interaction/blob_touch_manager.dart';
import 'package:blob_flutter/src/rendering/blob_painter.dart';
import 'package:blob_flutter/src/rendering/blob_particle_coordinator.dart';
import 'package:blob_flutter/src/rendering/blob_shader_coordinator.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _CountingCanvas implements Canvas {
  int drawRawPointsCalls = 0;

  @override
  void drawRawPoints(
    ui.PointMode pointMode,
    Float32List points,
    Paint paint,
  ) {
    drawRawPointsCalls++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  group('BlobPerformance 4-tier architecture', () {
    test('defines battery, low, high, quality with zero particle caps', () {
      const tiers = [
        BlobPerformance.battery,
        BlobPerformance.low,
        BlobPerformance.high,
        BlobPerformance.quality,
      ];

      for (final tier in tiers) {
        expect(tier.webMaxParticles, isNull);
        expect(tier.web?.maxParticles, isNull);
        expect(tier.resolve(isWeb: true).webMaxParticles, isNull);
        expect(tier.resolve(isWeb: false).webMaxParticles, isNull);
      }

      expect(const BlobStyle().performance, BlobPerformance.high);

      expect(BlobPerformance.battery.maxFrameRate, 30);
      expect(BlobPerformance.battery.depthSliceCount, 0);
      expect(BlobPerformance.battery.glowPasses, 0);
      expect(BlobPerformance.battery.lightingQuality, 0);

      expect(BlobPerformance.low.maxFrameRate, 60);
      expect(BlobPerformance.low.depthSliceCount, 4);
      expect(BlobPerformance.low.glowPasses, 1);
      expect(BlobPerformance.low.lightingQuality, 1);

      expect(BlobPerformance.high.maxFrameRate, isNull);
      expect(BlobPerformance.high.depthSliceCount, 12);
      expect(BlobPerformance.high.glowPasses, 2);
      expect(BlobPerformance.high.lightingQuality, 2);
      expect(BlobPerformance.high.temporalInterleaving, isFalse);
      expect(BlobPerformance.high.web?.temporalInterleaving, isTrue);

      expect(BlobPerformance.quality.maxFrameRate, isNull);
      expect(BlobPerformance.quality.depthSliceCount, 16);
      expect(BlobPerformance.quality.glowPasses, 3);
      expect(BlobPerformance.quality.lightingQuality, 3);
      expect(BlobPerformance.quality.temporalInterleaving, isFalse);
      expect(BlobPerformance.quality.web?.temporalInterleaving, isFalse);
    });

    test('never caps particleCount on Web unless developer explicitly sets cap',
        () {
      final prev = BlobController.debugOverrideIsWeb;
      BlobController.debugOverrideIsWeb = true;
      addTearDown(() => BlobController.debugOverrideIsWeb = prev);

      final ctrl = BlobController(
        style: const BlobStyle(
          shape: BlobShape(particleCount: 12000),
          performance: BlobPerformance.battery,
        ),
      );
      expect(ctrl.effectiveParticleCount, 12000);

      ctrl.performance = BlobPerformance.high.copyWith(
        web: const BlobPerformanceOverride(maxParticles: 4000),
      );
      expect(ctrl.effectiveParticleCount, 4000);
      ctrl.dispose();
    });
  });

  group('BlobPainter slice cache and tiered glow', () {
    test('reuses cached slices across double-buffered worker outputs', () {
      final bufA = Float32List(100 * 2);
      final bufB = Float32List(100 * 2);
      final painter = BlobPainter(
        positions: bufA,
        generation: 1,
        pointSize: 2.0,
        fallbackGradient: BlobColors.defaultGradient,
        enableGlow: false,
        enableDepthCueing: true,
        depthCueingFactor: 0.4,
        depthSliceCount: 12,
      );

      final canvas = _CountingCanvas();
      const size = Size(300, 300);

      painter.paint(canvas, size);
      expect(canvas.drawRawPointsCalls, 12);
      expect(painter.sliceCacheMisses, 1);

      painter.positions = bufB;
      painter.paint(canvas, size);
      expect(painter.sliceCacheMisses, 2);

      // Ping-pong back and forth: zero additional slice view allocations.
      for (int i = 0; i < 10; i++) {
        painter.positions = i.isEven ? bufA : bufB;
        painter.paint(canvas, size);
      }
      expect(painter.sliceCacheMisses, 2);
    });

    test('glowPasses controls concentric soft aura draw calls per tier', () {
      final pts = Float32List(20 * 2);
      const size = Size(200, 200);

      for (final entry in [(0, 1), (1, 2), (2, 3), (3, 4)]) {
        final canvas = _CountingCanvas();
        final painter = BlobPainter(
          positions: pts,
          generation: 1,
          pointSize: 2.0,
          fallbackGradient: BlobColors.defaultGradient,
          enableGlow: true,
          enableDepthCueing: false,
          depthSliceCount: 0,
          glowPasses: entry.$1,
        );
        painter.paint(canvas, size);
        expect(canvas.drawRawPointsCalls, entry.$2,
            reason: 'glowPasses=${entry.$1}');
      }
    });
  });

  group('Power & responsiveness optimizations', () {
    test('runtime gesture updates do not bump configRevision', () {
      final ctrl = BlobController(
        style: const BlobStyle(interaction: BlobInteraction.full),
      );
      final initialRev = ctrl.configRevision;

      ctrl.setDispersion(0.5);
      ctrl.zoomTo(1.5);
      ctrl.addRotationImpulse(const Offset(10, 5));
      expect(ctrl.configRevision, initialRev);

      ctrl.colors = BlobColors.solid(const Color(0xFF00BCD4));
      expect(ctrl.configRevision, greaterThan(initialRev));
      ctrl.dispose();
    });

    testWidgets('webTemporalInterleaving does not leak to native worker params',
        (tester) async {
      final prev = BlobController.debugOverrideIsWeb;
      BlobController.debugOverrideIsWeb = false;
      addTearDown(() => BlobController.debugOverrideIsWeb = prev);

      await tester.pumpWidget(const SizedBox());
      final context = tester.element(find.byType(SizedBox));

      final ctrl = BlobController(
        style: const BlobStyle(performance: BlobPerformance.high),
      );
      final coordinator = BlobParticleCoordinator();
      final touch = BlobTouchManager();

      final nativeParams = coordinator.buildWorkerParams(
        controller: ctrl,
        touchManager: touch,
        cachedSize: const Size(300, 300),
        time: 0.5,
        context: context,
      );
      expect(nativeParams.webTemporalInterleaving, isFalse);

      BlobController.debugOverrideIsWeb = true;
      final webParams = coordinator.buildWorkerParams(
        controller: ctrl,
        touchManager: touch,
        cachedSize: const Size(300, 300),
        time: 0.5,
        context: context,
      );
      expect(webParams.webTemporalInterleaving, isTrue);

      coordinator.dispose();
      ctrl.dispose();
    });

    test('hsvToRgb matches Flutter HSVColor.fromAHSV accurately', () {
      final buf = Float32List(4);
      for (double hue = 0; hue < 360; hue += 23.5) {
        BlobShaderCoordinator.hsvToRgb(hue, 0.85, 1.0, buf, 0);
        final expected = HSVColor.fromAHSV(1.0, hue, 0.85, 1.0).toColor();
        // Color stores 8-bit channels (max quantization diff = 1/255 ≈ 0.00392).
        expect(buf[0], closeTo(expected.r, 0.004));
        expect(buf[1], closeTo(expected.g, 0.004));
        expect(buf[2], closeTo(expected.b, 0.004));
        expect(buf[3], 1.0);
      }
    });

    test('inlined BlobMath loops produce finite projections for all noise types',
        () {
      const count = 128;
      final sphere = BlobMath.generateFibonacciSphere(count);
      final out = Float32List(count * 2);
      final emptyTouches = Float32List(0);

      for (final noise in BlobNoiseType.values) {
        out.fillRange(0, out.length, double.nan);
        BlobMath.projectParticles(
          count: count,
          radius: 100.0,
          blobiness: 1.0,
          dispersion: 0.0,
          rotationX: 0.25,
          rotationY: 0.5,
          time: 1.2,
          viewportWidth: 400.0,
          viewportHeight: 400.0,
          activeTouches: emptyTouches,
          baseSphere: sphere,
          projectedPoints: out,
          autoRotationSpeed: 0.5,
          noiseFrequency: 1.0,
          viewDistance: 2.0,
          noiseType: noise,
        );
        for (int i = 0; i < out.length; i++) {
          expect(out[i].isFinite, isTrue, reason: '$noise index $i');
        }
      }
    });
  });
}
