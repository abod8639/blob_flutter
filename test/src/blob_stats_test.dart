import 'package:blob_flutter/blob_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BlobStats', () {
    const base = BlobStats(
      fps: 60.0,
      averageComputeTime: Duration(microseconds: 1250),
      particleCount: 3000,
      isUsingWorker: true,
      adaptiveLevel: 1,
    );

    test('equality compares every field and handles identical/other types', () {
      const same = BlobStats(
        fps: 60.0,
        averageComputeTime: Duration(microseconds: 1250),
        particleCount: 3000,
        isUsingWorker: true,
        adaptiveLevel: 1,
      );

      expect(base == base, isTrue);
      expect(base, equals(same));
      expect(base == Object(), isFalse);

      expect(
        base,
        isNot(
          equals(
            const BlobStats(
              fps: 30.0,
              averageComputeTime: Duration(microseconds: 1250),
              particleCount: 3000,
              isUsingWorker: true,
              adaptiveLevel: 1,
            ),
          ),
        ),
      );
      expect(
        base,
        isNot(
          equals(
            const BlobStats(
              fps: 60.0,
              averageComputeTime: Duration(microseconds: 2500),
              particleCount: 3000,
              isUsingWorker: true,
              adaptiveLevel: 1,
            ),
          ),
        ),
      );
      expect(
        base,
        isNot(
          equals(
            const BlobStats(
              fps: 60.0,
              averageComputeTime: Duration(microseconds: 1250),
              particleCount: 5000,
              isUsingWorker: true,
              adaptiveLevel: 1,
            ),
          ),
        ),
      );
      expect(
        base,
        isNot(
          equals(
            const BlobStats(
              fps: 60.0,
              averageComputeTime: Duration(microseconds: 1250),
              particleCount: 3000,
              isUsingWorker: false,
              adaptiveLevel: 1,
            ),
          ),
        ),
      );
      expect(
        base,
        isNot(
          equals(
            const BlobStats(
              fps: 60.0,
              averageComputeTime: Duration(microseconds: 1250),
              particleCount: 3000,
              isUsingWorker: true,
              adaptiveLevel: 2,
            ),
          ),
        ),
      );
    });

    test('hashCode matches for equal instances and works in sets', () {
      const same = BlobStats(
        fps: 60.0,
        averageComputeTime: Duration(microseconds: 1250),
        particleCount: 3000,
        isUsingWorker: true,
        adaptiveLevel: 1,
      );
      const different = BlobStats(
        fps: 60.0,
        averageComputeTime: Duration(microseconds: 1250),
        particleCount: 3000,
        isUsingWorker: true,
        adaptiveLevel: 2,
      );

      expect(base.hashCode, equals(same.hashCode));
      expect(base.hashCode, isNot(equals(different.hashCode)));
      final unique = <BlobStats>{}
        ..add(base)
        ..add(same)
        ..add(different);
      expect(unique, hasLength(2));
    });

    test('debugFillProperties exposes all fields accurately', () {
      final builder = DiagnosticPropertiesBuilder();
      base.debugFillProperties(builder);

      final byName = {for (final p in builder.properties) p.name: p};
      expect(
          byName.keys,
          containsAll([
            'fps',
            'averageComputeTime',
            'particleCount',
            'isUsingWorker',
            'adaptiveLevel',
          ]));

      expect(byName['fps']!.value, 60.0);
      expect(
        byName['averageComputeTime']!.value,
        const Duration(microseconds: 1250),
      );
      expect(byName['particleCount']!.value, 3000);
      expect(byName['isUsingWorker']!.value, isTrue);
      expect(byName['isUsingWorker']!.toDescription(), 'using worker');
      expect(byName['adaptiveLevel']!.value, 1);

      final noWorkerBuilder = DiagnosticPropertiesBuilder();
      BlobStats.empty.debugFillProperties(noWorkerBuilder);
      final isUsingWorkerProp = noWorkerBuilder.properties
          .firstWhere((p) => p.name == 'isUsingWorker') as FlagProperty;
      expect(isUsingWorkerProp.value, isFalse);
      expect(isUsingWorkerProp.isFiltered(DiagnosticLevel.info), isTrue);
    });

    test('empty, typedef alias, and toString format cleanly', () {
      const BlobFrameStats aliasStats = BlobStats.empty;
      expect(aliasStats.fps, 0.0);
      expect(aliasStats.averageComputeTime, Duration.zero);
      expect(aliasStats.particleCount, 0);
      expect(aliasStats.isUsingWorker, isFalse);
      expect(aliasStats.adaptiveLevel, 0);

      expect(
        BlobStats.empty.toString(),
        'BlobStats(fps: 0.0, compute: 0.00 ms, particles: 0, worker: false)',
      );
      expect(
        base.toString(),
        'BlobStats(fps: 60.0, compute: 1.25 ms, particles: 3000, worker: true, adaptive level: 1)',
      );
    });
  });
}
