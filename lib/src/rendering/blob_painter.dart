import 'dart:math' as math;
import 'dart:typed_data';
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

  /// Number of depth slices used for back-to-front cueing (`0` = single draw call).
  int depthSliceCount;

  /// Number of concentric soft glow aura passes (`0` = off, `1..3` = smooth multi-layer).
  int glowPasses;

  /// Camera distance in sphere radii, used to size particles by depth with
  /// the same perspective as their positions.
  double cameraDistance;

  /// Frame counter used for efficient [shouldRepaint] comparison — we repaint
  /// only when the generation changes, not on every parent rebuild (ARCH-05 fix).
  int generation;

  // ── 2-Slot Zero-Allocation Depth Slice Cache ───────────────────────────────
  // Holds pre-sliced Float32List views for the double-buffered worker outputs
  // so steady-state frames perform zero view allocations inside paint().
  final List<_SliceCacheSlot> _sliceCache = [
    _SliceCacheSlot(),
    _SliceCacheSlot(),
  ];
  int _nextSliceSlot = 0;

  /// Number of times slice views were rebuilt (for verifying zero-allocation caching in tests).
  @visibleForTesting
  int sliceCacheMisses = 0;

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
    this.depthSliceCount = 12,
    this.glowPasses = 2,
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
    final int effectiveSlices =
        (enableDepthCueing &&
                totalPoints >= 8 &&
                depthCueingFactor > 0.0 &&
                depthSliceCount > 0)
            ? math.min(depthSliceCount, totalPoints)
            : 0;
    final bool useDepthCueing = effectiveSlices > 0;
    final int effectiveGlowPasses =
        enableGlow ? glowPasses.clamp(0, 3) : 0;

    final ui.Shader? activeShader = _paint.shader;
    final Color baseColor = _paint.color;
    final double baseAlpha =
        (activeShader == null ? baseColor.a : 1.0) * clampedOpacity;

    if (useDepthCueing) {
      // The buffer is sorted back to front, so equal-count slices are depth
      // layers. Views are cached in a 2-slot cache matching worker double-buffering
      // for zero per-frame allocations.
      final List<Float32List> slices = getOrBuildSlices(
        totalPoints,
        effectiveSlices,
        alignPairs: pointMode == ui.PointMode.lines,
      );

      for (int s = 0; s < slices.length; s++) {
        final Float32List slicePositions = slices[s];
        final double nearness = (s + 0.5) / slices.length;
        final double slicePointSize = math.max(
          pointSize * depthSizeScale(nearness),
          math.min(pointSize, 0.5),
        );
        final double alpha = baseAlpha * depthOpacity(nearness);

        drawGlowAndCore(
          canvas,
          pointMode,
          slicePositions,
          slicePointSize,
          alpha,
          baseColor,
          activeShader,
          effectiveGlowPasses,
        );
      }
    } else {
      drawGlowAndCore(
        canvas,
        pointMode,
        positions,
        pointSize,
        baseAlpha,
        baseColor,
        activeShader,
        effectiveGlowPasses,
      );
    }
  }

  /// Renders optional soft multi-layer Gaussian-like glow halos followed by
  /// the crisp particle core, avoiding expensive offscreen `saveLayer` / blur.
  void drawGlowAndCore(
    Canvas canvas,
    ui.PointMode pointMode,
    Float32List pts,
    double coreSize,
    double alpha,
    Color baseColor,
    ui.Shader? activeShader,
    int passes,
  ) {
    if (passes > 0 && coreSize > 1.0) {
      if (passes == 1) {
        // Lightweight single soft halo (low tier)
        _paint.strokeWidth = coreSize * 2.3;
        _paint.color = depthColor(baseColor, activeShader, alpha * 0.14);
        drawPoints(canvas, pointMode, pts, _paint);
      } else if (passes == 2) {
        // Smooth 2-layer Gaussian-like aura (high tier)
        _paint.strokeWidth = coreSize * 3.0;
        _paint.color = depthColor(baseColor, activeShader, alpha * 0.06);
        drawPoints(canvas, pointMode, pts, _paint);

        _paint.strokeWidth = coreSize * 1.8;
        _paint.color = depthColor(baseColor, activeShader, alpha * 0.16);
        drawPoints(canvas, pointMode, pts, _paint);
      } else {
        // Rich 3-layer soft aura with luminous inner bloom (quality tier)
        _paint.strokeWidth = coreSize * 3.4;
        _paint.color = depthColor(baseColor, activeShader, alpha * 0.045);
        drawPoints(canvas, pointMode, pts, _paint);

        _paint.strokeWidth = coreSize * 2.2;
        _paint.color = depthColor(baseColor, activeShader, alpha * 0.10);
        drawPoints(canvas, pointMode, pts, _paint);

        _paint.strokeWidth = coreSize * 1.5;
        _paint.color = depthColor(baseColor, activeShader, alpha * 0.22);
        drawPoints(canvas, pointMode, pts, _paint);
      }
    }

    _paint.strokeWidth = coreSize;
    _paint.color = depthColor(baseColor, activeShader, alpha);
    drawPoints(canvas, pointMode, pts, _paint);
  }

  List<Float32List> getOrBuildSlices(
    int totalPoints,
    int sliceCount, {
    bool alignPairs = false,
  }) {
    final int offsetInBytes = positions.offsetInBytes;

    for (final slot in _sliceCache) {
      if (slot.matches(
        positions,
        offsetInBytes,
        totalPoints,
        sliceCount,
        alignPairs,
      )) {
        return slot.slices;
      }
    }

    sliceCacheMisses++;
    final slot = _sliceCache[_nextSliceSlot];
    _nextSliceSlot = (_nextSliceSlot + 1) & 1;

    final ByteBuffer buffer = positions.buffer;
    final List<Float32List> built = [];

    if (alignPairs) {
      // Partition into even-sized point slices so PointMode.lines never drops
      // odd trailing vertices or allocates per-frame sub-views.
      final int totalPairs = totalPoints ~/ 2;
      if (totalPairs > 0) {
        final int effectiveCount = math.min(sliceCount, totalPairs);
        final int basePairsPerSlice = totalPairs ~/ effectiveCount;
        final int remainder = totalPairs % effectiveCount;
        for (int s = 0; s < effectiveCount; s++) {
          final int startPt =
              (s * basePairsPerSlice + (s < remainder ? s : remainder)) * 2;
          final int countPts =
              (basePairsPerSlice + (s < remainder ? 1 : 0)) * 2;
          if (countPts < 2) continue;
          built.add(Float32List.view(
            buffer,
            offsetInBytes + startPt * 2 * 4,
            countPts * 2,
          ));
        }
      }
    } else {
      final int basePtsPerSlice = totalPoints ~/ sliceCount;
      final int remainder = totalPoints % sliceCount;
      for (int s = 0; s < sliceCount; s++) {
        final int startPt = s * basePtsPerSlice + (s < remainder ? s : remainder);
        final int countPts = basePtsPerSlice + (s < remainder ? 1 : 0);
        if (countPts <= 0) continue;
        built.add(Float32List.view(
          buffer,
          offsetInBytes + startPt * 2 * 4,
          countPts * 2,
        ));
      }
    }

    slot.store(
      positions,
      offsetInBytes,
      totalPoints,
      sliceCount,
      alignPairs,
      built,
    );
    return built;
  }

  void drawPoints(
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
  Color depthColor(Color base, ui.Shader? shader, double alpha) {
    final double clampedAlpha = alpha.clamp(0.0, 1.0);
    return shader == null
        ? base.withAlpha((clampedAlpha * 255.0).round().clamp(0, 255))
        : Color.fromRGBO(0, 0, 0, clampedAlpha);
  }

  /// Only request repaint when the frame generation counter has changed,
  /// preventing unnecessary repaints on parent-driven rebuilds (ARCH-05 fix).
  @override
  bool shouldRepaint(BlobPainter oldDelegate) {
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
        depthSliceCount != oldDelegate.depthSliceCount ||
        glowPasses != oldDelegate.glowPasses ||
        cameraDistance != oldDelegate.cameraDistance;
  }
}

class _SliceCacheSlot {
  Float32List? _source;
  int _offsetInBytes = -1;
  int _totalPoints = -1;
  int _sliceCount = -1;
  bool _alignPairs = false;
  List<Float32List> slices = const [];

  bool matches(
    Float32List source,
    int offsetInBytes,
    int totalPoints,
    int sliceCount,
    bool alignPairs,
  ) =>
      identical(_source, source) &&
      _offsetInBytes == offsetInBytes &&
      _totalPoints == totalPoints &&
      _sliceCount == sliceCount &&
      _alignPairs == alignPairs;

  void store(
    Float32List source,
    int offsetInBytes,
    int totalPoints,
    int sliceCount,
    bool alignPairs,
    List<Float32List> built,
  ) {
    _source = source;
    _offsetInBytes = offsetInBytes;
    _totalPoints = totalPoints;
    _sliceCount = sliceCount;
    _alignPairs = alignPairs;
    slices = built;
  }
}
