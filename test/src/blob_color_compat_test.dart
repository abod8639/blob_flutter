import 'dart:ui';
import 'package:blob_flutter/src/rendering/blob_color_compat.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BlobColorCompat Extension Tests', () {
    test('explicit extension invocation returns normalized channels [0.0, 1.0]',
        () {
      const transparentBlack = Color(0x00000000);
      expect(BlobColorCompat(transparentBlack).a, 0.0);
      expect(BlobColorCompat(transparentBlack).r, 0.0);
      expect(BlobColorCompat(transparentBlack).g, 0.0);
      expect(BlobColorCompat(transparentBlack).b, 0.0);

      const opaqueWhite = Color(0xFFFFFFFF);
      expect(BlobColorCompat(opaqueWhite).a, 1.0);
      expect(BlobColorCompat(opaqueWhite).r, 1.0);
      expect(BlobColorCompat(opaqueWhite).g, 1.0);
      expect(BlobColorCompat(opaqueWhite).b, 1.0);

      const pureRed = Color(0xFFFF0000);
      expect(BlobColorCompat(pureRed).a, 1.0);
      expect(BlobColorCompat(pureRed).r, 1.0);
      expect(BlobColorCompat(pureRed).g, 0.0);
      expect(BlobColorCompat(pureRed).b, 0.0);

      const pureGreen = Color(0xFF00FF00);
      expect(BlobColorCompat(pureGreen).a, 1.0);
      expect(BlobColorCompat(pureGreen).r, 0.0);
      expect(BlobColorCompat(pureGreen).g, 1.0);
      expect(BlobColorCompat(pureGreen).b, 0.0);

      const pureBlue = Color(0xFF0000FF);
      expect(BlobColorCompat(pureBlue).a, 1.0);
      expect(BlobColorCompat(pureBlue).r, 0.0);
      expect(BlobColorCompat(pureBlue).g, 0.0);
      expect(BlobColorCompat(pureBlue).b, 1.0);

      const testColor = Color(0x80336699);
      expect(BlobColorCompat(testColor).a, closeTo(128 / 255.0, 0.001));
      expect(BlobColorCompat(testColor).r, closeTo(51 / 255.0, 0.001));
      expect(BlobColorCompat(testColor).g, closeTo(102 / 255.0, 0.001));
      expect(BlobColorCompat(testColor).b, closeTo(153 / 255.0, 0.001));
    });

    test('member access in scope resolves a, r, g, b correctly', () {
      const color = Color(0x40123456);
      expect(color.a, closeTo(64 / 255.0, 0.01));
      expect(color.r, closeTo(18 / 255.0, 0.01));
      expect(color.g, closeTo(52 / 255.0, 0.01));
      expect(color.b, closeTo(86 / 255.0, 0.01));
    });
  });
}
