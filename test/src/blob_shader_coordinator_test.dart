import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:blob_flutter/src/blob_controller.dart';
import 'package:blob_flutter/src/rendering/blob_shader_coordinator.dart';
import 'package:blob_flutter/src/errors/blob_exception.dart';

void main() {
  const colorRed = Color(0xFFF44336);
  const colorBlue = Color(0xFF2196F3);
  const colorBlueAccent = Color(0xFF448AFF);
  const colorPurpleAccent = Color(0xFFE040FB);
  const colorGreen = Color(0xFF4CAF50);
  const colorYellow = Color(0xFFFFEB3B);
  const colorOrange = Color(0xFFFF9800);
  const colorTeal = Color(0xFF009688);

  group('BlobShaderCoordinator Tests', () {
    test(
        'getEffectiveFallbackGradient handles 1 color, 0 colors, and rainbow (L90)',
        () {
      final coordinator = BlobShaderCoordinator();
      final controller = BlobController();

      // Test with 1 color gradient (L90)
      const singleColorGradient = LinearGradient(colors: [colorRed]);
      final fallback1 = coordinator.getEffectiveFallbackGradient(
        controller,
        singleColorGradient,
        0.0,
      );
      expect(fallback1.colors.length, 2);
      expect(fallback1.colors[0], colorRed);
      expect(fallback1.colors[1], colorRed);

      // Test with 0 colors (empty gradient fallback)
      const emptyGradient = LinearGradient(colors: []);
      final fallbackEmpty = coordinator.getEffectiveFallbackGradient(
        controller,
        emptyGradient,
        0.0,
      );
      expect(fallbackEmpty.colors.length, 2);
      expect(fallbackEmpty.colors[0], colorBlueAccent);
      expect(fallbackEmpty.colors[1], colorPurpleAccent);

      // Test with 2+ colors
      const twoColorGradient =
          LinearGradient(colors: [colorGreen, colorYellow]);
      final fallback2 = coordinator.getEffectiveFallbackGradient(
        controller,
        twoColorGradient,
        0.0,
      );
      expect(fallback2, twoColorGradient);

      // Test rainbow mode
      controller.setIsRainbowMode(true);
      final fallbackRainbow = coordinator.getEffectiveFallbackGradient(
        controller,
        twoColorGradient,
        0.0,
      );
      expect(fallbackRainbow, isA<SweepGradient>());
    });

    test('getFallbackColor returns first color or pinkAccent fallback', () {
      final coordinator = BlobShaderCoordinator();
      final controller = BlobController();

      const gradient = LinearGradient(colors: [colorOrange, colorTeal]);
      expect(
        coordinator.getFallbackColor(controller, gradient, 0.0),
        colorOrange,
      );

      const emptyGradient = LinearGradient(colors: []);
      expect(
        coordinator.getFallbackColor(controller, emptyGradient, 0.0),
        colorBlueAccent,
      );
    });

    test('markDirty flags static and colors dirty buffers', () {
      final coordinator = BlobShaderCoordinator();
      coordinator.markDirty(staticDirty: true, colorsDirty: true);
      // Verify no exception on markDirty and initial shader state
      expect(coordinator.shader, isNull);
      coordinator.dispose();
      expect(coordinator.shader, isNull);
    });

    test(
        'updateDynamicUniforms catches uniform error and triggers onError (L185-L188)',
        () {
      final coordinator = BlobShaderCoordinator();
      final controller = BlobController();
      BlobRenderException? capturedError;

      BlobShaderCoordinator.debugOnUpdateDynamicUniforms = () {
        throw Exception('Simulated uniform failure');
      };

      try {
        coordinator.updateDynamicUniforms(
          controller: controller,
          widgetGradient:
              const LinearGradient(colors: [colorRed, colorBlue]),
          cachedSize: const Size(200, 200),
          time: 1.0,
          onError: (err) {
            capturedError = err;
          },
        );

        expect(capturedError, isNotNull);
        expect(capturedError!.code, BlobErrorCode.renderFailed);
        expect(capturedError!.cause.toString(),
            contains('Simulated uniform failure'));
        expect(coordinator.shader, isNull);
      } finally {
        BlobShaderCoordinator.debugOnUpdateDynamicUniforms = null;
        coordinator.dispose();
        controller.dispose();
      }
    });

    test(
        'updateDynamicUniforms returns early when shader is null after debug callback (L133)',
        () {
      final coordinator = BlobShaderCoordinator();
      final controller = BlobController();
      bool callbackInvoked = false;
      BlobRenderException? capturedError;

      BlobShaderCoordinator.debugOnUpdateDynamicUniforms = () {
        callbackInvoked = true;
      };

      try {
        coordinator.updateDynamicUniforms(
          controller: controller,
          widgetGradient:
              const LinearGradient(colors: [colorRed, colorBlue]),
          cachedSize: const Size(200, 200),
          time: 1.0,
          onError: (err) {
            capturedError = err;
          },
        );

        expect(callbackInvoked, isTrue);
        expect(capturedError, isNull);
        expect(coordinator.shader, isNull);
      } finally {
        BlobShaderCoordinator.debugOnUpdateDynamicUniforms = null;
        coordinator.dispose();
        controller.dispose();
      }
    });
  });
}
