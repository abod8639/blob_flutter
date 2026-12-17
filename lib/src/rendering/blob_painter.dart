import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

// ignore: unused_import
import 'blob_color_compat.dart';
import '../style/blob_shape.dart' show BlobParticleShape;

/// High-performance painter that draws all blob particles in a single draw call
/// using [Canvas.drawRawPoints].
///
/// Receives a flat [Float32List] of (x, y) pairs and renders them as round
/// points with an optional [ui.FragmentShader] for GPU-side coloring.
///
/// When a [repaint] listenable is supplied, a single painter instance can be
/// kept for the widget's lifetime: its fields are updated in place each frame
/// and the listenable triggers the repaint, so no widgets are rebuilt and no
/// painter is allocated per frame.
class BlobPainter extends CustomPainter {
  Float32List positions;
  ui.FragmentShader? shader;
  double pointSize;
  Gradient fallbackGradient;
  Color fallbackColor;
  Offset centerOffset;
  double? radius;
  bool enableGlow;
  BlobParticleShape particleShape;
  double opacity;
  BlendMode blendMode;
  bool enableDepthCueing;
  double depthCueingFactor;

  /// Camera distance in sphere radii, used to size particles by depth with
  /// the same perspective as their positions.
  double cameraDistance;

  /// Frame counter used for efficient [shouldRepaint] comparison — we repaint
  /// only when the generation changes, not on every parent rebuild (ARCH-05 fix).
  int generation;

  // ── Instance Paint ──────────────────────────────────────────────────────────
  /// Encapsulated [Paint] instance dedicated to this painter/widget instance.
  ///
  /// Prevents state leakage, color bleeding, and race conditions between multiple
  /// concurrent [BlobFlutter] widgets rendered on the same screen.
  final Paint _paint;

  /// Exposes the [Paint] instance for testing and introspection.
  @visibleForTesting
  Paint get paintInstance => _paint;

  BlobPainter({
    required this.positions,
    required this.generation,
    this.shader,
    required this.pointSize,
    required this.fallbackGradient,
    this.fallbackColor = const Color(0xFF448AFF),
    this.centerOffset = Offset.zero,
    this.radius,
    this.enableGlow = false,
    this.particleShape = BlobParticleShape.circle,
    this.opacity = 1.0,
    this.blendMode = BlendMode.srcOver,
    this.enableDepthCueing = true,
    this.depthCueingFactor = 0.4,
    this.cameraDistance = 2.0,
    Paint? paint,
    super.repaint,
  }) : _paint = paint ??
            (Paint()
              ..strokeCap = StrokeCap.round
              ..isAntiAlias = true);

  @override
  void paint(Canvas canvas, Size size) {
    final double clampedOpacity = opacity.clamp(0.0, 1.0);
    if (positions.isEmpty || clampedOpacity <= 0.0) return;

    _paint.strokeWidth = pointSize;
    _paint.strokeCap = particleShape == BlobParticleShape.square
        ? StrokeCap.square
        : StrokeCap.round;
    _paint.blendMode = blendMode;
    final ui.PointMode pointMode = particleShape == BlobParticleShape.lines
        ? ui.PointMode.lines
        : ui.PointMode.points;

    if (shader != null) {
      _paint.shader = shader;
      _paint.color = const Color(0xFF000000);
    } else {
      // Primary fallback: Render complete native GPU gradient via Canvas engine
      final rect = (size.isEmpty || !size.isFinite)
          ? Rect.fromLTWH(0, 0, pointSize, pointSize)
          : (radius != null && radius! > 0
              ? Rect.fromCircle(
                  center: Offset(
                    size.width / 2.0 + centerOffset.dx,
                    size.height / 2.0 + centerOffset.dy,
                  ),
                  radius: radius!,
                )
              : Offset.zero & size);
      try {
        _paint.shader = fallbackGradient.createShader(rect);
        _paint.color = const Color(0xFF000000);
      } catch (_) {
        _paint.shader = null;
        _paint.color = fallbackColor;
      }
    }

    final int totalPoints = positions.length ~/ 2;
    final bool useDepthCueing =
        enableDepthCueing && totalPoints >= 8 && depthCueingFactor > 0.0;

    final ui.Shader? activeShader = _paint.shader;
    final Color baseColor = _paint.color;
    final double baseAlpha =
        (activeShader == null ? baseColor.a : 1.0) * clampedOpacity;

    if (useDepthCueing) {
      // The buffer is sorted back to front, so equal-count slices are depth
      // layers. Points on a sphere are uniformly distributed in depth
      // (Archimedes' hat-box theorem), so slice rank maps linearly to z.
      final int sliceCount = totalPoints >= 256 ? 8 : 4;
      final int basePtsPerSlice = totalPoints ~/ sliceCount;
      final int remainder = totalPoints % sliceCount;

      for (int s = 0; s < sliceCount; s++) {
        final int startPt =
            s * basePtsPerSlice + (s < remainder ? s : remainder);
        final int countPts = basePtsPerSlice + (s < remainder ? 1 : 0);
        if (countPts <= 0) continue;

        final Float32List slicePositions = Float32List.view(
          positions.buffer,
          positions.offsetInBytes + startPt * 2 * 4,
          countPts * 2,
        );

        final double nearness = (s + 0.5) / sliceCount;
        final double slicePointSize = math.max(
          pointSize * depthSizeScale(nearness),
          math.min(pointSize, 0.5),
        );
        final double alpha = baseAlpha * depthOpacity(nearness);

        if (enableGlow && slicePointSize > 1.0) {
          _paint.strokeWidth = slicePointSize * 2.2;
          _paint.color = _depthColor(baseColor, activeShader, alpha * 0.2);
          _drawPoints(canvas, pointMode, slicePositions, _paint);
        }
        _paint.strokeWidth = slicePointSize;
        _paint.color = _depthColor(baseColor, activeShader, alpha);
        _drawPoints(canvas, pointMode, slicePositions, _paint);
      }
    } else {
      if (enableGlow && pointSize > 1.0) {
        // Pass 1: Soft luminous glow aura
        _paint.strokeWidth = pointSize * 2.2;
        _paint.color = _depthColor(baseColor, activeShader, 0.2 * baseAlpha);
        _drawPoints(canvas, pointMode, positions, _paint);

        // Pass 2: Crisp brilliant core
        _paint.strokeWidth = pointSize;
        _paint.color = _depthColor(baseColor, activeShader, baseAlpha);
        _drawPoints(canvas, pointMode, positions, _paint);
      } else {
        if (clampedOpacity < 1.0) {
          _paint.color = _depthColor(baseColor, activeShader, baseAlpha);
        }
        _drawPoints(canvas, pointMode, positions, _paint);
      }
    }
  }

  static void _drawPoints(
    Canvas canvas,
    ui.PointMode mode,
    Float32List pts,
    Paint paint,
  ) {
    if (mode == ui.PointMode.lines) {
      final int usable = (pts.length ~/ 4) * 4;
      if (usable < 4) return;
      final Float32List linePts = usable == pts.length
          ? pts
          : Float32List.view(pts.buffer, pts.offsetInBytes, usable);
      canvas.drawRawPoints(mode, linePts, paint);
      return;
    }
    canvas.drawRawPoints(mode, pts, paint);
  }

  /// Point size multiplier for a depth layer, where [nearness] runs from 0
  /// (back of the blob) to 1 (front).
  ///
  /// Follows the same perspective law the projection applies to positions,
  /// `cameraDistance / (cameraDistance + z)`, raised to [depthCueingFactor] so
  /// 1.0 is physically correct and smaller values soften it.
  @visibleForTesting
  double depthSizeScale(double nearness) {
    final double z = 1.0 - 2.0 * nearness;
    final double perspective =
        cameraDistance / math.max(cameraDistance + z, 0.65);
    return math.pow(perspective, depthCueingFactor).toDouble();
  }

  /// Opacity for a depth layer: the back of the blob fades smoothly into the
  /// background like atmospheric haze, so it no longer shows through the
  /// front at full strength.
  @visibleForTesting
  double depthOpacity(double nearness) {
    final double farness = 1.0 - nearness;
    return 1.0 - 0.8 * depthCueingFactor * math.pow(farness, 1.4);
  }

  /// With a shader only the paint alpha matters; the fallback keeps its color.
  static Color _depthColor(Color base, ui.Shader? shader, double alpha) {
    final double clampedAlpha = alpha.clamp(0.0, 1.0);
    return shader == null
        ? base.withAlpha((clampedAlpha * 255.0).round().clamp(0, 255))
        : Color.fromRGBO(0, 0, 0, clampedAlpha);
  }

  /// Only request repaint when the frame generation counter has changed,
  /// preventing unnecessary repaints on parent-driven rebuilds (ARCH-05 fix).
  @override
  bool shouldRepaint(covariant BlobPainter oldDelegate) {
    return generation != oldDelegate.generation ||
        shader != oldDelegate.shader ||
        pointSize != oldDelegate.pointSize ||
        fallbackColor != oldDelegate.fallbackColor ||
        fallbackGradient != oldDelegate.fallbackGradient ||
        centerOffset != oldDelegate.centerOffset ||
        radius != oldDelegate.radius ||
        enableGlow != oldDelegate.enableGlow ||
        particleShape != oldDelegate.particleShape ||
        opacity != oldDelegate.opacity ||
        blendMode != oldDelegate.blendMode ||
        enableDepthCueing != oldDelegate.enableDepthCueing ||
        depthCueingFactor != oldDelegate.depthCueingFactor ||
        cameraDistance != oldDelegate.cameraDistance;
  }
}
