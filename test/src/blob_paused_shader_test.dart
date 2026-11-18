import 'package:blob_flutter/src/blob_flutter_widget.dart';
import 'package:blob_flutter/src/blob_painter.dart';
import 'package:blob_flutter/src/blob_shader_coordinator.dart';
import 'package:blob_flutter/src/playback/blob_playback.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
      'a paused blob pushes shader uniforms once the shader finishes loading',
      (tester) async {
    int uniformPushes = 0;
    BlobShaderCoordinator.debugOnUpdateDynamicUniforms = () => uniformPushes++;
    // Hold the shader back until the first static frame has been drawn.
    final shaderGate = Completer<void>();
    BlobShaderCoordinator.debugBeforeShaderReady = () => shaderGate.future;
    addTearDown(() {
      BlobShaderCoordinator.debugOnUpdateDynamicUniforms = null;
      BlobShaderCoordinator.debugBeforeShaderReady = null;
    });

    await tester.pumpWidget(const MaterialApp(
      home: Center(
        child: SizedBox(
          width: 200,
          height: 200,
          child: BlobFlutter(playback: BlobPlayback(autoPlay: false)),
        ),
      ),
    ));
    await tester.pump();

    BlobPainter painter() => tester
        .widget<CustomPaint>(find.descendant(
          of: find.byType(BlobFlutter),
          matching: find.byType(CustomPaint),
        ))
        .painter! as BlobPainter;

    final int pushesBeforeLoad = uniformPushes;
    expect(painter().shader, isNull);

    // Let the real asset load complete, then release the shader.
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)));
    shaderGate.complete();
    await tester.pump();
    await tester.pump();

    expect(painter().shader, isNotNull);
    // Without a ticker, a static frame is the only chance to push the new
    // shader's uniforms; otherwise the blob renders black.
    expect(uniformPushes, greaterThan(pushesBeforeLoad));
  });
}
