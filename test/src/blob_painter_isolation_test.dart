import 'dart:typed_data';
import 'package:blob_flutter/src/rendering/blob_painter.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const colorRed = Color(0xFFF44336);
  const colorBlue = Color(0xFF2196F3);
  const colorGreen = Color(0xFF4CAF50);
  const colorYellow = Color(0xFFFFEB3B);
  const colorAmber = Color(0xFFFFC107);

  group('BlobPainter Instance Isolation Tests', () {
    test('two BlobPainter instances do not share the same Paint object', () {
      final painter1 = BlobPainter(
        positions: Float32List(10),
        generation: 1,
        pointSize: 2.0,
        fallbackGradient:
            const LinearGradient(colors: [colorBlue, colorRed]),
        fallbackColor: colorRed,
      );

      final painter2 = BlobPainter(
        positions: Float32List(10),
        generation: 1,
        pointSize: 4.0,
        fallbackGradient:
            const LinearGradient(colors: [colorGreen, colorYellow]),
        fallbackColor: colorYellow,
      );

      expect(identical(painter1.paintInstance, painter2.paintInstance), isFalse,
          reason: 'Each BlobPainter must have an independent Paint instance');
    });

    test('custom paint parameter is respected', () {
      final customPaint = Paint()..color = colorAmber;
      final painter = BlobPainter(
        positions: Float32List(10),
        generation: 1,
        pointSize: 2.0,
        fallbackGradient:
            const LinearGradient(colors: [colorBlue, colorRed]),
        paint: customPaint,
      );

      expect(identical(painter.paintInstance, customPaint), isTrue);
    });

    test('fallbackColor mutation does not bleed between painters', () {
      final painterA = BlobPainter(
        positions: Float32List.fromList([10, 10, 20, 20]),
        generation: 1,
        pointSize: 2.0,
        fallbackGradient:
            const LinearGradient(colors: [colorRed, colorRed]),
        fallbackColor: colorRed,
      );

      final painterB = BlobPainter(
        positions: Float32List.fromList([30, 30, 40, 40]),
        generation: 1,
        pointSize: 5.0,
        fallbackGradient:
            const LinearGradient(colors: [colorBlue, colorBlue]),
        fallbackColor: colorBlue,
      );

      // Mutate painter A's paint
      painterA.paintInstance.color = colorRed;
      painterA.paintInstance.strokeWidth = 2.0;

      // Painter B's paint should have its own properties
      painterB.paintInstance.color = colorBlue;
      painterB.paintInstance.strokeWidth = 5.0;

      expect(painterA.paintInstance.color.toARGB32(), colorRed.toARGB32());
      expect(painterB.paintInstance.color.toARGB32(), colorBlue.toARGB32());
      expect(painterA.paintInstance.strokeWidth, 2.0);
      expect(painterB.paintInstance.strokeWidth, 5.0);
    });
  });
}
