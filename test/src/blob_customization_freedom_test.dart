import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:blob_flutter/blob_flutter.dart';
import 'package:blob_flutter/src/rendering/blob_painter.dart';
import 'package:blob_flutter/src/rendering/blob_shader_helper.dart';
import 'package:blob_flutter/src/workers/blob_compute_params.dart';
import 'package:blob_flutter/src/workers/blob_worker_web.dart' as web_worker;
import 'package:flutter/gestures.dart';
// ignore: deprecated_member_use
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Visual Freedom: BlobParticleShape, glow, opacity, rimLight', () {
    test('BlobShape supports particleShape in constructor, copyWith, lerp, equality', () {
      const a = BlobShape(particleShape: BlobParticleShape.square);
      const b = BlobShape.fill(particleShape: BlobParticleShape.lines);
      expect(a.particleShape, BlobParticleShape.square);
      expect(b.particleShape, BlobParticleShape.lines);
      expect(a, isNot(equals(const BlobShape())));
      expect(a.copyWith(particleShape: BlobParticleShape.circle).particleShape,
          BlobParticleShape.circle);
      expect(BlobShape.lerp(a, b, 0.2).particleShape, BlobParticleShape.square);
      expect(BlobShape.lerp(a, b, 0.8).particleShape, BlobParticleShape.lines);
    });

    test('BlobColors supports glow, opacity, and rimLight across constructors and lerp', () {
      const a = BlobColors(
        glow: true,
        opacity: 0.4,
        rimLight: 1.2,
      );
      const b = BlobColors.linear(
        [Colors.cyan, Colors.purple],
        glow: false,
        opacity: 1.0,
        rimLight: 0.0,
      );
      final radial = BlobColors.radial(
        [Colors.red, Colors.blue],
        glow: true,
        opacity: 0.7,
        rimLight: 0.8,
      );
      final sweep = BlobColors.sweep(
        [Colors.green, Colors.yellow],
        glow: true,
        opacity: 0.9,
        rimLight: 0.5,
      );
      const solid = BlobColors.solid(
        Colors.white,
        glow: true,
        opacity: 0.5,
        rimLight: 1.0,
      );
      const rainbow = BlobColors.rainbow(
        glow: true,
        opacity: 0.6,
        rimLight: 1.5,
      );

      expect(a.glow, isTrue);
      expect(a.opacity, 0.4);
      expect(a.rimLight, 1.2);
      expect(radial.glow, isTrue);
      expect(sweep.rimLight, 0.5);
      expect(solid.opacity, 0.5);
      expect(rainbow.copyWith(opacity: 0.8).opacity, 0.8);
      expect(rainbow.copyWith(opacity: 0.8).isRainbow, isTrue);

      final mid = BlobColors.lerp(a, b, 0.5);
      expect(mid.opacity, closeTo(0.7, 0.001));
      expect(mid.rimLight, closeTo(0.6, 0.001));
      expect(mid.glow, isFalse);

      expect(a, isNot(equals(a.copyWith(glow: false))));
      expect(a, isNot(equals(a.copyWith(opacity: 0.9))));
      expect(a, isNot(equals(a.copyWith(rimLight: 0.1))));
    });

    test('BlobColors asserts opacity in [0, 1] and rimLight in [0, 2]', () {
      expect(() => BlobColors(opacity: -0.1), throwsA(isA<AssertionError>()));
      expect(() => BlobColors(opacity: 1.1), throwsA(isA<AssertionError>()));
      expect(() => BlobColors(rimLight: -0.1), throwsA(isA<AssertionError>()));
      expect(() => BlobColors(rimLight: 2.1), throwsA(isA<AssertionError>()));
    });

    test('BlobPainter renders square, odd-count lines, glow, and zero opacity safely', () {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      // 5 points (odd) to ensure PointMode.lines safely drops the trailing point
      final positions = Float32List.fromList([
        10, 10, 20, 20, 30, 30, 40, 40, 50, 50,
      ]);

      final painter = BlobPainter(
        positions: positions,
        generation: 1,
        pointSize: 3.0,
        fallbackGradient: const LinearGradient(colors: [Colors.cyan, Colors.pink]),
        particleShape: BlobParticleShape.square,
        enableGlow: true,
        opacity: 0.6,
        enableDepthCueing: false,
      );
      painter.paint(canvas, const Size(100, 100));
      expect(painter.paintInstance.strokeCap, StrokeCap.square);

      painter.particleShape = BlobParticleShape.lines;
      painter.paint(canvas, const Size(100, 100));
      expect(painter.paintInstance.strokeCap, StrokeCap.round);

      painter.opacity = 0.0;
      painter.paint(canvas, const Size(100, 100));

      expect(
        painter.shouldRepaint(
          BlobPainter(
            positions: positions,
            generation: 1,
            pointSize: 3.0,
            fallbackGradient: painter.fallbackGradient,
            particleShape: BlobParticleShape.circle,
          ),
        ),
        isTrue,
      );
      recorder.endRecording();
    });

    test('BlobShaderHelper.loadProgram compiles updated blob.frag with rimLight uniform', () async {
      final program = await BlobShaderHelper.loadProgram();
      if (program != null) {
        final shader = program.fragmentShader();
        BlobShaderHelper.pushStaticUniforms(
          shader: shader,
          size: const Size(200, 200),
          gradient: const LinearGradient(colors: [Colors.blue, Colors.purple]),
          isColorAnimated: true,
          colorAnimationSpeed: 1.0,
          waveIntensity: 1.0,
          rimLight: 1.2,
        );
      }
    });
  });

  group('Interaction & Physics Freedom: BlobTouchMode, stickyDrag, Wheel Zoom', () {
    test('BlobInteraction supports touchMode and stickyDrag in copyWith, lerp, equality', () {
      const a = BlobInteraction(
        touchMode: BlobTouchMode.attract,
        stickyDrag: true,
      );
      const b = BlobInteraction(
        touchMode: BlobTouchMode.swirl,
        stickyDrag: false,
      );
      expect(a.touchMode, BlobTouchMode.attract);
      expect(a.stickyDrag, isTrue);
      expect(a, isNot(equals(b)));
      expect(a.copyWith(touchMode: BlobTouchMode.swirl).touchMode,
          BlobTouchMode.swirl);
      expect(BlobInteraction.lerp(a, b, 0.2).touchMode, BlobTouchMode.attract);
      expect(BlobInteraction.lerp(a, b, 0.8).stickyDrag, isFalse);
    });

    test('BlobMath.projectParticles applies repel, attract, and swirl touch modes distinctly', () {
      const count = 40;
      final sphere = BlobMath.generateTopology(BlobTopology.sphere, count);
      final baseOut = Float32List(count * 2);
      final repelOut = Float32List(count * 2);
      final attractOut = Float32List(count * 2);
      final swirlOut = Float32List(count * 2);
      final pointer = Float32List.fromList([150.0, 150.0]);

      void run(BlobTouchMode mode, double dispersion, Float32List out,
          {BlobNoiseType noiseType = BlobNoiseType.harmonic}) {
        BlobMath.projectParticles(
          count: count,
          radius: 100.0,
          blobiness: 0.0,
          dispersion: dispersion,
          rotationX: 0.0,
          rotationY: 0.0,
          time: 0.0,
          viewportWidth: 300.0,
          viewportHeight: 300.0,
          activeTouches: dispersion > 0 ? pointer : Float32List(0),
          baseSphere: sphere,
          projectedPoints: out,
          autoRotationSpeed: 0.0,
          noiseFrequency: 1.0,
          viewDistance: 2.0,
          noiseType: noiseType,
          touchRadiusFactor: 1.5,
          touchMode: mode,
        );
      }

      run(BlobTouchMode.repel, 0.0, baseOut);
      run(BlobTouchMode.repel, 0.8, repelOut);
      run(BlobTouchMode.attract, 0.8, attractOut);
      run(BlobTouchMode.swirl, 0.8, swirlOut);

      double totalDist(Float32List pts) {
        double sum = 0.0;
        for (int i = 0; i < count; i++) {
          final dx = pts[i * 2] - 150.0;
          final dy = pts[i * 2 + 1] - 150.0;
          sum += math.sqrt(dx * dx + dy * dy);
        }
        return sum;
      }

      final baseDist = totalDist(baseOut);
      final repelDist = totalDist(repelOut);
      final attractDist = totalDist(attractOut);

      expect(repelDist, greaterThan(baseDist));
      expect(attractDist, lessThan(baseDist));
      expect(swirlOut, isNot(equals(baseOut)));
      expect(swirlOut, isNot(equals(attractOut)));

      // Also verify wave carpet path with attract & swirl
      run(BlobTouchMode.attract, 0.8, attractOut, noiseType: BlobNoiseType.wave);
      run(BlobTouchMode.swirl, 0.8, swirlOut, noiseType: BlobNoiseType.wave);
      expect(attractOut.every((v) => v.isFinite), isTrue);
      expect(swirlOut.every((v) => v.isFinite), isTrue);
    });

    test('ProjectParamsFlat and Workers preserve touchModeIndex', () async {
      const count = 24;
      final sphere = BlobMath.generateTopology(BlobTopology.sphere, count);
      final params = ProjectParamsFlat(
        count: count,
        radius: 80.0,
        blobiness: 0.0,
        dispersion: 0.8,
        rotationX: 0.0,
        rotationY: 0.0,
        time: 0.0,
        viewportWidth: 200.0,
        viewportHeight: 200.0,
        encodedTouches: Float32List.fromList([100.0, 100.0]),
        autoRotationSpeed: 0.0,
        noiseFrequency: 1.0,
        viewDistance: 2.0,
        noiseTypeIndex: BlobNoiseType.harmonic.index,
        touchRadiusFactor: 1.5,
        touchModeIndex: BlobTouchMode.attract.index,
        enableDepthSort: false,
      );

      final msg = params.toMessage(List<Object?>.filled(24, null));
      expect(ProjectParamsFlat.fromMessage(msg).touchModeIndex,
          BlobTouchMode.attract.index);

      final native = BlobWorker();
      final web = web_worker.BlobWorker();
      await native.init(sphere, count);
      await web.init(sphere, count);
      try {
        final nativePts = await native.compute(params);
        final webPts = await web.compute(params);
        expect(nativePts, isNotNull);
        expect(webPts, isNotNull);
        for (int i = 0; i < count * 2; i++) {
          expect(nativePts![i], closeTo(webPts![i], 0.001));
        }
      } finally {
        native.dispose();
        web.dispose();
      }
    });

    test('BlobController stickyDrag retains rotated orientation after damping settles', () {
      final springController = BlobController(
        style: const BlobStyle(
          interaction: BlobInteraction(
            gestures: {BlobGesture.rotate},
            stickyDrag: false,
          ),
        ),
      );
      springController.addRotationImpulse(const Offset(100, 50));
      while (springController.applyDamping(1 / 60)) {}
      expect(springController.rotationX, closeTo(0.0, 0.0001));
      expect(springController.rotationY, closeTo(0.0, 0.0001));
      springController.dispose();

      final stickyController = BlobController(
        style: const BlobStyle(
          interaction: BlobInteraction(
            gestures: {BlobGesture.rotate},
            stickyDrag: true,
          ),
        ),
      );
      stickyController.addRotationImpulse(const Offset(100, 50));
      while (stickyController.applyDamping(1 / 60)) {}
      expect(stickyController.rotationX, greaterThan(0.25));
      expect(stickyController.rotationY, greaterThan(0.50));

      stickyController.resetRotation();
      expect(stickyController.rotationX, 0.0);
      expect(stickyController.rotationY, 0.0);
      stickyController.dispose();
    });

    testWidgets('Mouse scroll wheel zooms when BlobGesture.zoom is enabled', (tester) async {
      final controller = BlobController(
        style: const BlobStyle(
          interaction: BlobInteraction(gestures: {BlobGesture.zoom}),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 200,
                height: 200,
                child: BlobFlutter.controlled(controller: controller),
              ),
            ),
          ),
        ),
      );

      final center = tester.getCenter(find.byType(BlobFlutter));
      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(pointer.hover(center));
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, -200)));
      await tester.pump();
      expect(controller.scale, greaterThan(1.0));

      final zoomedIn = controller.scale;
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, 300)));
      await tester.pump();
      expect(controller.scale, lessThan(zoomedIn));

      controller.dispose();
    });

    testWidgets('BlobFlutter declarative style updates preserve and rebase new visual/interaction fields', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: BlobFlutter(
              style: BlobStyle(
                shape: BlobShape(
                  particleCount: 120,
                  particleShape: BlobParticleShape.square,
                ),
                colors: BlobColors(
                  glow: true,
                  opacity: 0.75,
                  rimLight: 1.1,
                ),
                interaction: BlobInteraction(
                  touchMode: BlobTouchMode.swirl,
                  stickyDrag: true,
                ),
              ),
            ),
          ),
        ),
      );

      final state = tester.state<State<BlobFlutter>>(find.byType(BlobFlutter));
      final BlobController owned = (state as dynamic).controller as BlobController;
      expect(owned.particleShape, BlobParticleShape.square);
      expect(owned.glow, isTrue);
      expect(owned.opacity, 0.75);
      expect(owned.rimLight, 1.1);
      expect(owned.touchMode, BlobTouchMode.swirl);
      expect(owned.stickyDrag, isTrue);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: BlobFlutter(
              style: BlobStyle(
                shape: BlobShape(
                  particleCount: 120,
                  particleShape: BlobParticleShape.lines,
                ),
                colors: BlobColors(
                  glow: false,
                  opacity: 0.5,
                  rimLight: 0.4,
                ),
                interaction: BlobInteraction(
                  touchMode: BlobTouchMode.attract,
                  stickyDrag: false,
                ),
              ),
            ),
          ),
        ),
      );

      expect(owned.particleShape, BlobParticleShape.lines);
      expect(owned.glow, isFalse);
      expect(owned.opacity, 0.5);
      expect(owned.rimLight, 0.4);
      expect(owned.touchMode, BlobTouchMode.attract);
      expect(owned.stickyDrag, isFalse);
    });
  });
}
