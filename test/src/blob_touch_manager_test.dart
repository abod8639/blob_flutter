import 'dart:typed_data';
import 'package:blob_flutter/src/interaction/blob_touch_manager.dart';
// ignore: deprecated_member_use
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BlobTouchManager Tests', () {
    test('initial state has empty lists and empty Float32List', () {
      final manager = BlobTouchManager();
      expect(manager.activeTouches, isEmpty);
      expect(manager.localTouches, isEmpty);
      expect(manager.localTouchesFlat, isEmpty);
      expect(manager.encodedTouches, isEmpty);
    });

    test('updateActiveTouches updates active touches list', () {
      final manager = BlobTouchManager();
      final touches = [const Offset(10, 20), const Offset(30, 40)];
      manager.updateActiveTouches(touches);
      expect(manager.activeTouches, touches);
    });

    testWidgets(
        'updateLocalTouches transforms coordinates and encodes Float32List with RenderBox',
        (tester) async {
      final manager = BlobTouchManager();
      late BuildContext savedContext;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 50.0, top: 100.0),
                child: Builder(
                  builder: (context) {
                    savedContext = context;
                    return const SizedBox(width: 200, height: 200);
                  },
                ),
              ),
            ),
          ),
        ),
      );

      // Global coordinates: (60, 120) and (150, 250)
      // Local coordinates should be: (60 - 50, 120 - 100) = (10, 20) and (150 - 50, 250 - 100) = (100, 150)
      manager.updateActiveTouches([
        const Offset(60, 120),
        const Offset(150, 250),
      ]);

      manager.updateLocalTouches(savedContext);

      expect(manager.localTouches.length, 2);
      expect(manager.localTouches[0], const Offset(10, 20));
      expect(manager.localTouches[1], const Offset(100, 150));

      final Float32List encoded = manager.encodedTouches;
      expect(encoded.length, 4);
      expect(encoded[0], 10.0);
      expect(encoded[1], 20.0);
      expect(encoded[2], 100.0);
      expect(encoded[3], 150.0);
      expect(manager.localTouchesFlat, encoded);

      // Verify caching: calling updateLocalTouches again does not reallocate encodedTouches
      final prevBuffer = manager.encodedTouches;
      manager.updateLocalTouches(savedContext);
      expect(identical(manager.encodedTouches, prevBuffer), true);

      // Re-use cached RenderBox when touches change while still attached (covers box != null && box.attached)
      manager.updateActiveTouches([
        const Offset(70, 130),
      ]);
      manager.updateLocalTouches(savedContext);
      expect(manager.localTouches.length, 1);
      expect(manager.localTouches[0], const Offset(20, 30));

      // When cached box becomes unattached (!box.attached)
      await tester.pumpWidget(const SizedBox());
      manager.updateActiveTouches([
        const Offset(80, 140),
      ]);
      manager.updateLocalTouches(savedContext);
      expect(manager.localTouches.length, 1);
      expect(manager.localTouches[0], const Offset(80, 140));

      // Clear touches
      manager.updateActiveTouches([]);
      manager.updateLocalTouches(savedContext);
      expect(manager.localTouches, isEmpty);
      expect(manager.encodedTouches, isEmpty);
    });

    testWidgets(
        'updateLocalTouches falls back to global touches when RenderBox is unattached',
        (tester) async {
      final manager = BlobTouchManager();
      late BuildContext savedContext;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              savedContext = context;
              return const Placeholder();
            },
          ),
        ),
      );

      // Unmount the widget tree so savedContext has an unattached RenderBox
      await tester.pumpWidget(const SizedBox());

      manager.updateActiveTouches([const Offset(45, 90)]);
      manager.updateLocalTouches(savedContext);

      expect(manager.localTouches.length, 1);
      expect(manager.localTouches[0], const Offset(45, 90));
      expect(manager.encodedTouches.length, 2);
      expect(manager.encodedTouches[0], 45.0);
      expect(manager.encodedTouches[1], 90.0);
    });

    test(
        'updateLocalTouches sets box to null when findRenderObject returns unattached or null RenderObject (L46-L48)',
        () {
      final manager = BlobTouchManager();

      // Case 1: findRenderObject returns null (ro is not RenderBox)
      manager.updateActiveTouches([const Offset(15, 25)]);
      manager.updateLocalTouches(_CustomRenderObjectContext(null));
      expect(manager.localTouches, [const Offset(15, 25)]);
      expect(manager.encodedTouches, [15.0, 25.0]);

      // Case 2: findRenderObject returns an unattached RenderBox (!ro.attached)
      manager.updateActiveTouches([const Offset(35, 45)]);
      manager.updateLocalTouches(
          _CustomRenderObjectContext(_UnattachedRenderBox()));
      expect(manager.localTouches, [const Offset(35, 45)]);
      expect(manager.encodedTouches, [35.0, 45.0]);
    });

    test(
        'updateLocalTouches catches exception from findRenderObject and sets box to null (L49-L51)',
        () {
      final manager = BlobTouchManager();
      manager.updateActiveTouches([const Offset(50, 60)]);

      manager.updateLocalTouches(_ThrowingRenderObjectContext());
      expect(manager.localTouches, [const Offset(50, 60)]);
      expect(manager.encodedTouches, [50.0, 60.0]);
    });

    testWidgets(
        'updateLocalTouches sets box to null when cached box becomes unattached and findRenderObject returns null or unattached (L46-L48)',
        (tester) async {
      final manager = BlobTouchManager();
      late BuildContext savedContext;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                savedContext = context;
                return const SizedBox(width: 100, height: 100);
              },
            ),
          ),
        ),
      );
      await tester.pump();

      // Step 1: Cache the attached RenderBox
      manager.updateActiveTouches([const Offset(50, 50)]);
      manager.updateLocalTouches(savedContext);
      expect(manager.localTouches, [const Offset(50, 50)]);

      // Step 2: Unmount Scaffold cleanly so cached box is detached
      await tester.pumpWidget(const SizedBox());

      // Step 3: Now call updateLocalTouches with a context returning null.
      // Since cachedBox is unattached (!box.attached), it attempts findRenderObject(),
      // which returns null, executing the else branch: box = null (L46-L48).
      manager.updateActiveTouches([const Offset(60, 60)]);
      manager.updateLocalTouches(_CustomRenderObjectContext(null));
      expect(manager.localTouches, [const Offset(60, 60)]);
      expect(manager.encodedTouches, [60.0, 60.0]);

      // Step 4: Also test with an unattached RenderBox returned from findRenderObject
      manager.updateActiveTouches([const Offset(70, 70)]);
      manager.updateLocalTouches(
          _CustomRenderObjectContext(_UnattachedRenderBox()));
      expect(manager.localTouches, [const Offset(70, 70)]);
      expect(manager.encodedTouches, [70.0, 70.0]);
    });
  });
}

class _CustomRenderObjectContext extends Fake implements BuildContext {
  final RenderObject? _renderObject;
  _CustomRenderObjectContext(this._renderObject);

  @override
  RenderObject? findRenderObject() => _renderObject;
}

class _ThrowingRenderObjectContext extends Fake implements BuildContext {
  @override
  RenderObject? findRenderObject() {
    throw Exception('Simulated findRenderObject failure');
  }
}

class _UnattachedRenderBox extends RenderBox {}
