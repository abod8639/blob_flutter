// On-device benchmark for blob_flutter.
//
// Runs the same scenarios against whichever blob_flutter version the
// pubspec points at, and prints one `BLOBBENCH {json}` line per result to the
// log. See README.md in this folder for how to run it.
//
// The legacy constructor parameters are used on purpose: they are the API
// both 1.1.0 and the current version understand.
// ignore_for_file: deprecated_member_use
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show FramePhase, FrameTiming, PlatformDispatcher;

import 'package:blob_flutter/blob_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';

import 'bench.dart';
import 'variant.dart';

// `--dart-define=QUICK=true` shortens every scenario for a smoke test.
const bool _quick = bool.fromEnvironment('QUICK');
const Duration _warmup = Duration(seconds: _quick ? 1 : 3);
const Duration _measure = Duration(seconds: _quick ? 2 : 10);
const Duration _flush = Duration(milliseconds: 1500);
const Duration _rest = Duration(seconds: 1);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BenchApp());
}

void emit(Map<String, Object?> record) {
  // ignore: avoid_print
  print('BLOBBENCH ${jsonEncode({'version': kLibraryLabel, ...record})}');
}

List<Scenario> commonScenarios(Size screen) {
  Scenario blob(String id, String group, String label, Widget child) =>
      Scenario(
        id: id,
        group: group,
        label: label,
        setup: () => (child: child, driver: null),
      );

  return [
    for (final n in [1000, 3000, 5000, 10000, 20000, 40000])
      blob(
        'particles-$n',
        'Particle count',
        '$n particles',
        BlobFlutter(particleCount: n),
      ),
    for (final type in [
      BlobNoiseType.spiky,
      BlobNoiseType.fractal,
      BlobNoiseType.cellular,
      BlobNoiseType.vortex,
      BlobNoiseType.simplex,
      BlobNoiseType.wave,
    ])
      blob(
        'noise-${type.name}',
        'Noise type (10k)',
        type.name,
        BlobFlutter(particleCount: 10000, noiseType: type),
      ),
    blob(
      'depth-off',
      'Features (10k)',
      'depth sort + cueing off',
      BlobFlutter(
        particleCount: 10000,
        enableDepthSort: false,
        enableDepthCueing: false,
      ),
    ),
    blob(
      'interleave',
      'Features (10k)',
      'interleaving (isComplex)',
      BlobFlutter(particleCount: 10000, isComplex: true),
    ),
    Scenario(
      id: 'touch-swipes',
      group: 'Features (10k)',
      label: 'continuous touch swipes',
      setup: () => (
        child: BlobFlutter(particleCount: 10000),
        driver: swipeDriver(screen),
      ),
    ),
    blob(
      'multi-3x3000',
      'Features',
      '3 blobs × 3000',
      Column(
        children: [
          for (int i = 0; i < 3; i++)
            Expanded(child: BlobFlutter(particleCount: 3000)),
        ],
      ),
    ),
    blob(
      'static',
      'Idle',
      'speed 0 (nothing moving), 5000',
      BlobFlutter(particleCount: 5000, speed: 0),
    ),
  ];
}

List<KernelCase> commonKernel() {
  KernelCase project(int count, BlobNoiseType noise) {
    final sphere = BlobMath.generateFibonacciSphere(count);
    final out = Float32List(count * 2);
    final depths = Float32List(count);
    final touches = Float32List(0);
    return KernelCase(
      id: 'project',
      count: count,
      noise: noise.name,
      run: (t) => BlobMath.projectParticles(
        count: count,
        radius: 150,
        blobiness: 1.0,
        dispersion: 0.0,
        rotationX: 0.2,
        rotationY: 0.1,
        time: t,
        viewportWidth: 400,
        viewportHeight: 800,
        activeTouches: touches,
        baseSphere: sphere,
        projectedPoints: out,
        autoRotationSpeed: 0.5,
        noiseFrequency: 1.0,
        viewDistance: 2.0,
        noiseType: noise,
        depths: depths,
      ),
    );
  }

  KernelCase sort(int count) {
    final points = Float32List(count * 2);
    final depths = Float32List(count);
    final sorted = Float32List(count * 2);
    for (int i = 0; i < count; i++) {
      depths[i] = ((i * 7919) % count) / count * 2 - 1;
    }
    return KernelCase(
      id: 'depth-sort',
      count: count,
      noise: '-',
      run: (_) => BlobMath.sortParticlesByDepth(
        count: count,
        sourcePoints: points,
        depths: depths,
        sortedPoints: sorted,
      ),
    );
  }

  return [
    for (final n in [1000, 5000, 10000, 20000, 40000])
      project(n, BlobNoiseType.harmonic),
    for (final type in BlobNoiseType.values)
      if (type != BlobNoiseType.custom && type != BlobNoiseType.harmonic)
        project(10000, type),
    for (final n in [5000, 20000]) sort(n),
  ];
}

class BenchApp extends StatefulWidget {
  const BenchApp({super.key});

  @override
  State<BenchApp> createState() => _BenchAppState();
}

class _BenchAppState extends State<BenchApp> {
  Widget? _child;
  String _label = 'starting…';
  int _generation = 0;

  final List<FrameTiming> _timings = [];
  bool _collecting = false;
  bool _countFrames = false;
  int _frameCallbacks = 0;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback((t) {
      if (_collecting) _timings.addAll(t);
    });
    SchedulerBinding.instance.addPersistentFrameCallback((_) {
      if (_countFrames) _frameCallbacks++;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  void _show(String label, [Widget? child]) => setState(() {
    _label = label;
    _child = child;
    _generation++;
  });

  Future<void> _run() async {
    await Future<void>.delayed(const Duration(seconds: 3));
    final view = PlatformDispatcher.instance.views.first;
    final display = view.display;
    final screen = view.physicalSize / view.devicePixelRatio;
    emit({
      'type': 'meta',
      'refreshRate': display.refreshRate,
      'physicalSize': [view.physicalSize.width, view.physicalSize.height],
      'devicePixelRatio': view.devicePixelRatio,
      'dart': Platform.version,
      'os': Platform.operatingSystemVersion,
      'cpus': Platform.numberOfProcessors,
      'temperature': batteryTemperature(),
    });

    _show('kernel benchmark');
    await _pump();
    for (final c in [...commonKernel(), ...variantKernel()]) {
      await _runKernel(c);
    }

    for (final s in [...commonScenarios(screen), ...variantScenarios(screen)]) {
      await _runScenario(s, display.refreshRate);
    }
    _show('done');
    emit({'type': 'done', 'temperature': batteryTemperature()});
  }

  Future<void> _pump() async {
    SchedulerBinding.instance.scheduleFrame();
    await SchedulerBinding.instance.endOfFrame;
  }

  Future<void> _runKernel(KernelCase c) async {
    double t = 0.0;
    for (int i = 0; i < 30; i++) {
      c.run(t += 0.016);
    }
    final samples = <double>[];
    final total = Stopwatch()..start();
    final sw = Stopwatch();
    while (samples.length < 300 &&
        (samples.length < 40 || total.elapsedMilliseconds < 3000)) {
      sw
        ..reset()
        ..start();
      c.run(t += 0.016);
      sw.stop();
      samples.add(sw.elapsedMicroseconds / 1000.0);
      // Let the UI breathe between runs.
      if (samples.length % 20 == 0) await Future<void>.delayed(Duration.zero);
    }
    emit({
      'type': 'kernel',
      'id': c.id,
      'count': c.count,
      'noise': c.noise,
      'iterations': samples.length,
      'ms': summarize(samples),
    });
  }

  Future<void> _runScenario(Scenario s, double refreshRate) async {
    final setup = s.setup();
    _show('${s.group}: ${s.label}', setup.child);
    _timings.clear();
    _collecting = true;
    setup.driver?.start();
    await Future<void>.delayed(_warmup);

    await _pump();
    final Duration start =
        SchedulerBinding.instance.currentSystemFrameTimeStamp;
    final cpu0 = CpuSample.read();
    final wall = Stopwatch()..start();
    _frameCallbacks = 0;
    _countFrames = true;
    await Future<void>.delayed(_measure);
    _countFrames = false;
    final cpu1 = CpuSample.read();
    wall.stop();
    final int rss = ProcessInfo.currentRss;
    final Duration end = start + wall.elapsed;

    await Future<void>.delayed(_flush);
    _collecting = false;
    setup.driver?.stop();

    final window = _timings.where((t) {
      final v = t.timestampInMicroseconds(FramePhase.vsyncStart);
      return v >= start.inMicroseconds && v < end.inMicroseconds;
    }).toList();
    double ms(Duration d) => d.inMicroseconds / 1000.0;
    final double budget = 1000.0 / refreshRate;
    final build = [for (final t in window) ms(t.buildDuration)];
    final raster = [for (final t in window) ms(t.rasterDuration)];
    final total = [for (final t in window) ms(t.totalSpan)];
    final int janky = window
        .where(
          (t) => ms(t.buildDuration) > budget || ms(t.rasterDuration) > budget,
        )
        .length;
    final double secs = wall.elapsedMicroseconds / 1e6;

    emit({
      'type': 'scenario',
      'id': s.id,
      'group': s.group,
      'label': s.label,
      'seconds': double.parse(secs.toStringAsFixed(2)),
      'frames': window.length,
      'frameCallbacks': _frameCallbacks,
      'fps': double.parse((_frameCallbacks / secs).toStringAsFixed(1)),
      'build': summarize(build),
      'raster': summarize(raster),
      'total': summarize(total),
      'jankPct': window.isEmpty
          ? 0.0
          : double.parse((janky / window.length * 100).toStringAsFixed(1)),
      'cpu': cpu0.percentUntil(cpu1, wall.elapsed),
      'rssMb': (rss / (1 << 20)).round(),
      'maxRssMb': (ProcessInfo.maxRss / (1 << 20)).round(),
      'temperature': batteryTemperature(),
    });

    _show('rest');
    await _pump();
    setup.driver?.dispose?.call();
    await Future<void>.delayed(_rest);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            if (_child != null)
              Positioned.fill(
                child: KeyedSubtree(key: ValueKey(_generation), child: _child!),
              ),
            Positioned(
              left: 12,
              top: 36,
              child: Text(
                '$kLibraryLabel · $_label',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
