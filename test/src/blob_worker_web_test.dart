import 'dart:typed_data';
import 'package:blob_flutter/blob_flutter.dart' hide BlobWorker;
import 'package:blob_flutter/src/workers/blob_compute_params.dart';
import 'package:blob_flutter/src/workers/blob_worker_web.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BlobWorker Web Stub Tests', () {
    test('executes synchronous math and returns valid Float32List buffer',
        () async {
      final worker = BlobWorker();
      const count = 40;
      final sphere = BlobMath.generateFibonacciSphere(count);

      await worker.init(sphere, count);

      final params = ProjectParamsFlat(
        count: count,
        radius: 100.0,
        scale: 1.0,
        centerOffsetX: 0.0,
        centerOffsetY: 0.0,
        blobiness: 1.0,
        dispersion: 0.0,
        rotationX: 0.0,
        rotationY: 0.0,
        time: 1.0,
        viewportWidth: 400.0,
        viewportHeight: 400.0,
        encodedTouches: Float32List(0),
        autoRotationSpeed: 0.5,
        noiseFrequency: 1.0,
        viewDistance: 2.0,
        noiseTypeIndex: BlobNoiseType.simplex.index,
        touchRadiusFactor: 1.0,
      );

      final result = await worker.compute(params);
      expect(result, isNotNull);
      expect(result!.length, count * 2);

      for (int i = 0; i < result.length; i++) {
        expect(result[i].isNaN, false);
        expect(result[i].isInfinite, false);
      }

      // dispose is safe no-op
      worker.dispose();
    });

    test(
        'reallocates _output buffer when params.count does not match initial count (L46)',
        () async {
      final worker = BlobWorker();
      const initialCount = 40;
      final sphere = BlobMath.generateFibonacciSphere(initialCount);
      await worker.init(sphere, initialCount);

      const newCount = 60;
      final params = ProjectParamsFlat(
        count: newCount,
        radius: 100.0,
        scale: 1.0,
        centerOffsetX: 0.0,
        centerOffsetY: 0.0,
        blobiness: 1.0,
        dispersion: 0.0,
        rotationX: 0.0,
        rotationY: 0.0,
        time: 1.0,
        viewportWidth: 400.0,
        viewportHeight: 400.0,
        encodedTouches: Float32List(0),
        autoRotationSpeed: 0.5,
        noiseFrequency: 1.0,
        viewDistance: 2.0,
        noiseTypeIndex: BlobNoiseType.simplex.index,
        touchRadiusFactor: 1.0,
      );

      final result = await worker.compute(params);
      expect(result, isNotNull);
      expect(result!.length, newCount * 2);

      worker.dispose();
      expect(await worker.compute(params), isNull);
    });

    test('computes without interleaving and resets _frameIndex (L93-L95)',
        () async {
      final worker = BlobWorker();
      const count = 30;
      final sphere = BlobMath.generateFibonacciSphere(count);
      await worker.init(sphere, count);

      final interleaved = ProjectParamsFlat(
        count: count,
        radius: 100.0,
        scale: 1.0,
        centerOffsetX: 0.0,
        centerOffsetY: 0.0,
        blobiness: 1.0,
        dispersion: 0.0,
        rotationX: 0.0,
        rotationY: 0.0,
        time: 1.0,
        viewportWidth: 400.0,
        viewportHeight: 400.0,
        encodedTouches: Float32List(0),
        autoRotationSpeed: 0.5,
        noiseFrequency: 1.0,
        viewDistance: 2.0,
        noiseTypeIndex: BlobNoiseType.harmonic.index,
        touchRadiusFactor: 1.0,
        isComplex: true,
        webTemporalInterleaving: true,
      );
      expect(await worker.compute(interleaved), isNotNull);
      expect(await worker.compute(interleaved), isNotNull);

      final nonInterleaved = ProjectParamsFlat(
        count: count,
        radius: 100.0,
        scale: 1.0,
        centerOffsetX: 0.0,
        centerOffsetY: 0.0,
        blobiness: 1.0,
        dispersion: 0.0,
        rotationX: 0.0,
        rotationY: 0.0,
        time: 1.5,
        viewportWidth: 400.0,
        viewportHeight: 400.0,
        encodedTouches: Float32List(0),
        autoRotationSpeed: 0.5,
        noiseFrequency: 1.0,
        viewDistance: 2.0,
        noiseTypeIndex: BlobNoiseType.harmonic.index,
        touchRadiusFactor: 1.0,
        isComplex: false,
        webTemporalInterleaving: false,
      );
      final result = await worker.compute(nonInterleaved);
      expect(result, isNotNull);
      expect(result!.length, count * 2);

      worker.dispose();
    });
  });
}
