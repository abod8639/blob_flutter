import 'package:blob_flutter/blob_flutter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:example/main.dart';

void main() {
  testWidgets('BlobExampleApp smoke test and preset switching', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const BlobExampleApp());
    expect(find.byType(BlobShowcasePage), findsOneWidget);
    expect(find.byType(BlobFlutter), findsOneWidget);
    expect(find.text('Blob Flutter 3D'), findsOneWidget);
    expect(
      find.text('Drag to rotate • Pinch to scale • Tap to disperse'),
      findsOneWidget,
    );

    // Initial preset is Neon
    var blobWidget = tester.widget<BlobFlutter>(find.byType(BlobFlutter));
    expect(blobWidget.style?.colors, equals(BlobStyle.neon.colors));

    // Switch to Ocean
    await tester.tap(find.text('Ocean'));
    await tester.pump();
    blobWidget = tester.widget<BlobFlutter>(find.byType(BlobFlutter));
    expect(blobWidget.style?.colors, equals(BlobStyle.ocean.colors));

    // Switch to Calm
    await tester.tap(find.text('Calm'));
    await tester.pump();
    blobWidget = tester.widget<BlobFlutter>(find.byType(BlobFlutter));
    expect(blobWidget.style?.colors, equals(BlobStyle.calm.colors));

    // Switch back to Neon
    await tester.tap(find.text('Neon'));
    await tester.pump();
    blobWidget = tester.widget<BlobFlutter>(find.byType(BlobFlutter));
    expect(blobWidget.style?.colors, equals(BlobStyle.neon.colors));

    // Perform a drag gesture on the blob to verify touch interactivity
    final blobLocation = tester.getCenter(find.byType(BlobFlutter));
    final gesture = await tester.startGesture(blobLocation);
    await gesture.moveBy(const Offset(30, -20));
    await tester.pump();
    await gesture.up();
    await tester.pump();
  });
}
