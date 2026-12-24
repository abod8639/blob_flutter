import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../blob_controller.dart';
import '../blob_noise_type.dart';
import '../errors/blob_exception.dart';
import 'blob_shader_helper.dart';

/// Coordinates GPU FragmentShader compilation, uniform buffer uploads,
/// dynamic color cycling (rainbow mode), and fallback gradient calculation.
class BlobShaderCoordinator {
  ui.FragmentShader? _shader;
  bool _disposed = false;

  bool _shaderStaticDirty = true;
  bool _shaderColorsDirty = true;
  bool _uniformCacheValid = false;
  Gradient? _lastPushedGradient;
  TextDirection _lastTextDirection = TextDirection.ltr;

  // ── Dynamic uniform cache to eliminate redundant setFloat IPC calls ─────────
  double _lastTime = double.nan;
  double _lastRotX = double.nan;
  double _lastRotY = double.nan;
  double _lastCenterX = double.nan;
  double _lastCenterY = double.nan;
  double _lastRadius = double.nan;
  double _lastRimLight = double.nan;
  double _lastLightingQuality = double.nan;
  double _lastRainbowHue = double.nan;

  // Zero-allocation RGBA buffer for rainbow mode (8 colors × 4 floats).
  final Float32List _rainbowRgba = Float32List(32);

  final List<Color> _rainbowColors = List<Color>.filled(
    8,
    const Color(0xFFFFFFFF),
  );

  /// Fast allocation-free HSV-to-RGB conversion writing `(r, g, b, 1.0)` into
  /// [out] starting at [offset]. [hue] is in `[0, 360)`.
  @visibleForTesting
  static void hsvToRgb(
    double hue,
    double saturation,
    double value,
    List<double> out,
    int offset,
  ) {
    final double h = ((hue % 360.0) + 360.0) % 360.0;
    final double c = value * saturation;
    final double sector = h / 60.0;
    final double x = c * (1.0 - ((sector % 2.0) - 1.0).abs());
    final double m = value - c;
    double r, g, b;
    if (sector < 1.0) {
      r = c;
      g = x;
      b = 0.0;
    } else if (sector < 2.0) {
      r = x;
      g = c;
      b = 0.0;
    } else if (sector < 3.0) {
      r = 0.0;
      g = c;
      b = x;
    } else if (sector < 4.0) {
      r = 0.0;
      g = x;
      b = c;
    } else if (sector < 5.0) {
      r = x;
      g = 0.0;
      b = c;
    } else {
      r = c;
      g = 0.0;
      b = x;
    }
    out[offset] = r + m;
    out[offset + 1] = g + m;
    out[offset + 2] = b + m;
    out[offset + 3] = 1.0;
  }

  /// The active [ui.FragmentShader], if successfully compiled.
  ui.FragmentShader? get shader => _shader;

  /// Flags the shader uniform buffers as needing a full or partial refresh.
  void markDirty({bool staticDirty = true, bool colorsDirty = true}) {
    if (staticDirty) {
      _shaderStaticDirty = true;
      _uniformCacheValid = false;
    }
    if (colorsDirty) {
      _shaderColorsDirty = true;
      _lastRainbowHue = double.nan;
    }
  }

  /// Test hook awaited after the shader program loads and before it is used,
  /// to simulate a shader that arrives late (e.g. over the network on web).
  @visibleForTesting
  static Future<void> Function()? debugBeforeShaderReady;

  /// Asynchronously loads and initializes the particle fragment shader.
  Future<void> loadShader({
    required bool silent,
    String? overrideAssetPath,
    required void Function(BlobFlutterException error) onError,
    required VoidCallback onShaderLoaded,
  }) async {
    final program = await BlobShaderHelper.loadProgram(
      silent: silent,
      overrideAssetPath: overrideAssetPath,
      onError: onError,
    );
    await debugBeforeShaderReady?.call();

    if (program != null && !_disposed) {
      _shader?.dispose();
      _shader = program.fragmentShader();
      _shaderStaticDirty = true;
      _shaderColorsDirty = true;
      _uniformCacheValid = false;
      _lastRainbowHue = double.nan;
      onShaderLoaded();
    }
  }

  /// Resolves the effective [Gradient] from the controller or widget fallback.
  Gradient getEffectiveGradient(
      BlobController controller, Gradient widgetGradient) {
    return controller.gradient ?? widgetGradient;
  }

  /// Resolves the effective color palette, accounting for rainbow mode and time progression.
  /// Only allocates [Color] objects for the CPU fallback path; shader rainbow
  /// mode pushes directly from [_rainbowRgba] with zero allocations.
  List<Color> getEffectiveColors(
    BlobController controller,
    Gradient widgetGradient,
    double time,
  ) {
    if (controller.isRainbowMode) {
      final double h = (time * 40.0) % 360.0;
      for (int i = 0; i < 8; i++) {
        final int o = i * 4;
        hsvToRgb(h + i * 45.0, 0.85, 1.0, _rainbowRgba, o);
        _rainbowColors[i] = Color.fromARGB(
          255,
          (_rainbowRgba[o] * 255.0).round(),
          (_rainbowRgba[o + 1] * 255.0).round(),
          (_rainbowRgba[o + 2] * 255.0).round(),
        );
      }
      return _rainbowColors;
    }
    final g = getEffectiveGradient(controller, widgetGradient);
    return g.colors.isNotEmpty
        ? g.colors
        : const [Color(0xFF448AFF), Color(0xFFE040FB)];
  }

  /// Resolves the fallback gradient used when fragment shaders are unsupported or failing.
  Gradient getEffectiveFallbackGradient(
    BlobController controller,
    Gradient widgetGradient,
    double time,
  ) {
    if (controller.isRainbowMode) {
      return SweepGradient(
          colors: getEffectiveColors(controller, widgetGradient, time));
    }
    final g = getEffectiveGradient(controller, widgetGradient);
    if (g.colors.length >= 2) {
      return g;
    } else if (g.colors.length == 1) {
      return LinearGradient(colors: [g.colors.first, g.colors.first]);
    }
    return const LinearGradient(
      colors: [Color(0xFF448AFF), Color(0xFFE040FB)],
    );
  }

  /// Primary color used for monochrome CPU particle fallback rendering.
  Color getFallbackColor(
    BlobController controller,
    Gradient widgetGradient,
    double time,
  ) {
    final colors = getEffectiveColors(controller, widgetGradient, time);
    return colors.isNotEmpty ? colors.first : const Color(0xFFFF4081);
  }

  /// Pushes static and dynamic uniforms to the GPU fragment shader.
  ///
  /// Test hook to simulate shader uniform failure in test environments.
  @visibleForTesting
  static void Function()? debugOnUpdateDynamicUniforms;

  /// Uploads per-frame uniforms to the GPU fragment shader.
  ///
  /// If uniform submission throws an exception (e.g., driver crash or GPU
  /// context loss), the shader is automatically disabled and [onError] is
  /// called with a [BlobRenderException], causing the widget to fall back
  /// to CPU point rendering for subsequent frames.
  void updateDynamicUniforms({
    required BlobController controller,
    required Gradient widgetGradient,
    required Size cachedSize,
    required double time,
    TextDirection textDirection = TextDirection.ltr,
    void Function(BlobRenderException error)? onError,
  }) {
    final s = _shader;
    if (s == null && debugOnUpdateDynamicUniforms == null) return;

    try {
      debugOnUpdateDynamicUniforms?.call();
      if (s == null) return;

      final currentGradient = getEffectiveGradient(controller, widgetGradient);
      if (currentGradient != _lastPushedGradient ||
          textDirection != _lastTextDirection) {
        _lastPushedGradient = currentGradient;
        _lastTextDirection = textDirection;
        _shaderStaticDirty = true;
        _shaderColorsDirty = true;
      }

      if (_shaderStaticDirty) {
        BlobShaderHelper.pushStaticUniforms(
          shader: s,
          size: cachedSize,
          gradient: currentGradient,
          isColorAnimated: controller.isColorAnimated,
          colorAnimationSpeed: controller.colorAnimationSpeed,
          waveIntensity: controller.waveIntensity,
          centerOffset: controller.centerOffset,
          radius: controller.radius * controller.scale,
          alignment: controller.alignment,
          rimLight: controller.rimLight,
          lightingQuality: controller.lightingQuality,
          textDirection: textDirection,
        );
        _shaderStaticDirty = false;
        _uniformCacheValid = false;
      }

      // Index 2: uTime
      if (!_uniformCacheValid || time != _lastTime) {
        s.setFloat(2, time);
        _lastTime = time;
      }

      // Indices 51-54: uRotTrig = (cos(-rotY), sin(-rotY), cos(-rotX), sin(-rotX))
      // Precomputed once per frame on CPU instead of per pixel on GPU.
      final double autoRotY = controller.noiseType == BlobNoiseType.wave
          ? 0.0
          : time * controller.autoRotationSpeed;
      final double totalRotY = autoRotY + controller.rotationY;
      final double rotX = controller.rotationX;
      if (!_uniformCacheValid || rotX != _lastRotX || totalRotY != _lastRotY) {
        s.setFloat(51, math.cos(-totalRotY));
        s.setFloat(52, math.sin(-totalRotY));
        s.setFloat(53, math.cos(-rotX));
        s.setFloat(54, math.sin(-rotX));
        _lastRotX = rotX;
        _lastRotY = totalRotY;
      }

      // Indices 55-56: uBlobCenter (in canvas pixels)
      final double alignOffsetX =
          controller.alignment.x * (cachedSize.width / 2.0);
      final double alignOffsetY =
          controller.alignment.y * (cachedSize.height / 2.0);
      final double centerX =
          cachedSize.width / 2.0 + controller.centerOffset.dx + alignOffsetX;
      final double centerY =
          cachedSize.height / 2.0 + controller.centerOffset.dy + alignOffsetY;
      if (!_uniformCacheValid ||
          centerX != _lastCenterX ||
          centerY != _lastCenterY) {
        s.setFloat(55, centerX);
        s.setFloat(56, centerY);
        _lastCenterX = centerX;
        _lastCenterY = centerY;
      }

      // Index 57: uBlobRadius
      final double effectiveRadius = controller.effectiveRadius;
      final double safeRadius = effectiveRadius > 0.0 ? effectiveRadius : 1.0;
      if (!_uniformCacheValid || safeRadius != _lastRadius) {
        s.setFloat(57, safeRadius);
        _lastRadius = safeRadius;
      }

      // Index 58: uColor3D (1.0 = 3D object-space shading enabled)
      if (!_uniformCacheValid) {
        s.setFloat(58, 1.0);
      }

      // Index 59: uRimLight (extra Fresnel rim highlight intensity)
      final double rimLight = controller.rimLight;
      if (!_uniformCacheValid || rimLight != _lastRimLight) {
        s.setFloat(59, rimLight);
        _lastRimLight = rimLight;
      }

      // Index 62: uLightingQuality (0=battery, 1=low, 2=high, 3=quality)
      final double lightingQuality =
          controller.lightingQuality.clamp(0, 3).toDouble();
      if (!_uniformCacheValid || lightingQuality != _lastLightingQuality) {
        s.setFloat(62, lightingQuality);
        _lastLightingQuality = lightingQuality;
      }

      _uniformCacheValid = true;

      if (controller.isRainbowMode) {
        final double hue = (time * 40.0) % 360.0;
        if (hue != _lastRainbowHue) {
          _lastRainbowHue = hue;
          for (int i = 0; i < 8; i++) {
            final int o = i * 4;
            hsvToRgb(hue + i * 45.0, 0.85, 1.0, _rainbowRgba, o);
            final int baseIdx = 3 + o;
            s.setFloat(baseIdx, _rainbowRgba[o]);
            s.setFloat(baseIdx + 1, _rainbowRgba[o + 1]);
            s.setFloat(baseIdx + 2, _rainbowRgba[o + 2]);
            s.setFloat(baseIdx + 3, 1.0);
          }
          if (_shaderColorsDirty) {
            s.setFloat(42, 8.0);
            for (int i = 0; i < 8; i++) {
              s.setFloat(43 + i, i / 7.0);
            }
            _shaderColorsDirty = false;
          }
        }
      } else if (_shaderColorsDirty) {
        BlobShaderHelper.pushColors(
          shader: s,
          colors: getEffectiveColors(controller, widgetGradient, time),
          stops: currentGradient.stops,
          isRainbowMode: false,
        );
        _shaderColorsDirty = false;
      }
    } catch (err, st) {
      // Disable the shader so the widget falls back to CPU point rendering.
      _shader?.dispose();
      _shader = null;
      onError?.call(
        BlobRenderException.shaderUniformFailed(cause: err, stackTrace: st),
      );
    }
  }

  /// Releases GPU resources allocated for the shader.
  void dispose() {
    _disposed = true;
    _shader?.dispose();
    _shader = null;
  }
}
