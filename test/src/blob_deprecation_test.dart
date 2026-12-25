// The deprecated API is what this file tests.
// ignore_for_file: deprecated_member_use_from_same_package
import 'package:blob_flutter/blob_flutter.dart';
import 'package:blob_flutter/src/legacy/blob_deprecation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final logs = <String>[];

  setUp(() {
    logs.clear();
    BlobDeprecation.debugReset();
    BlobDeprecation.debugLog = logs.add;
    BlobFlutter.debugDeprecationWarnings = true;
  });

  tearDown(() {
    BlobDeprecation.debugLog = null;
    BlobFlutter.debugDeprecationWarnings = false;
  });

  group('BlobController constructor', () {
    test('names every deprecated parameter and its BlobStyle home', () {
      BlobController(
        speed: 0.6,
        blobiness: 1.2,
        noiseType: BlobNoiseType.vortex,
        pinchToScale: false,
        hover: true,
        gradient: const LinearGradient(
            colors: [Color(0xFFF44336), Color(0xFF2196F3)]),
      ).dispose();

      expect(logs, hasLength(1));
      final log = logs.single;
      expect(
          log,
          contains('BlobController(speed, blobiness, hover, pinchToScale, '
              'noiseType, gradient) uses deprecated parameters that will be '
              'removed in blob_flutter 1.5'));
      expect(log, contains('shape: BlobShape(noise: BlobNoise.vortex)'));
      expect(log, contains('motion: BlobMotion(speed: 0.6, intensity: 1.2)'));
      expect(log, contains('colors: BlobColors(gradient: …)'));
      expect(
          log,
          contains(
              'interaction: BlobInteraction(gestures: {BlobGesture.hover})'));
      expect(log, isNot(contains('performance:')));
    });

    test('says the parameters override a style passed alongside them', () {
      BlobController(style: BlobStyle.calm, speed: 2.0).dispose();
      expect(logs.single, contains('override the matching values'));
    });

    test('combines parameters that share one style field', () {
      BlobController(isColorAnimated: false, colorAnimationSpeed: 3.0)
          .dispose();
      BlobController(enableDepthCueing: true, depthCueingFactor: 0.7).dispose();
      expect(logs[0], contains('colors: BlobColors(flow: 0)'));
      expect(logs[1], contains('shape: BlobShape(depthCueing: 0.7)'));
    });

    test('the new API prints nothing', () {
      BlobController(style: BlobStyle.neon).dispose();
      BlobController().dispose();
      expect(logs, isEmpty);
    });

    test('each call site is reported once per run', () {
      for (int i = 0; i < 3; i++) {
        BlobController(speed: 1.0).dispose();
      }
      BlobController(radius: 100).dispose();
      expect(logs, hasLength(2));
    });

    test('can be silenced', () {
      BlobFlutter.debugDeprecationWarnings = false;
      BlobController(speed: 1.0).dispose();
      expect(logs, isEmpty);
    });

    test('formats deprecation warnings without raw ANSI escape codes', () {
      BlobController(speed: 1.0).dispose();
      expect(logs, hasLength(1));
      expect(logs.single, isNot(contains('\x1B[')));
    });
  });

  group('BlobController methods', () {
    test('each deprecated setter names its replacement once', () {
      final c = BlobController();
      c.setSpeed(2.0);
      c.setSpeed(3.0);
      c.setNoiseType(BlobNoiseType.spiky);
      c.setScale(1.2);
      expect(logs, hasLength(3));
      expect(logs[0], contains('BlobController.setSpeed() is deprecated'));
      expect(
          logs[0],
          contains(
              'controller.motion = controller.motion.copyWith(speed: value);'));
      expect(logs[1], contains('copyWith(noise: BlobNoise.vortex)'));
      expect(logs[2], contains('controller.zoomTo(value);'));
      c.dispose();
    });

    test('an alias reports itself, not the setter it calls', () {
      final c = BlobController();
      c.setIsHoverEnabled(true);
      expect(logs, hasLength(1));
      expect(logs.single, contains('setIsHoverEnabled()'));
      expect(logs.single, contains('copyWith(gestures: {BlobGesture.hover})'));
      c.dispose();
    });

    test('non-deprecated methods stay quiet', () {
      final c = BlobController();
      c.resetCenterOffset();
      c.zoomTo(1.5);
      c.motion = c.motion.copyWith(speed: 2.0);
      expect(logs, isEmpty);
      c.dispose();
    });
  });

  group('BlobFlutter', () {
    Widget host(Widget child) => Directionality(
        textDirection: TextDirection.ltr, child: Center(child: child));

    testWidgets(
        'deprecated parameters are reported once, not re-reported '
        'by the controller the widget creates', (tester) async {
      await tester.pumpWidget(host(BlobFlutter(
        particleCount: 2000,
        isComplex: true,
        style: BlobStyle.calm,
      )));
      expect(logs, hasLength(1));
      expect(logs.single,
          contains('BlobFlutter(particleCount, isComplex) uses deprecated'));
      expect(logs.single, contains('override the matching values'));
      expect(logs.single, contains('shape: BlobShape(particleCount: 2000)'));
      expect(logs.single,
          contains('performance: BlobPerformance(temporalInterleaving: true)'));
    });

    testWidgets('changing deprecated parameters forwards them silently',
        (tester) async {
      await tester.pumpWidget(host(BlobFlutter(speed: 1.0)));
      await tester.pumpWidget(host(BlobFlutter(speed: 2.0)));
      expect(logs, hasLength(1));
    });

    testWidgets('a new set of deprecated parameters is reported on update',
        (tester) async {
      await tester.pumpWidget(host(BlobFlutter(speed: 1.0)));
      await tester.pumpWidget(host(BlobFlutter(speed: 1.0, radius: 90)));
      expect(logs, hasLength(2));
      expect(logs[1], contains('BlobFlutter(radius, speed)'));
    });

    testWidgets('the style API prints nothing', (tester) async {
      await tester.pumpWidget(host(const BlobFlutter(style: BlobStyle.ocean)));
      expect(logs, isEmpty);
    });

    test('deprecated getters point at effectiveStyle', () {
      final widget = BlobFlutter(particleCount: 1200);
      logs.clear();
      expect(widget.particleCount, 1200);
      expect(logs.single, contains('BlobFlutter.particleCount getter'));
      expect(
          logs.single, contains('widget.effectiveStyle.shape.particleCount'));
    });

    test('unknown legacy method/getter fallbacks and debugPrint output work',
        () {
      BlobDeprecation.method('setUnknownLegacy');
      BlobDeprecation.getter('unknownLegacy');
      BlobDeprecation.parameters(
        'BlobController',
        {
          'isColorAnimated': true,
          'colorAnimationSpeed': 2.5,
          'enableDepthCueing': false,
          'interactive': false,
        },
        hasStyle: false,
      );
      expect(logs, hasLength(3));
      expect(logs[0], contains('controller.style = ...;'));
      expect(logs[1], contains('Read instead: widget.effectiveStyle'));
      expect(logs[2], contains('colors: BlobColors(flow: 2.5)'));
      expect(logs[2], contains('shape: BlobShape(depthCueing: 0)'));
      expect(logs[2], contains('interaction: BlobInteraction(gestures: {})'));

      final printed = <String>[];
      final originalDebugPrint = debugPrint;
      BlobDeprecation.debugLog = null;
      debugPrint = (String? message, {int? wrapWidth}) {
        if (message != null) printed.add(message);
      };
      try {
        BlobDeprecation.debugReset();
        BlobDeprecation.method('setUnknownLegacy');
      } finally {
        debugPrint = originalDebugPrint;
      }

      expect(printed, hasLength(1));
      expect(printed.single, contains('BlobController.setUnknownLegacy()'));
    });
  });
}
