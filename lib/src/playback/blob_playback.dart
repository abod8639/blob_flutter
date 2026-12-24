import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Triggers that cause a [BlobFlutter] animation loop to pause automatically.
enum BlobPauseReason {
  /// Pauses when the widget scrolls outside the visible viewport.
  offscreen,

  /// Pauses when the app transitions to the background, inactive, or hidden state.
  appInBackground,

  /// Pauses when the navigation route hosting the widget is covered or pushed over.
  routeCovered,

  /// Pauses when playback speed is zero and no touch/interaction inertia remains.
  idle,
}

/// Playback and lifecycle configuration for a [BlobFlutter] widget.
///
/// Encapsulates automatic pause conditions, initial auto-play state, and accessibility
/// considerations into a single immutable configuration.
///
/// ```dart
/// BlobFlutter(
///   playback: BlobPlayback(
///     pauseWhen: {
///       BlobPauseReason.offscreen,
///       BlobPauseReason.appInBackground,
///     },
///     respectReducedMotion: true,
///   ),
/// )
/// ```
@immutable
class BlobPlayback with Diagnosticable {
  /// Default set of reasons that pause the animation loop to conserve battery and CPU/GPU.
  static const Set<BlobPauseReason> defaultPauseReasons = {
    BlobPauseReason.offscreen,
    BlobPauseReason.appInBackground,
    BlobPauseReason.routeCovered,
    BlobPauseReason.idle,
  };

  /// Never automatically pause the blob animation under any condition.
  static const BlobPlayback continuous = BlobPlayback(
    pauseWhen: {},
    respectReducedMotion: false,
  );

  /// Whether the animation loop starts playing automatically upon initial build.
  ///
  /// Defaults to `true` in production, or `false` in test environments unless
  /// `BlobFlutter.autoPlayInTests` is enabled.
  final bool? autoPlay;

  /// The set of conditions that will automatically halt the animation ticker.
  final Set<BlobPauseReason> pauseWhen;

  /// Whether to automatically pause the animation loop and render a single static
  /// frame when the system requests reduced motion (`MediaQueryData.disableAnimations`).
  final bool respectReducedMotion;

  /// Optional [RouteObserver] to subscribe to for navigation route events.
  ///
  /// While [BlobPauseReason.routeCovered] automatically detects transitions via
  /// [ModalRoute], providing a [routeObserver] provides secondary confirmation.
  final RouteObserver<ModalRoute<dynamic>>? routeObserver;

  /// Creates a playback configuration.
  const BlobPlayback({
    this.autoPlay,
    this.pauseWhen = defaultPauseReasons,
    this.respectReducedMotion = true,
    this.routeObserver,
  });

  static const Object _unset = Object();

  /// Creates a copy with the given fields replaced.
  ///
  /// Pass `autoPlay: null` or `routeObserver: null` explicitly to clear them.
  BlobPlayback copyWith({
    Object? autoPlay = _unset,
    Set<BlobPauseReason>? pauseWhen,
    bool? respectReducedMotion,
    Object? routeObserver = _unset,
  }) {
    return BlobPlayback(
      autoPlay: identical(autoPlay, _unset) ? this.autoPlay : autoPlay as bool?,
      pauseWhen: pauseWhen ?? this.pauseWhen,
      respectReducedMotion: respectReducedMotion ?? this.respectReducedMotion,
      routeObserver: identical(routeObserver, _unset)
          ? this.routeObserver
          : routeObserver as RouteObserver<ModalRoute<dynamic>>?,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BlobPlayback &&
          other.autoPlay == autoPlay &&
          setEquals(other.pauseWhen, pauseWhen) &&
          other.respectReducedMotion == respectReducedMotion &&
          other.routeObserver == routeObserver;

  @override
  int get hashCode => Object.hash(
        autoPlay,
        Object.hashAllUnordered(pauseWhen),
        respectReducedMotion,
        routeObserver,
      );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(FlagProperty('autoPlay',
          value: autoPlay, ifTrue: 'autoPlay', ifFalse: 'paused'))
      ..add(IterableProperty<BlobPauseReason>('pauseWhen', pauseWhen))
      ..add(FlagProperty('respectReducedMotion',
          value: respectReducedMotion,
          ifTrue: 'respects reduced motion',
          ifFalse: 'ignores reduced motion'));
  }
}
