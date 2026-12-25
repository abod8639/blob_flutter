import 'package:blob_flutter/blob_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BlobPlayback', () {
    test(
        'debugFillProperties exposes autoPlay, pauseWhen, and respectReducedMotion',
        () {
      const playing = BlobPlayback(
        autoPlay: true,
        pauseWhen: {BlobPauseReason.offscreen, BlobPauseReason.idle},
        respectReducedMotion: true,
      );
      final playingBuilder = DiagnosticPropertiesBuilder();
      playing.debugFillProperties(playingBuilder);

      final playingByName = {
        for (final p in playingBuilder.properties) p.name: p,
      };
      expect(
          playingByName.keys,
          containsAll([
            'autoPlay',
            'pauseWhen',
            'respectReducedMotion',
          ]));
      expect(playingByName['autoPlay']!.value, isTrue);
      expect(playingByName['autoPlay']!.toDescription(), 'autoPlay');
      expect(
        playingByName['pauseWhen']!.value,
        {BlobPauseReason.offscreen, BlobPauseReason.idle},
      );
      expect(playingByName['respectReducedMotion']!.value, isTrue);
      expect(
        playingByName['respectReducedMotion']!.toDescription(),
        'respects reduced motion',
      );

      const paused = BlobPlayback(
        autoPlay: false,
        pauseWhen: {},
        respectReducedMotion: false,
      );
      final pausedBuilder = DiagnosticPropertiesBuilder();
      paused.debugFillProperties(pausedBuilder);

      final pausedByName = {
        for (final p in pausedBuilder.properties) p.name: p,
      };
      expect(pausedByName['autoPlay']!.value, isFalse);
      expect(pausedByName['autoPlay']!.toDescription(), 'paused');
      expect(pausedByName['pauseWhen']!.value, isEmpty);
      expect(pausedByName['respectReducedMotion']!.value, isFalse);
      expect(
        pausedByName['respectReducedMotion']!.toDescription(),
        'ignores reduced motion',
      );

      const defaultPlayback = BlobPlayback();
      final defaultBuilder = DiagnosticPropertiesBuilder();
      defaultPlayback.debugFillProperties(defaultBuilder);
      final autoPlayProp = defaultBuilder.properties
          .firstWhere((p) => p.name == 'autoPlay') as FlagProperty;
      expect(autoPlayProp.value, isNull);
    });

    test('equality, hashCode, and copyWith behave consistently', () {
      final observer = RouteObserver<ModalRoute<dynamic>>();
      final a = BlobPlayback(
        autoPlay: true,
        pauseWhen: const {BlobPauseReason.idle, BlobPauseReason.offscreen},
        respectReducedMotion: false,
        routeObserver: observer,
      );
      final b = BlobPlayback(
        autoPlay: true,
        pauseWhen: const {BlobPauseReason.offscreen, BlobPauseReason.idle},
        respectReducedMotion: false,
        routeObserver: observer,
      );

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a == Object(), isFalse);

      final cleared = a.copyWith(autoPlay: null, routeObserver: null);
      expect(cleared.autoPlay, isNull);
      expect(cleared.routeObserver, isNull);
      expect(cleared, isNot(equals(a)));
    });
  });
}
