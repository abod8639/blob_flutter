// Exercises the deprecated per-property API on purpose to check compatibility.
// ignore_for_file: deprecated_member_use_from_same_package

import 'package:blob_flutter/blob_flutter.dart';
// ignore: unused_import
import 'package:blob_flutter/src/rendering/blob_color_compat.dart';
import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

double _customNoise(
        double px, double py, double pz, double f, double t, double b) =>
    1.0 + 0.1 * px * t;

const BlobStyle _rich = BlobStyle(
  shape: BlobShape(
    size: BlobSize.fit(factor: 0.7),
    particleCount: 1200,
    particleSize: 3.0,
    noise: BlobNoise.custom(_customNoise),
    noiseFrequency: 2.0,
    depthCueing: 0.8,
    cameraDistance: 3.0,
    alignment: Alignment.topLeft,
    offset: Offset(4, -6),
    initialRotation: BlobRotation(x: 0.3, y: -0.2),
  ),
  motion: BlobMotion(speed: 2.0, intensity: 1.5, spin: 1.0, inertia: 0.8),
  colors: BlobColors.rainbow(
    flow: 2.0,
    shimmer: 0.5,
    blendMode: BlendMode.plus,
  ),
  interaction: BlobInteraction(
    gestures: {
      BlobGesture.rotate,
      BlobGesture.zoom,
      BlobGesture.hover,
      BlobGesture.tilt,
    },
    sensitivity: 0.7,
    hoverRadius: 0.5,
    minScale: 0.5,
    maxScale: 4.0,
  ),
  performance: BlobPerformance(
    maxFrameRate: 24,
    temporalInterleaving: true,
    allowDepthCueing: false,
    web: BlobPerformanceOverride(temporalInterleaving: false),
    adaptive: true,
  ),
);

Widget _host(Widget child) => MaterialApp(
      home: Scaffold(
        body: Center(child: SizedBox(width: 300, height: 300, child: child)),
      ),
    );

dynamic _state(WidgetTester tester) =>
    tester.state(find.byType(BlobFlutter)) as dynamic;

BlobController _ownedController(WidgetTester tester) =>
    _state(tester).controller as BlobController;

void main() {
  group('BlobStyle', () {
    test('value equality, hashCode and copyWith per group', () {
      expect(_rich, _rich.copyWith());
      expect(_rich.hashCode, _rich.copyWith().hashCode);

      final faster = _rich.copyWith(motion: _rich.motion.copyWith(speed: 3.0));
      expect(faster, isNot(_rich));
      expect(faster.motion.speed, 3.0);
      expect(faster.motion.intensity, 1.5);
      expect(faster.shape, same(_rich.shape));
    });

    test('lerp blends continuous values and switches discrete ones halfway',
        () {
      const a = BlobStyle(
        shape: BlobShape(size: BlobSize.fixed(100), particleCount: 1000),
        motion: BlobMotion(speed: 0),
        colors: BlobColors(
            gradient: LinearGradient(colors: [Colors.black, Colors.black])),
      );
      const b = BlobStyle(
        shape: BlobShape(
            size: BlobSize.fixed(200),
            particleCount: 3000,
            noise: BlobNoise.spiky),
        motion: BlobMotion(speed: 2),
        colors: BlobColors(
            gradient: LinearGradient(colors: [Colors.white, Colors.white])),
        performance: BlobPerformance.battery,
      );

      expect(BlobStyle.lerp(a, b, 0.0), same(a));
      expect(BlobStyle.lerp(a, b, 1.0), same(b));

      final quarter = BlobStyle.lerp(a, b, 0.25);
      expect((quarter.shape.size as BlobSizeFixed).radius, 125);
      expect(quarter.motion.speed, 0.5);
      expect(quarter.shape.particleCount, 1000);
      expect(quarter.shape.noise, BlobNoise.harmonic);
      expect(quarter.performance, BlobPerformance.high);

      final half = BlobStyle.lerp(a, b, 0.5);
      expect(half.shape.particleCount, 3000);
      expect(half.shape.noise, BlobNoise.spiky);
      expect(half.performance, BlobPerformance.battery);
      expect(half.colors.gradient.colors.first.r, closeTo(0.5, 0.01));
    });

    test('BlobNoise built-ins, custom functions and fromType', () {
      expect(BlobNoise.values, hasLength(10));
      expect(const BlobNoise.custom(_customNoise),
          const BlobNoise.custom(_customNoise));
      expect(const BlobNoise.custom(_customNoise), isNot(BlobNoise.harmonic));
      expect(BlobNoise.fromType(BlobNoiseType.vortex), BlobNoise.vortex);
      expect(BlobNoise.fromType(BlobNoiseType.custom, _customNoise).function,
          same(_customNoise));
      // Custom without a function falls back to the default algorithm.
      expect(BlobNoise.fromType(BlobNoiseType.custom), BlobNoise.harmonic);
    });

    test('BlobColors factories', () {
      final linear = BlobColors.linear([Colors.red, Colors.blue]);
      expect(linear.gradient, isA<LinearGradient>());
      expect(BlobColors.radial([Colors.red, Colors.blue]).gradient,
          isA<RadialGradient>());
      expect(BlobColors.sweep([Colors.red, Colors.blue]).gradient,
          isA<SweepGradient>());
      final solid = BlobColors.solid(Colors.red);
      expect(solid.flow, 0.0);
      expect(solid.gradient.colors, [Colors.red, Colors.red]);
      expect(const BlobColors.rainbow().isRainbow, isTrue);
    });

    test('interaction and performance presets', () {
      expect(BlobInteraction.none.gestures, isEmpty);
      expect(BlobInteraction.none.sensitivity, 0.0);
      expect(BlobInteraction.touch, const BlobInteraction());
      expect(BlobInteraction.full.gestures,
          containsAll([BlobGesture.rotate, BlobGesture.zoom]));

      expect(BlobPerformance.battery.maxFrameRate, 30);
      expect(BlobPerformance.battery.allowDepthCueing, isFalse);
      expect(BlobPerformance.low.maxFrameRate, 60);
      expect(BlobPerformance.high.depthSliceCount, 12);
      expect(BlobPerformance.quality.depthSliceCount, 16);
      expect(BlobStyle.calm.performance.maxFrameRate, 30);
      expect(BlobStyle.neon.colors.blendMode, BlendMode.plus);
      expect(const BlobShape.fill().size is BlobSizeFit, isTrue);
      expect(BlobMotion.still.speed, 0.0);
    });

    test('asserts on invalid values', () {
      expect(() => BlobShape(particleCount: 0), throwsAssertionError);
      expect(() => BlobShape(depthCueing: 1.5), throwsAssertionError);
      expect(() => BlobShape.fill(fitFactor: 0.0), throwsAssertionError);
      expect(() => BlobShape.fill(fitFactor: -0.1), throwsAssertionError);
      expect(() => BlobShape.fill(fitFactor: 2.5), throwsAssertionError);
      expect(() => BlobShape.fill(particleCount: 0), throwsAssertionError);
      expect(() => BlobShape.fill(particleSize: 0.0), throwsAssertionError);
      expect(() => BlobMotion(inertia: 2), throwsAssertionError);
      expect(() => BlobPerformance(maxFrameRate: 0), throwsAssertionError);
      expect(() => BlobInteraction(minScale: 2, maxScale: 1),
          throwsAssertionError);
    });

    test('BlobFrameStats toString is readable', () {
      const stats = BlobFrameStats(
        fps: 59.84,
        averageComputeTime: Duration(microseconds: 420),
        particleCount: 5000,
        isUsingWorker: true,
        adaptiveLevel: 1,
      );
      expect(stats.toString(), contains('fps: 59.8'));
      expect(stats.toString(), contains('0.42 ms'));
      expect(stats.toString(), contains('adaptive level: 1'));
    });

    test(
        'BlobStyle debugFillProperties contains all component diagnostics (L147-L157)',
        () {
      final builder = DiagnosticPropertiesBuilder();
      _rich.debugFillProperties(builder);
      expect(builder.properties.any((p) => p.name == 'shape'), isTrue);
      expect(builder.properties.any((p) => p.name == 'motion'), isTrue);
      expect(builder.properties.any((p) => p.name == 'colors'), isTrue);
      expect(builder.properties.any((p) => p.name == 'interaction'), isTrue);
      expect(builder.properties.any((p) => p.name == 'performance'), isTrue);
    });

    test('BlobNoise toString returns BlobNoise.type name (L237-L239)', () {
      expect(BlobNoise.harmonic.toString(), 'BlobNoise.harmonic');
      expect(BlobNoise.spiky.toString(), 'BlobNoise.spiky');
      expect(BlobNoise.vortex.toString(), 'BlobNoise.vortex');
    });

    test('BlobShape.fill constructor initializes fitFactor and parameters', () {
      const shape = BlobShape.fill(
        fitFactor: 0.9,
        particleCount: 4000,
        particleSize: 3.5,
        noise: BlobNoise.spiky,
      );
      expect(shape.size, const BlobSize.fit(factor: 0.9));
      expect(shape.particleCount, 4000);
      expect(shape.particleSize, 3.5);
      expect(shape.noise, BlobNoise.spiky);

      const defaultFill = BlobShape.fill();
      expect(defaultFill.size, const BlobSize.fit(factor: 0.85));
      expect(defaultFill.particleCount, 5000);
      expect(defaultFill.particleSize, 2.0);
      expect(defaultFill.noise, BlobNoise.harmonic);
    });

    test('BlobShape.lerp returns identical instance when a == b (L362)', () {
      const shape = BlobShape(size: BlobSize.fixed(120));
      expect(BlobShape.lerp(shape, shape, 0.5), same(shape));
    });

    test('BlobShape debugFillProperties contains shape properties', () {
      final builder = DiagnosticPropertiesBuilder();
      const shape = BlobShape(
        size: BlobSize.fit(factor: 0.85),
        particleCount: 2500,
        particleSize: 3.0,
        depthCueing: 0.5,
      );
      shape.debugFillProperties(builder);
      expect(builder.properties.any((p) => p.name == 'size'), isTrue);
      expect(builder.properties.any((p) => p.name == 'particleCount'), isTrue);
      expect(builder.properties.any((p) => p.name == 'particleSize'), isTrue);
      expect(builder.properties.any((p) => p.name == 'noise'), isTrue);
      expect(builder.properties.any((p) => p.name == 'depthCueing'), isTrue);
    });

    test(
        'BlobRotation copyWith/debugFillProperties and BlobShape.lerp between BlobSizeFit (L116-L118, L134-L140, L377-L381)',
        () {
      const rotation = BlobRotation(x: 0.25, y: -0.5);
      final updatedX = rotation.copyWith(x: 1.0);
      expect(updatedX.x, 1.0);
      expect(updatedX.y, -0.5);

      final updatedY = rotation.copyWith(y: 0.75);
      expect(updatedY.x, 0.25);
      expect(updatedY.y, 0.75);

      final rotBuilder = DiagnosticPropertiesBuilder();
      rotation.debugFillProperties(rotBuilder);
      final rotByName = {for (final p in rotBuilder.properties) p.name: p};
      expect(rotByName.keys, containsAll(['x', 'y']));
      expect(rotByName['x']!.value, 0.25);
      expect(rotByName['y']!.value, -0.5);

      const fitA = BlobShape.fill(fitFactor: 0.5);
      const fitB = BlobShape.fill(fitFactor: 1.5);
      final lerpedFit = BlobShape.lerp(fitA, fitB, 0.25);
      expect(lerpedFit.size, isA<BlobSizeFit>());
      expect((lerpedFit.size as BlobSizeFit).factor, closeTo(0.75, 0.0001));
    });

    test(
        'BlobMotion debugFillProperties contains motion properties (L500-L508)',
        () {
      final builder = DiagnosticPropertiesBuilder();
      const motion =
          BlobMotion(speed: 1.5, intensity: 2.0, spin: 0.5, inertia: 0.3);
      motion.debugFillProperties(builder);
      expect(builder.properties.any((p) => p.name == 'speed'), isTrue);
      expect(builder.properties.any((p) => p.name == 'intensity'), isTrue);
      expect(builder.properties.any((p) => p.name == 'spin'), isTrue);
      expect(builder.properties.any((p) => p.name == 'inertia'), isTrue);
    });

    test(
        'BlobColors.rainbow constructor sets isRainbow and blendMode (L597-L598)',
        () {
      final rainbow = BlobColors.rainbow(blendMode: BlendMode.screen);
      expect(rainbow.isRainbow, isTrue);
      expect(rainbow.blendMode, BlendMode.screen);

      final defaultRainbow = BlobColors.rainbow();
      expect(defaultRainbow.isRainbow, isTrue);
      expect(defaultRainbow.blendMode, BlendMode.srcOver);
    });

    test(
        'BlobColors.copyWith updates flow and preserves existing flow when null (L610)',
        () {
      const colors = BlobColors(flow: 1.2, shimmer: 0.3);
      final withFlow = colors.copyWith(flow: 3.4);
      expect(withFlow.flow, 3.4);

      final withoutFlow = colors.copyWith(shimmer: 0.8);
      expect(withoutFlow.flow, 1.2);
      expect(withoutFlow.shimmer, 0.8);
    });

    test(
        'BlobColors rainbow copyWith and lerp preserve and interpolate all fields (L213-L214, L236-L241)',
        () {
      const rainbow = BlobColors.rainbow(
        flow: 1.0,
        shimmer: 0.5,
        blendMode: BlendMode.plus,
        glow: true,
        opacity: 0.4,
        rimLight: 0.6,
      );

      final copied = rainbow.copyWith(opacity: 0.8, rimLight: 1.2);
      expect(copied.isRainbow, isTrue);
      expect(copied.flow, 1.0);
      expect(copied.shimmer, 0.5);
      expect(copied.blendMode, BlendMode.plus);
      expect(copied.glow, isTrue);
      expect(copied.opacity, 0.8);
      expect(copied.rimLight, 1.2);

      final preserved = rainbow.copyWith(flow: 2.0);
      expect(preserved.isRainbow, isTrue);
      expect(preserved.flow, 2.0);
      expect(preserved.opacity, 0.4);
      expect(preserved.rimLight, 0.6);

      const other = BlobColors(
        flow: 3.0,
        shimmer: 1.5,
        blendMode: BlendMode.screen,
        glow: false,
        opacity: 1.0,
        rimLight: 1.8,
      );

      final lerpedRainbow = BlobColors.lerp(rainbow, other, 0.25);
      expect(lerpedRainbow.isRainbow, isTrue);
      expect(lerpedRainbow.flow, closeTo(1.5, 0.0001));
      expect(lerpedRainbow.shimmer, closeTo(0.75, 0.0001));
      expect(lerpedRainbow.blendMode, BlendMode.plus);
      expect(lerpedRainbow.glow, isTrue);
      expect(lerpedRainbow.opacity, closeTo(0.55, 0.0001));
      expect(lerpedRainbow.rimLight, closeTo(0.9, 0.0001));

      final lerpedNonRainbow = BlobColors.lerp(rainbow, other, 0.75);
      expect(lerpedNonRainbow.isRainbow, isFalse);
      expect(lerpedNonRainbow.glow, isFalse);
      expect(lerpedNonRainbow.opacity, closeTo(0.85, 0.0001));
      expect(lerpedNonRainbow.rimLight, closeTo(1.5, 0.0001));
    });

    test('BlobColors debugFillProperties contains color properties (L643-L652)',
        () {
      final builder = DiagnosticPropertiesBuilder();
      const colors = BlobColors.rainbow(
        flow: 1.0,
        shimmer: 0.5,
        blendMode: BlendMode.plus,
      );
      colors.debugFillProperties(builder);
      expect(builder.properties.any((p) => p.name == 'gradient'), isTrue);
      expect(builder.properties.any((p) => p.name == 'flow'), isTrue);
      expect(builder.properties.any((p) => p.name == 'shimmer'), isTrue);
      expect(builder.properties.any((p) => p.name == 'isRainbow'), isTrue);
      expect(builder.properties.any((p) => p.name == 'blendMode'), isTrue);
    });

    test(
        'BlobInteraction.lerp interpolates continuous and discrete properties (L747-L757)',
        () {
      const interaction = BlobInteraction(
        gestures: {BlobGesture.rotate},
        sensitivity: 1.5,
      );
      expect(BlobInteraction.lerp(interaction, interaction, 0.5),
          same(interaction));

      const a = BlobInteraction(
        gestures: {BlobGesture.rotate, BlobGesture.hover},
        sensitivity: 1.0,
        hoverRadius: 0.5,
        minScale: 0.5,
        maxScale: 3.0,
      );
      const b = BlobInteraction(
        gestures: {BlobGesture.zoom, BlobGesture.tilt},
        sensitivity: 3.0,
        hoverRadius: 1.5,
        minScale: 1.0,
        maxScale: 5.0,
      );

      final at025 = BlobInteraction.lerp(a, b, 0.25);
      expect(at025.gestures, {BlobGesture.rotate, BlobGesture.hover});
      expect(at025.sensitivity, closeTo(1.5, 0.01));
      expect(at025.hoverRadius, closeTo(0.75, 0.01));
      expect(at025.minScale, closeTo(0.625, 0.01));
      expect(at025.maxScale, closeTo(3.5, 0.01));

      final at075 = BlobInteraction.lerp(a, b, 0.75);
      expect(at075.gestures, {BlobGesture.zoom, BlobGesture.tilt});
      expect(at075.sensitivity, closeTo(2.5, 0.01));
      expect(at075.hoverRadius, closeTo(1.25, 0.01));
      expect(at075.minScale, closeTo(0.875, 0.01));
      expect(at075.maxScale, closeTo(4.5, 0.01));
    });

    test(
        'BlobInteraction debugFillProperties contains interaction properties (L778-L789)',
        () {
      final builder = DiagnosticPropertiesBuilder();
      const interaction = BlobInteraction(
        gestures: {
          BlobGesture.rotate,
          BlobGesture.zoom,
          BlobGesture.hover,
          BlobGesture.tilt,
        },
        sensitivity: 1.2,
        hoverRadius: 0.8,
      );
      interaction.debugFillProperties(builder);
      expect(builder.properties.any((p) => p.name == 'gestures'), isTrue);
      expect(builder.properties.any((p) => p.name == 'sensitivity'), isTrue);
      expect(builder.properties.any((p) => p.name == 'hoverRadius'), isTrue);
      expect(builder.properties.any((p) => p.name == 'minScale'), isTrue);
      expect(builder.properties.any((p) => p.name == 'maxScale'), isTrue);
    });

    test(
        'BlobPerformance debugFillProperties contains performance properties (L902-L912)',
        () {
      final builder = DiagnosticPropertiesBuilder();
      const performance = BlobPerformance(
        maxFrameRate: 30,
        temporalInterleaving: true,
        allowDepthCueing: false,
        adaptive: true,
      );
      performance.debugFillProperties(builder);
      expect(builder.properties.any((p) => p.name == 'maxFrameRate'), isTrue);
      expect(builder.properties.any((p) => p.name == 'temporalInterleaving'),
          isTrue);
      expect(
          builder.properties.any((p) => p.name == 'allowDepthCueing'), isTrue);
      expect(builder.properties.any((p) => p.name == 'adaptive'), isTrue);
    });

    test(
        'BlobPerformanceOverride equality, debugFillProperties, and resolve maxParticles (L38-L44, L81-L94, L166-L167)',
        () {
      const a = BlobPerformanceOverride(
        maxFrameRate: 30,
        temporalInterleaving: true,
        allowDepthCueing: false,
        adaptive: true,
        maxParticles: 2000,
      );
      const b = BlobPerformanceOverride(
        maxFrameRate: 30,
        temporalInterleaving: true,
        allowDepthCueing: false,
        adaptive: true,
        maxParticles: 2000,
      );

      expect(a == a, isTrue);
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a == Object(), isFalse);
      expect(a, isNot(equals(a.copyWith(maxFrameRate: 60))));
      expect(a, isNot(equals(a.copyWith(temporalInterleaving: false))));
      expect(a, isNot(equals(a.copyWith(allowDepthCueing: true))));
      expect(a, isNot(equals(a.copyWith(adaptive: false))));
      expect(a, isNot(equals(a.copyWith(maxParticles: 4000))));

      final builder = DiagnosticPropertiesBuilder();
      a.debugFillProperties(builder);
      final byName = {for (final p in builder.properties) p.name: p};
      expect(
          byName.keys,
          containsAll([
            'maxFrameRate',
            'temporalInterleaving',
            'allowDepthCueing',
            'maxParticles',
            'adaptive',
          ]));
      expect(byName['maxFrameRate']!.value, 30);
      expect(byName['temporalInterleaving']!.toDescription(), 'interleaved');
      expect(byName['allowDepthCueing']!.toDescription(), 'no depth cueing');
      expect(byName['maxParticles']!.value, 2000);
      expect(byName['adaptive']!.toDescription(), 'adaptive');

      const perf = BlobPerformance(web: a);
      final resolvedWeb = perf.resolve(isWeb: true);
      expect(resolvedWeb.maxFrameRate, 30);
      expect(resolvedWeb.temporalInterleaving, isTrue);
      expect(resolvedWeb.allowDepthCueing, isFalse);
      expect(resolvedWeb.adaptive, isTrue);
      expect(
          resolvedWeb.web, const BlobPerformanceOverride(maxParticles: 2000));
    });
  });

  group('BlobController style API', () {
    test('round-trips every field of a style', () {
      final blob = BlobController(style: _rich, isPaused: true);
      expect(blob.style, _rich);
      expect(blob.isPaused, isTrue);
      blob.dispose();
    });

    test('plain constructor matches BlobStyle default', () {
      final blob = BlobController();
      expect(blob.style, const BlobStyle());
      expect(blob.gradient, isNull);
      blob.dispose();

      final styled = BlobController(style: const BlobStyle());
      expect(styled.style, const BlobStyle());
      styled.dispose();
    });

    test('deprecated constructor parameters override the style', () {
      final blob = BlobController(style: BlobStyle.calm, radius: 90.0);
      expect(blob.radius, 90.0);
      expect(blob.speed, BlobStyle.calm.motion.speed);
      blob.dispose();
    });

    test('group setters replace one group and notify once', () {
      final blob = BlobController(style: const BlobStyle());
      int notifications = 0;
      blob.addListener(() => notifications++);

      blob.motion = blob.motion.copyWith(speed: 2.0);
      expect(notifications, 1);
      expect(blob.speed, 2.0);
      expect(blob.style.motion.speed, 2.0);

      blob.colors = BlobColors.linear([Colors.red, Colors.blue]);
      blob.interaction = BlobInteraction.full;
      blob.performance = BlobPerformance.battery;
      blob.shape = blob.shape.copyWith(particleCount: 1234);
      expect(notifications, 5);
      expect(blob.dragRotation, isTrue);
      expect(blob.maxFps, 30);
      expect(blob.particleCount, 1234);
      expect(blob.interaction, BlobInteraction.full);
      expect(blob.performance, BlobPerformance.battery);

      blob.motion = blob.motion;
      expect(notifications, 5);
      blob.dispose();
    });

    test(
        'BlobController interaction and performance getters delegate to style (L391, L396)',
        () {
      final blob = BlobController(
        style: const BlobStyle(
          interaction: BlobInteraction.full,
          performance: BlobPerformance.battery,
        ),
      );
      expect(blob.interaction, BlobInteraction.full);
      expect(blob.performance, BlobPerformance.battery);

      blob.interaction = BlobInteraction.none;
      expect(blob.interaction, BlobInteraction.none);

      blob.performance = BlobPerformance.quality;
      expect(blob.performance, BlobPerformance.quality);

      blob.dispose();
    });

    test('update batches several group changes', () {
      final blob = BlobController(style: const BlobStyle());
      int notifications = 0;
      blob.addListener(() => notifications++);
      blob.update((b) {
        b.motion = b.motion.copyWith(speed: 2.0);
        b.colors = const BlobColors.rainbow();
        b.zoomTo(2.0);
      });
      expect(notifications, 1);
      expect(blob.isRainbowMode, isTrue);
      expect(blob.scale, 2.0);
      blob.dispose();
    });

    test('depth and flow keep their strength while switched off', () {
      final blob = BlobController(style: const BlobStyle());
      blob.shape = blob.shape.copyWith(depthCueing: 0.7);
      blob.shape = blob.shape.copyWith(depthCueing: 0.0);
      expect(blob.enableDepthCueing, isFalse);
      expect(blob.depthCueingFactor, 0.7);

      blob.colors = blob.colors.copyWith(flow: 2.5);
      blob.colors = blob.colors.copyWith(flow: 0.0);
      expect(blob.isColorAnimated, isFalse);
      expect(blob.colorAnimationSpeed, 2.5);
      blob.dispose();
    });

    test('custom noise function survives switching to a built-in', () {
      final blob = BlobController(
        style: const BlobStyle(
            shape: BlobShape(noise: BlobNoise.custom(_customNoise))),
      );
      blob.shape = blob.shape.copyWith(noise: BlobNoise.spiky);
      expect(blob.noiseType, BlobNoiseType.spiky);
      expect(blob.customNoise, same(_customNoise));
      blob.dispose();
    });

    test('zoomTo clamps to the interaction zoom limits', () {
      final blob = BlobController(
        style: const BlobStyle(
            interaction: BlobInteraction(minScale: 0.5, maxScale: 2.0)),
      );
      blob.zoomTo(5.0);
      expect(blob.scale, 2.0);
      blob.zoomIn(-10);
      expect(blob.scale, 0.5);
      blob.setScale(1.5); // deprecated alias still works
      expect(blob.scale, 1.5);
      blob.dispose();
    });
  });

  group('BlobController.animateTo', () {
    testWidgets('interpolates over time and completes', (tester) async {
      final blob = BlobController(style: const BlobStyle());
      final target = blob.style.copyWith(
        shape: blob.shape.copyWith(
          size: const BlobSize.fixed(250.0),
          noise: BlobNoise.spiky,
        ),
      );
      bool done = false;
      blob
          .animateTo(
            target,
            duration: const Duration(milliseconds: 100),
            curve: Curves.linear,
          )
          .then((_) => done = true);
      expect(blob.isAnimating, isTrue);

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 25));
      expect(blob.radius, closeTo(175.0, 1e-6));
      expect(blob.noiseType, BlobNoiseType.harmonic);

      await tester.pump(const Duration(milliseconds: 50));
      expect(blob.noiseType, BlobNoiseType.spiky);

      await tester.pump(const Duration(milliseconds: 50));
      expect(blob.style, target);
      expect(blob.isAnimating, isFalse);
      expect(done, isTrue);
      blob.dispose();
    });

    testWidgets('is interrupted by a new animation or a direct change',
        (tester) async {
      final blob = BlobController(style: const BlobStyle());
      bool firstDone = false;
      blob.animateTo(BlobStyle.neon).then((_) => firstDone = true);
      await tester.pump();

      blob.animateTo(BlobStyle.ocean);
      await tester.pump();
      expect(firstDone, isTrue);

      blob.motion = const BlobMotion(speed: 0.1);
      expect(blob.isAnimating, isFalse);
      await tester.pump(const Duration(seconds: 1));
      expect(blob.speed, 0.1);
      blob.dispose();
    });

    testWidgets('zero duration applies immediately; dispose completes',
        (tester) async {
      final blob = BlobController();
      await blob.animateTo(BlobStyle.calm, duration: Duration.zero);
      expect(blob.style, BlobStyle.calm);

      bool done = false;
      blob.animateTo(BlobStyle.neon).then((_) => done = true);
      await tester.pump();
      blob.dispose();
      await tester.pump();
      expect(done, isTrue);
    });

    test('_onAnimationTick returns early when _animation is null (L527)', () {
      final blob = BlobController();
      expect(blob.isAnimating, isFalse);
      blob.debugOnAnimationTick(const Duration(milliseconds: 100));
      expect(blob.isAnimating, isFalse);
      blob.dispose();
    });
  });

  group('BlobFlutter style parameter', () {
    testWidgets('configures the owned controller', (tester) async {
      await tester.pumpWidget(_host(const BlobFlutter(
        style: BlobStyle(
          shape:
              BlobShape(size: BlobSize.fixed(120.0), noise: BlobNoise.vortex),
        ),
      )));
      final blob = _ownedController(tester);
      expect(blob.radius, 120.0);
      expect(blob.noiseType, BlobNoiseType.vortex);
      expect(blob.pinchToScale, isFalse);
    });

    testWidgets('deprecated parameters override style fields', (tester) async {
      const widget = BlobFlutter(
        style: BlobStyle(
          shape: BlobShape(size: BlobSize.fixed(120.0)),
          motion: BlobMotion(speed: 2.0),
        ),
        radius: 90.0,
      );
      await tester.pumpWidget(_host(widget));
      expect(_ownedController(tester).radius, 90.0);
      expect(_ownedController(tester).speed, 2.0);
      expect((widget.effectiveStyle.shape.size as BlobSizeFixed).radius, 90.0);
      expect(widget.radius, 90.0);
    });

    testWidgets('updates apply only changed fields', (tester) async {
      const base = BlobStyle(shape: BlobShape(size: BlobSize.fixed(120.0)));
      await tester.pumpWidget(_host(const BlobFlutter(style: base)));
      final blob = _ownedController(tester);
      blob.shape =
          blob.shape.copyWith(initialRotation: const BlobRotation(x: 1.0));

      await tester.pumpWidget(_host(BlobFlutter(
        style: base.copyWith(motion: const BlobMotion(speed: 2.0)),
      )));
      expect(_ownedController(tester), same(blob));
      expect(blob.speed, 2.0);
      expect(blob.radius, 120.0);
      expect(blob.rotationX, 1.0);
    });

    testWidgets('style with an external controller is a conflict',
        (tester) async {
      final blob = BlobController();
      final errors = <BlobFlutterException>[];
      await tester.pumpWidget(_host(BlobFlutter(
        controller: blob,
        style: BlobStyle.neon,
        onError: (e, _) => errors.add(e),
      )));
      tester.takeException();
      expect(errors.single, isA<BlobControllerConflictException>());
      expect(errors.single.message, contains('style'));
      expect(blob.blendMode, BlendMode.srcOver);
      blob.dispose();
    });

    testWidgets('BlobInteraction.none lets touches pass through',
        (tester) async {
      int taps = 0;
      final blob = BlobController(
        style: const BlobStyle(
          interaction: BlobInteraction(hitTestBehavior: HitTestBehavior.opaque),
        ),
      );
      await tester.pumpWidget(MaterialApp(
        home: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => taps++,
              ),
            ),
            Positioned.fill(
              child: BlobFlutter.controlled(controller: blob),
            ),
          ],
        ),
      ));

      await tester.tapAt(const Offset(400, 300));
      expect(taps, 0);

      blob.interaction = BlobInteraction.none;
      await tester.pump();
      await tester.tapAt(const Offset(400, 300));
      expect(taps, 1);
      blob.dispose();
    });
  });

  testWidgets('onStats reports frame rate and compute time', (tester) async {
    final reports = <BlobFrameStats>[];
    await tester.pumpWidget(_host(BlobFlutter(
      playback: const BlobPlayback(autoPlay: true),
      style: const BlobStyle(
        shape: BlobShape(
            particleCount: 300, noise: BlobNoise.custom(_customNoise)),
      ),
      onStats: reports.add,
    )));
    for (int i = 0; i < 140; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    expect(reports, hasLength(2));
    expect(reports.first.fps, closeTo(62.5, 2.0));
    expect(reports.first.particleCount, 300);
    expect(reports.first.isUsingWorker, isFalse);
    expect(reports.first.averageComputeTime, greaterThan(Duration.zero));
  });

  group('adaptive performance', () {
    Future<dynamic> run(WidgetTester tester, BlobPerformance performance,
        List<BlobFrameStats> reports) async {
      await tester.pumpWidget(_host(BlobFlutter(
        playback: const BlobPlayback(autoPlay: true),
        style: BlobStyle(
          shape: const BlobShape(
              particleCount: 300, noise: BlobNoise.custom(_customNoise)),
          performance: performance,
        ),
        onStats: reports.add,
      )));
      return _state(tester);
    }

    testWidgets('steps down when frames exceed the budget', (tester) async {
      final previous = BlobFlutter.debugAdaptiveComputeBudget;
      BlobFlutter.debugAdaptiveComputeBudget = Duration.zero;
      addTearDown(() => BlobFlutter.debugAdaptiveComputeBudget = previous);

      final reports = <BlobFrameStats>[];
      final state =
          await run(tester, const BlobPerformance(adaptive: true), reports);
      for (int i = 0; i < 200; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(state.adaptiveLevel, 1);

      for (int i = 0; i < 200; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(state.adaptiveLevel, 2);
      // Level 2 caps rendering at 30 fps.
      expect(reports.last.adaptiveLevel, 2);
      expect(reports.last.fps, closeTo(31.25, 2.0));

      // Leaving adaptive mode restores full quality.
      (state.controller as BlobController).performance = BlobPerformance.high;
      expect(state.adaptiveLevel, 0);
    });

    testWidgets('does nothing unless adaptive', (tester) async {
      final previous = BlobFlutter.debugAdaptiveComputeBudget;
      BlobFlutter.debugAdaptiveComputeBudget = Duration.zero;
      addTearDown(() => BlobFlutter.debugAdaptiveComputeBudget = previous);

      final reports = <BlobFrameStats>[];
      final state = await run(tester, BlobPerformance.high, reports);
      for (int i = 0; i < 300; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(state.adaptiveLevel, 0);
    });
  });
}
