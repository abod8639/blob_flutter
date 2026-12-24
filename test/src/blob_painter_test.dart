import 'dart:typed_data';
import 'dart:ui' as ui;
// ignore: unused_import
import 'package:blob_flutter/src/rendering/blob_color_compat.dart';
import 'package:blob_flutter/src/rendering/blob_painter.dart';
import 'package:blob_flutter/src/rendering/blob_shader_helper.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

const colorBlue = Color(0xFF2196F3);
const colorPurple = Color(0xFF9C27B0);
const colorRed = Color(0xFFF44336);
const colorYellow = Color(0xFFFFEB3B);
const colorBlack = Color(0xFF000000);
const colorCyan = Color(0xFF00BCD4);
const colorWhite = Color(0xFFFFFFFF);
const colorGreen = Color(0xFF4CAF50);

class _MockCanvas extends Fake implements Canvas {
  int drawRawPointsCallCount = 0;
  ui.PointMode? pointMode;
  Float32List? points;
  Paint? paint;
  final List<double> recordedStrokeWidths = [];
  final List<Color> recordedColors = [];

  @override
  void drawRawPoints(ui.PointMode pointMode, Float32List points, Paint paint) {
    drawRawPointsCallCount++;
    this.pointMode = pointMode;
    this.points = points;
    this.paint = paint;
    recordedStrokeWidths.add(paint.strokeWidth);
    recordedColors.add(paint.color);
  }
}

class _ThrowingGradient extends Fake implements Gradient {
  @override
  Shader createShader(Rect rect, {TextDirection? textDirection}) {
    throw Exception('Simulated createShader failure');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('BlobPainter Tests', () {
    test('initializes properties correctly', () {
      final positions = Float32List.fromList([1.0, 2.0]);
      const gradient = LinearGradient(colors: [colorBlue, colorPurple]);
      final painter = BlobPainter(
        positions: positions,
        generation: 5,
        pointSize: 3.5,
        fallbackGradient: gradient,
        fallbackColor: colorPurple,
      );

      expect(painter.positions, positions);
      expect(painter.generation, 5);
      expect(painter.pointSize, 3.5);
      expect(painter.fallbackGradient, gradient);
      expect(painter.fallbackColor, colorPurple);
      expect(painter.shader, isNull);
    });

    test('paint method skips when positions are empty', () {
      final canvas = _MockCanvas();
      final painter = BlobPainter(
        positions: Float32List(0),
        generation: 1,
        pointSize: 2.0,
        fallbackGradient: const LinearGradient(colors: [colorRed, colorBlue]),
        fallbackColor: colorRed,
      );
      painter.paint(canvas, Size.zero);
      expect(canvas.drawRawPointsCallCount, 0);
    });

    test(
        'paint method applies fallbackGradient native shader when shader is null',
        () {
      final canvas = _MockCanvas();
      final positions = Float32List.fromList([10.0, 20.0, 30.0, 40.0]);
      const gradient = LinearGradient(
        colors: [Color(0xFF4CAF50), Color(0xFF81C784)],
      );
      final painter = BlobPainter(
        positions: positions,
        generation: 1,
        pointSize: 3.0,
        fallbackGradient: gradient,
      );
      painter.paint(canvas, const Size(100.0, 100.0));

      expect(canvas.drawRawPointsCallCount, 1);
      expect(canvas.pointMode, ui.PointMode.points);
      expect(canvas.points, positions);
      expect(canvas.paint?.strokeWidth, 3.0);
      expect(canvas.paint?.strokeCap, StrokeCap.round);
      expect(canvas.paint?.isAntiAlias, true);
      expect(canvas.paint?.shader, isNotNull);
    });

    test(
        'shouldRepaint detects changes in generation, pointSize, and fallbackColor',
        () {
      final positions1 = Float32List(10);
      final positions2 = Float32List(10);
      const gradient = LinearGradient(colors: [colorRed, colorBlue]);

      final painterBase = BlobPainter(
        positions: positions1,
        generation: 1,
        pointSize: 2.0,
        fallbackGradient: gradient,
        fallbackColor: colorRed,
      );

      final painterIdentical = BlobPainter(
        positions: positions1,
        generation: 1,
        pointSize: 2.0,
        fallbackGradient: gradient,
        fallbackColor: colorRed,
      );

      final painterDiffGen = BlobPainter(
        positions: positions1,
        generation: 2,
        pointSize: 2.0,
        fallbackGradient: gradient,
        fallbackColor: colorRed,
      );

      final painterDiffSize = BlobPainter(
        positions: positions1,
        generation: 1,
        pointSize: 3.0,
        fallbackGradient: gradient,
        fallbackColor: colorRed,
      );

      final painterDiffColor = BlobPainter(
        positions: positions2,
        generation: 1,
        pointSize: 2.0,
        fallbackGradient: gradient,
        fallbackColor: colorBlue,
      );

      expect(painterBase.shouldRepaint(painterIdentical), false);
      expect(painterBase.shouldRepaint(painterDiffGen), true);
      expect(painterBase.shouldRepaint(painterDiffSize), true);
      expect(painterBase.shouldRepaint(painterDiffColor), true);
    });

    test(
        'paint method applies fallbackGradient native shader when shader is null',
        () {
      final canvas = _MockCanvas();
      final positions = Float32List.fromList([10.0, 20.0, 30.0, 40.0]);
      const gradient = LinearGradient(
        colors: [colorRed, colorYellow, colorBlue],
      );
      final painter = BlobPainter(
        positions: positions,
        generation: 1,
        pointSize: 3.0,
        fallbackColor: colorBlack,
        fallbackGradient: gradient,
      );
      painter.paint(canvas, const Size(100.0, 100.0));

      expect(canvas.drawRawPointsCallCount, 1);
      expect(canvas.paint?.shader, isNotNull);

      final painterSame = BlobPainter(
        positions: positions,
        generation: 1,
        pointSize: 3.0,
        fallbackColor: colorBlack,
        fallbackGradient: gradient,
      );
      expect(painter.shouldRepaint(painterSame), false);

      const diffGradient = LinearGradient(
        colors: [colorCyan, colorPurple],
      );
      final painterDiffGrad = BlobPainter(
        positions: positions,
        generation: 1,
        pointSize: 3.0,
        fallbackColor: colorBlack,
        fallbackGradient: diffGradient,
      );
      expect(painter.shouldRepaint(painterDiffGrad), true);
    });

    test('paint and shouldRepaint with real FragmentShader if available',
        () async {
      final program = await BlobShaderHelper.loadProgram();
      if (program != null) {
        final shader1 = program.fragmentShader();
        final shader2 = program.fragmentShader();

        final canvas = _MockCanvas();
        final positions = Float32List.fromList([10.0, 20.0]);
        final painterWithShader = BlobPainter(
          positions: positions,
          generation: 1,
          shader: shader1,
          pointSize: 4.0,
          fallbackGradient:
              const LinearGradient(colors: [colorWhite, colorBlack]),
          fallbackColor: colorWhite,
        );

        painterWithShader.paint(canvas, Size.zero);
        expect(canvas.drawRawPointsCallCount, 1);
        expect(canvas.paint?.shader, shader1);

        final painterDiffShader = BlobPainter(
          positions: positions,
          generation: 1,
          shader: shader2,
          pointSize: 4.0,
          fallbackGradient:
              const LinearGradient(colors: [colorWhite, colorBlack]),
          fallbackColor: colorWhite,
        );

        expect(painterWithShader.shouldRepaint(painterDiffShader), true);
      }
    });

    test(
        'paint method falls back to solid fallbackColor when fallbackGradient.createShader throws (L83-L84)',
        () {
      final canvas = _MockCanvas();
      final positions = Float32List.fromList([10.0, 20.0]);
      final painter = BlobPainter(
        positions: positions,
        generation: 1,
        pointSize: 3.0,
        fallbackGradient: _ThrowingGradient(),
        fallbackColor: const Color(0xFFFF9800),
      );

      painter.paint(canvas, const Size(100.0, 100.0));

      expect(canvas.drawRawPointsCallCount, 1);
      expect(canvas.paint?.shader, isNull);
      expect(
          canvas.paint?.color.toARGB32(), const Color(0xFFFF9800).toARGB32());
    });

    test(
        'paint method performs two-pass glow rendering when enableGlow is true and pointSize > 1.0 (L90-L97)',
        () {
      final canvas = _MockCanvas();
      final positions = Float32List.fromList([10.0, 20.0, 30.0, 40.0]);
      const gradient = LinearGradient(colors: [colorBlue, colorGreen]);
      final painter = BlobPainter(
        positions: positions,
        generation: 1,
        pointSize: 4.0,
        fallbackGradient: gradient,
        enableGlow: true,
      );

      painter.paint(canvas, const Size(100.0, 100.0));

      // Default high tier uses 2-layer soft glow aura + core = 3 passes.
      expect(canvas.drawRawPointsCallCount, 3);
      expect(canvas.recordedStrokeWidths.length, 3);
      expect(canvas.recordedStrokeWidths[0], closeTo(4.0 * 3.0, 0.001));
      expect(canvas.recordedColors[0].a, closeTo(0.06, 0.01));
      expect(canvas.recordedStrokeWidths[1], closeTo(4.0 * 1.8, 0.001));
      expect(canvas.recordedColors[1].a, closeTo(0.16, 0.01));
      expect(canvas.recordedStrokeWidths[2], 4.0);
      expect(canvas.recordedColors[2].toARGB32(),
          const Color(0xFF000000).toARGB32());
    });

    test(
        'paint method performs single pass when enableGlow is true but pointSize <= 1.0',
        () {
      final canvas = _MockCanvas();
      final positions = Float32List.fromList([10.0, 20.0]);
      const gradient = LinearGradient(colors: [colorBlue, colorGreen]);
      final painter = BlobPainter(
        positions: positions,
        generation: 1,
        pointSize: 1.0,
        fallbackGradient: gradient,
        enableGlow: true,
      );

      painter.paint(canvas, const Size(100.0, 100.0));

      expect(canvas.drawRawPointsCallCount, 1);
      expect(canvas.recordedStrokeWidths.length, 1);
      expect(canvas.recordedStrokeWidths[0], 1.0);
    });

    test(
        'shouldRepaint detects changes in centerOffset, radius, enableGlow, and blendMode',
        () {
      final positions = Float32List(10);
      const gradient = LinearGradient(colors: [colorRed, colorBlue]);
      final base = BlobPainter(
        positions: positions,
        generation: 1,
        pointSize: 2.0,
        fallbackGradient: gradient,
      );

      final diffOffset = BlobPainter(
        positions: positions,
        generation: 1,
        pointSize: 2.0,
        fallbackGradient: gradient,
        centerOffset: const Offset(10, 10),
      );
      expect(base.shouldRepaint(diffOffset), true);

      final diffRadius = BlobPainter(
        positions: positions,
        generation: 1,
        pointSize: 2.0,
        fallbackGradient: gradient,
        radius: 50.0,
      );
      expect(base.shouldRepaint(diffRadius), true);

      final diffGlow = BlobPainter(
        positions: positions,
        generation: 1,
        pointSize: 2.0,
        fallbackGradient: gradient,
        enableGlow: true,
      );
      expect(base.shouldRepaint(diffGlow), true);

      final diffBlend = BlobPainter(
        positions: positions,
        generation: 1,
        pointSize: 2.0,
        fallbackGradient: gradient,
        blendMode: BlendMode.screen,
      );
      expect(base.shouldRepaint(diffBlend), true);

      final diffDepthCueing = BlobPainter(
        positions: positions,
        generation: 1,
        pointSize: 2.0,
        fallbackGradient: gradient,
        enableDepthCueing: false,
      );
      expect(base.shouldRepaint(diffDepthCueing), true);

      final diffDepthCueingFactor = BlobPainter(
        positions: positions,
        generation: 1,
        pointSize: 2.0,
        fallbackGradient: gradient,
        depthCueingFactor: 0.8,
      );
      expect(base.shouldRepaint(diffDepthCueingFactor), true);
    });

    test(
        'paint method performs 4-slice depth-cueing rendering when enableDepthCueing is true',
        () {
      final canvas = _MockCanvas();
      // 8 points = 16 floats (>= 8 floats required for depth slicing)
      final positions = Float32List.fromList([
        10.0,
        10.0,
        20.0,
        20.0,
        30.0,
        30.0,
        40.0,
        40.0,
        50.0,
        50.0,
        60.0,
        60.0,
        70.0,
        70.0,
        80.0,
        80.0,
      ]);
      const gradient = LinearGradient(colors: [colorBlue, colorGreen]);
      final painter = BlobPainter(
        positions: positions,
        generation: 1,
        pointSize: 4.0,
        fallbackGradient: gradient,
        enableDepthCueing: true,
        depthCueingFactor: 0.5,
      );

      painter.paint(canvas, const Size(100.0, 100.0));

      // Default depthSliceCount (12) clamped to totalPoints (8) = 8 slices
      expect(canvas.drawRawPointsCallCount, 8);
      expect(canvas.recordedStrokeWidths.length, 8);

      // Farthest slice stroke width should be smaller than nearest slice stroke width
      expect(canvas.recordedStrokeWidths[0] < canvas.recordedStrokeWidths[7],
          true);
    });

    test('paint method performs single pass when enableDepthCueing is false',
        () {
      final canvas = _MockCanvas();
      final positions = Float32List.fromList([
        10.0,
        10.0,
        20.0,
        20.0,
        30.0,
        30.0,
        40.0,
        40.0,
        50.0,
        50.0,
        60.0,
        60.0,
        70.0,
        70.0,
        80.0,
        80.0,
      ]);
      const gradient = LinearGradient(colors: [colorBlue, colorGreen]);
      final painter = BlobPainter(
        positions: positions,
        generation: 1,
        pointSize: 4.0,
        fallbackGradient: gradient,
        enableDepthCueing: false,
      );

      painter.paint(canvas, const Size(100.0, 100.0));

      expect(canvas.drawRawPointsCallCount, 1);
      expect(canvas.recordedStrokeWidths[0], 4.0);
    });

    test(
        'paint method performs depth-cueing two-pass glow rendering when activeShader is not null (L128-L134, L136, L143-L145)',
        () {
      final canvas = _MockCanvas();
      final positions = Float32List.fromList([
        10.0,
        10.0,
        20.0,
        20.0,
        30.0,
        30.0,
        40.0,
        40.0,
        50.0,
        50.0,
        60.0,
        60.0,
        70.0,
        70.0,
        80.0,
        80.0,
      ]);
      const gradient = LinearGradient(colors: [colorBlue, colorGreen]);
      final painter = BlobPainter(
        positions: positions,
        generation: 1,
        pointSize: 4.0,
        fallbackGradient: gradient,
        enableDepthCueing: true,
        depthCueingFactor: 0.5,
        enableGlow: true,
      );

      painter.paint(canvas, const Size(100.0, 100.0));

      // 8 slices * 3 passes (2 glow + core) = 24 calls
      expect(canvas.drawRawPointsCallCount, 24);
      expect(canvas.recordedStrokeWidths.length, 24);
      expect(canvas.recordedColors.length, 24);

      for (int s = 0; s < 8; s++) {
        final int outerIndex = s * 3;
        final int innerIndex = s * 3 + 1;
        final int coreIndex = s * 3 + 2;

        final double expectedAlpha = painter.depthOpacity((s + 0.5) / 8);
        expect(
            canvas.recordedColors[coreIndex].a, closeTo(expectedAlpha, 0.01));
        expect(canvas.recordedColors[outerIndex].a,
            closeTo(expectedAlpha * 0.06, 0.01));
        expect(canvas.recordedColors[innerIndex].a,
            closeTo(expectedAlpha * 0.16, 0.01));

        expect(
          canvas.recordedStrokeWidths[outerIndex],
          closeTo(canvas.recordedStrokeWidths[coreIndex] * 3.0, 0.001),
        );
        expect(
          canvas.recordedStrokeWidths[innerIndex],
          closeTo(canvas.recordedStrokeWidths[coreIndex] * 1.8, 0.001),
        );
      }

      // Slices increase in stroke width from farthest to nearest
      expect(canvas.recordedStrokeWidths[2] < canvas.recordedStrokeWidths[23],
          true);
    });

    test(
        'paint method performs depth-cueing two-pass glow with slice alpha factors when activeShader is null (L121-L125, L128-L130, L134, L136-L142, L145)',
        () {
      final canvas = _MockCanvas();
      final positions = Float32List.fromList([
        10.0,
        10.0,
        20.0,
        20.0,
        30.0,
        30.0,
        40.0,
        40.0,
        50.0,
        50.0,
        60.0,
        60.0,
        70.0,
        70.0,
        80.0,
        80.0,
      ]);
      final painter = BlobPainter(
        positions: positions,
        generation: 1,
        pointSize: 4.0,
        fallbackGradient: _ThrowingGradient(),
        fallbackColor: const Color(0xFF112233),
        enableDepthCueing: true,
        depthCueingFactor: 0.5,
        enableGlow: true,
      );

      painter.paint(canvas, const Size(100.0, 100.0));

      // 8 slices * 3 passes (2 glow + core) = 24 calls
      expect(canvas.drawRawPointsCallCount, 24);
      expect(canvas.recordedStrokeWidths.length, 24);
      expect(canvas.recordedColors.length, 24);

      for (int s = 0; s < 8; s++) {
        final int outerIndex = s * 3;
        final int innerIndex = s * 3 + 1;
        final int coreIndex = s * 3 + 2;

        final double expectedAlpha = painter.depthOpacity((s + 0.5) / 8);
        expect(canvas.recordedColors[outerIndex].a,
            closeTo(expectedAlpha * 0.06, 0.01));
        expect(canvas.recordedColors[innerIndex].a,
            closeTo(expectedAlpha * 0.16, 0.01));
        expect(
            canvas.recordedColors[coreIndex].a, closeTo(expectedAlpha, 0.01));

        expect(
          canvas.recordedStrokeWidths[outerIndex],
          closeTo(canvas.recordedStrokeWidths[coreIndex] * 3.0, 0.001),
        );
        expect(
          canvas.recordedStrokeWidths[innerIndex],
          closeTo(canvas.recordedStrokeWidths[coreIndex] * 1.8, 0.001),
        );
      }

      // Core alpha rises from the farthest slice to the nearest one.
      expect(canvas.recordedColors[2].a < canvas.recordedColors[23].a, true);
    });

    test(
        'paint method performs depth-cueing single-pass with slice alpha when activeShader is null and enableGlow is false (L121-L125)',
        () {
      final canvas = _MockCanvas();
      final positions = Float32List.fromList([
        10.0,
        10.0,
        20.0,
        20.0,
        30.0,
        30.0,
        40.0,
        40.0,
        50.0,
        50.0,
        60.0,
        60.0,
        70.0,
        70.0,
        80.0,
        80.0,
      ]);
      final painter = BlobPainter(
        positions: positions,
        generation: 1,
        pointSize: 4.0,
        fallbackGradient: _ThrowingGradient(),
        fallbackColor: const Color(0xFF112233),
        enableDepthCueing: true,
        depthCueingFactor: 0.5,
        enableGlow: false,
      );

      painter.paint(canvas, const Size(100.0, 100.0));

      expect(canvas.drawRawPointsCallCount, 8);
      expect(canvas.recordedColors.length, 8);

      for (int s = 0; s < 8; s++) {
        final double expectedAlpha = painter.depthOpacity((s + 0.5) / 8);
        expect(canvas.recordedColors[s].a, closeTo(expectedAlpha, 0.01));
      }
    });

    test(
        'paint method performs depth-cueing single-pass when enableGlow is true but slicePointSize <= 1.0',
        () {
      final canvas = _MockCanvas();
      final positions = Float32List.fromList([
        10.0,
        10.0,
        20.0,
        20.0,
        30.0,
        30.0,
        40.0,
        40.0,
        50.0,
        50.0,
        60.0,
        60.0,
        70.0,
        70.0,
        80.0,
        80.0,
      ]);
      const gradient = LinearGradient(colors: [colorBlue, colorGreen]);
      final painter = BlobPainter(
        positions: positions,
        generation: 1,
        pointSize: 0.5,
        fallbackGradient: gradient,
        enableDepthCueing: true,
        depthCueingFactor: 0.5,
        enableGlow: true,
      );

      painter.paint(canvas, const Size(100.0, 100.0));

      // Slice point size clamped to <= 1.0, so single pass per slice (8 slices)
      expect(canvas.drawRawPointsCallCount, 8);
      expect(canvas.recordedStrokeWidths.length, 8);
      for (final width in canvas.recordedStrokeWidths) {
        expect(width <= 1.0, true);
      }
    });

    group('depth model', () {
      BlobPainter build({double factor = 0.4, double camera = 2.0}) =>
          BlobPainter(
            positions: Float32List(0),
            generation: 0,
            pointSize: 2.0,
            fallbackGradient:
                const LinearGradient(colors: [colorBlue, colorGreen]),
            depthCueingFactor: factor,
            cameraDistance: camera,
          );

      test('size follows camera perspective at full strength', () {
        final painter = build(factor: 1.0, camera: 2.0);
        // Centre of the blob (z = 0) keeps its size.
        expect(painter.depthSizeScale(0.5), closeTo(1.0, 1e-9));
        // Front (z = -1) and back (z = +1): 2 / (2 - 1) and 2 / (2 + 1).
        expect(painter.depthSizeScale(1.0), closeTo(2.0, 1e-9));
        expect(painter.depthSizeScale(0.0), closeTo(2.0 / 3.0, 1e-9));
      });

      test('weaker depth and a farther camera flatten the size range', () {
        double range(BlobPainter p) =>
            p.depthSizeScale(1.0) / p.depthSizeScale(0.0);
        expect(range(build(factor: 0.4)), lessThan(range(build(factor: 1.0))));
        expect(range(build(camera: 5.0)), lessThan(range(build(camera: 2.0))));
      });

      test('the back fades smoothly while the front stays opaque', () {
        final painter = build(factor: 1.0);
        expect(painter.depthOpacity(1.0), closeTo(1.0, 1e-9));
        expect(painter.depthOpacity(0.0), closeTo(0.2, 1e-9));
        double previous = 0.0;
        for (int i = 0; i <= 10; i++) {
          final double alpha = painter.depthOpacity(i / 10);
          expect(alpha, greaterThan(previous));
          previous = alpha;
        }
      });

      test('large buffers are drawn in 12 graded layers by default', () {
        final canvas = _MockCanvas();
        final painter = build(factor: 0.6)..positions = Float32List(512 * 2);
        painter.paint(canvas, const Size(100, 100));
        expect(canvas.drawRawPointsCallCount, 12);
        for (int i = 1; i < 12; i++) {
          expect(canvas.recordedStrokeWidths[i],
              greaterThan(canvas.recordedStrokeWidths[i - 1]));
          expect(canvas.recordedColors[i].a,
              greaterThan(canvas.recordedColors[i - 1].a));
        }
      });

      test('tiny point sizes never throw or grow past their own size', () {
        final canvas = _MockCanvas();
        final painter = build(factor: 1.0)
          ..pointSize = 0.2
          ..positions = Float32List(16);
        painter.paint(canvas, const Size(100, 100));
        expect(canvas.recordedStrokeWidths.first, closeTo(0.2, 1e-6));
      });

      test('cameraDistance triggers a repaint', () {
        expect(build().shouldRepaint(build(camera: 3.0)), true);
      });
    });
  });
}
