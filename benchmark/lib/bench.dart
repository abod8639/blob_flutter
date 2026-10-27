// Shared harness for the on-device benchmark: scenarios, drivers and the
// probes that read frame timings, CPU time and memory.
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Something that pokes a running scenario (synthetic touches, audio levels).
class Driver {
  Driver({required this.start, required this.stop, this.dispose});

  final void Function() start;
  final void Function() stop;

  /// Called after the scenario's widget is gone.
  final void Function()? dispose;
}

typedef ScenarioSetup = ({Widget child, Driver? driver});

class Scenario {
  const Scenario({
    required this.id,
    required this.group,
    required this.label,
    required this.setup,
  });

  final String id;
  final String group;
  final String label;
  final ScenarioSetup Function() setup;
}

/// Kernel case: a call to [BlobMath.projectParticles] timed in isolation.
class KernelCase {
  const KernelCase({
    required this.id,
    required this.count,
    required this.noise,
    required this.run,
  });

  final String id;
  final int count;
  final String noise;

  /// Runs one projection at [time].
  final void Function(double time) run;
}

/// Repeated finger swipes across the blob, ~60 events per second.
Driver swipeDriver(Size screen) {
  Timer? timer;
  int tick = 0;
  const int pointer = 4242;
  final center = screen.center(Offset.zero);
  Offset at(int step) {
    final double a = step / 40.0 * math.pi;
    return center +
        Offset(math.cos(a) * screen.width * 0.3, math.sin(a * 0.6) * 120);
  }

  Offset last = Offset.zero;
  void send(PointerEvent e) => GestureBinding.instance.handlePointerEvent(e);
  return Driver(
    start: () {
      timer = Timer.periodic(const Duration(milliseconds: 16), (_) {
        // 40 moves per swipe, then lift for 10 ticks.
        final int phase = tick % 50;
        if (phase == 0) {
          last = at(tick);
          send(PointerDownEvent(pointer: pointer, position: last));
        } else if (phase < 40) {
          final next = at(tick);
          send(
            PointerMoveEvent(
              pointer: pointer,
              position: next,
              delta: next - last,
            ),
          );
          last = next;
        } else if (phase == 40) {
          send(PointerUpEvent(pointer: pointer, position: last));
        }
        tick++;
      });
    },
    stop: () {
      timer?.cancel();
      if (tick % 50 > 0 && tick % 50 < 40) {
        send(PointerUpEvent(pointer: pointer, position: last));
      }
    },
  );
}

/// CPU time of this process and of its named Flutter threads, in seconds.
class CpuSample {
  CpuSample._(this.total, this.threads);

  final double total;
  final Map<String, double> threads;

  // Android's USER_HZ.
  static const double _ticksPerSecond = 100.0;

  static (String, double)? _parse(String stat) {
    final int open = stat.indexOf('(');
    final int close = stat.lastIndexOf(')');
    if (open < 0 || close < 0) return null;
    final fields = stat.substring(close + 2).split(' ');
    // utime and stime are fields 14 and 15 of /proc/<pid>/stat.
    final int ticks = int.parse(fields[11]) + int.parse(fields[12]);
    return (stat.substring(open + 1, close), ticks / _ticksPerSecond);
  }

  static CpuSample read() {
    final total = _parse(File('/proc/self/stat').readAsStringSync())!.$2;
    final threads = <String, double>{};
    for (final task in Directory('/proc/self/task').listSync()) {
      try {
        final parsed = _parse(File('${task.path}/stat').readAsStringSync());
        if (parsed == null) continue;
        final key = '${task.path.split('/').last}:${parsed.$1}';
        threads[key] = parsed.$2;
      } catch (_) {
        // Thread exited while listing.
      }
    }
    return CpuSample._(total, threads);
  }

  double _mainThread(CpuSample later) {
    final String prefix = '$pid:';
    double sum = 0;
    later.threads.forEach((key, value) {
      if (key.startsWith(prefix)) sum += value - (threads[key] ?? 0);
    });
    return sum;
  }

  /// CPU percentages (100 = one full core) between [this] and [later].
  Map<String, double> percentUntil(CpuSample later, Duration wall) {
    final double secs = wall.inMicroseconds / 1e6;
    double named(String suffix) {
      double sum = 0;
      later.threads.forEach((key, value) {
        if (key.endsWith(suffix)) sum += value - (threads[key] ?? 0);
      });
      return sum;
    }

    final double total = later.total - this.total;
    // Recent Flutter versions run Dart on the platform (main) thread, whose
    // id is the process id; older ones use a separate `1.ui` thread.
    final double ui = named(':1.ui') + _mainThread(later);
    final double raster = named(':1.raster');
    double r(double v) => double.parse((v / secs * 100).toStringAsFixed(1));
    return {
      'total': r(total),
      // Dart UI isolate (and platform thread where they are merged).
      'ui': r(ui),
      'raster': r(raster),
      // The blob's worker isolate, GC, I/O and other engine threads.
      'other': r(math.max(0, total - ui - raster)),
    };
  }
}

double? batteryTemperature() {
  try {
    final raw = File(
      '/sys/class/power_supply/battery/temp',
    ).readAsStringSync().trim();
    return int.parse(raw) / 10.0;
  } catch (_) {
    return null;
  }
}

Map<String, double> summarize(List<double> values) {
  if (values.isEmpty) return const {};
  final sorted = [...values]..sort();
  double pct(double p) =>
      sorted[math.min(sorted.length - 1, (p * sorted.length).floor())];
  double r(double v) => double.parse(v.toStringAsFixed(3));
  return {
    'mean': r(sorted.reduce((a, b) => a + b) / sorted.length),
    'p50': r(pct(0.5)),
    'p90': r(pct(0.9)),
    'p99': r(pct(0.99)),
    'max': r(sorted.last),
  };
}
