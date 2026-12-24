import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Manages viewport visibility, navigation route awareness, and application lifecycle tracking for [BlobFlutter].
///
/// Automatically pauses tickers and computation when:
/// - The widget scrolls offscreen outside the visible viewport (with a 50px buffer).
/// - The application transitions to the background ([AppLifecycleState.paused],
///   [AppLifecycleState.inactive], or [AppLifecycleState.hidden]).
/// - The navigation route hosting the widget is covered, pushed over, or inactive.
class BlobVisibilityManager implements RouteAware {
  /// Callback triggered whenever visibility or background state changes.
  final VoidCallback onStateChanged;

  bool _isAppInBackground = false;
  bool _isOffscreen = false;
  bool _isRouteHidden = false;
  bool _isReducedMotion = false;
  List<ScrollPosition> _scrollPositions = const [];
  int _visibilityTickCounter = 0;
  VoidCallback? _scrollListener;
  Timer? _offscreenRecheckTimer;
  BuildContext? _lastContext;

  ModalRoute<dynamic>? _modalRoute;
  Animation<double>? _secondaryAnimation;
  RouteObserver<ModalRoute<dynamic>>? _routeObserver;

  /// Whether the widget has detected that the application is in background/inactive state.
  bool get isAppInBackground => _isAppInBackground;

  /// Whether the widget has detected that it is currently outside the screen viewport.
  bool get isOffscreen => _isOffscreen;

  /// Whether the widget's hosting route is currently hidden or covered by another route.
  bool get isRouteHidden => _isRouteHidden;

  /// Whether reduced motion has been requested by the platform via [MediaQueryData.disableAnimations].
  bool get isReducedMotion => _isReducedMotion;

  BlobVisibilityManager({required this.onStateChanged});

  /// Updates scroll and route listeners, performing initial visibility checks after layout.
  void updateDependencies({
    required BuildContext context,
    required bool autoPauseOffscreen,
    bool autoPauseOnRouteChange = true,
    RouteObserver<ModalRoute<dynamic>>? routeObserver,
    bool respectReducedMotion = true,
  }) {
    _lastContext = context;
    _updateReducedMotion(context, respectReducedMotion);
    _updateScrollListener(context, autoPauseOffscreen);
    _updateRouteDependencies(
      context: context,
      autoPauseOnRouteChange: autoPauseOnRouteChange,
      routeObserver: routeObserver,
    );
    if (autoPauseOffscreen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        checkVisibility(
            context: context, autoPauseOffscreen: autoPauseOffscreen);
      });
    }
  }

  void _updateReducedMotion(BuildContext context, bool respectReducedMotion) {
    if (!respectReducedMotion) {
      if (_isReducedMotion) {
        _isReducedMotion = false;
        onStateChanged();
      }
      return;
    }
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations != _isReducedMotion) {
      _isReducedMotion = disableAnimations;
      onStateChanged();
    }
  }

  void _updateRouteDependencies({
    required BuildContext context,
    required bool autoPauseOnRouteChange,
    required RouteObserver<ModalRoute<dynamic>>? routeObserver,
  }) {
    if (!autoPauseOnRouteChange) {
      _routeObserver?.unsubscribe(this);
      _routeObserver = null;
      _secondaryAnimation?.removeStatusListener(_onSecondaryAnimationStatus);
      _secondaryAnimation = null;
      _modalRoute = null;
      if (_isRouteHidden) {
        _isRouteHidden = false;
        onStateChanged();
      }
      return;
    }

    final newRoute = ModalRoute.of(context);
    if (newRoute != _modalRoute) {
      _secondaryAnimation?.removeStatusListener(_onSecondaryAnimationStatus);
      _modalRoute = newRoute;
      _secondaryAnimation = newRoute?.secondaryAnimation;
      _secondaryAnimation?.addStatusListener(_onSecondaryAnimationStatus);

      if (_routeObserver != null && _modalRoute != null) {
        _routeObserver!.subscribe(this, _modalRoute!);
      }
    }

    if (routeObserver != _routeObserver) {
      _routeObserver?.unsubscribe(this);
      _routeObserver = routeObserver;
      if (_routeObserver != null && _modalRoute != null) {
        _routeObserver!.subscribe(this, _modalRoute!);
      }
    }

    _evaluateRouteVisibility(autoPauseOnRouteChange: autoPauseOnRouteChange);
  }

  void _onSecondaryAnimationStatus(AnimationStatus status) {
    _evaluateRouteVisibility(autoPauseOnRouteChange: true);
  }

  void _evaluateRouteVisibility({required bool autoPauseOnRouteChange}) {
    if (!autoPauseOnRouteChange || _modalRoute == null) {
      if (_isRouteHidden) {
        _isRouteHidden = false;
        onStateChanged();
      }
      return;
    }

    // A route is covered if it is not current and secondaryAnimation is completed or not in forward transition
    final isCovered = !_modalRoute!.isCurrent &&
        (_secondaryAnimation == null ||
            _secondaryAnimation!.status != AnimationStatus.forward);

    if (isCovered != _isRouteHidden) {
      _isRouteHidden = isCovered;
      onStateChanged();
    }
  }

  // ── RouteAware Callbacks ───────────────────────────────────────────────────

  @override
  void didPush() {
    _evaluateRouteVisibility(autoPauseOnRouteChange: true);
  }

  @override
  void didPop() {}

  @override
  void didPushNext() {
    if (!_isRouteHidden) {
      _isRouteHidden = true;
      onStateChanged();
    }
  }

  @override
  void didPopNext() {
    if (_isRouteHidden) {
      _isRouteHidden = false;
      onStateChanged();
    }
  }

  void _updateScrollListener(BuildContext context, bool autoPauseOffscreen) {
    final newPositions = _collectScrollPositions(context);
    if (listEquals(newPositions, _scrollPositions)) return;
    _removeScrollListeners();
    _scrollPositions = newPositions;
    if (_scrollPositions.isNotEmpty) {
      void listener() => _onScrollUpdated(context, autoPauseOffscreen);
      _scrollListener = listener;
      for (final position in _scrollPositions) {
        position.addListener(listener);
      }
    }
  }

  /// Positions of every enclosing [Scrollable], nearest first.
  ///
  /// Listening only to the nearest one would miss the outer scroll of nested
  /// scrollables (e.g. a horizontal carousel inside a vertical list), leaving
  /// the blob paused after it scrolls back into view.
  static List<ScrollPosition> _collectScrollPositions(BuildContext context) {
    final positions = <ScrollPosition>[];
    ScrollableState? scrollable = Scrollable.maybeOf(context);
    while (scrollable != null) {
      positions.add(scrollable.position);
      scrollable =
          scrollable.context.findAncestorStateOfType<ScrollableState>();
    }
    return positions;
  }

  void _removeScrollListeners() {
    final listener = _scrollListener;
    if (listener != null) {
      for (final position in _scrollPositions) {
        try {
          position.removeListener(listener);
        } catch (_) {}
      }
    }
    _scrollPositions = const [];
    _scrollListener = null;
  }

  void _onScrollUpdated(BuildContext context, bool autoPauseOffscreen) {
    if (!autoPauseOffscreen) return;
    checkVisibility(context: context, autoPauseOffscreen: autoPauseOffscreen);
  }

  void _setOffscreen(bool isOff, {required bool autoPauseOffscreen}) {
    if (isOff == _isOffscreen) return;
    _isOffscreen = isOff;
    if (_isOffscreen && autoPauseOffscreen) {
      _startOffscreenRecheckTimer();
    } else {
      _stopOffscreenRecheckTimer();
    }
    onStateChanged();
  }

  void _startOffscreenRecheckTimer() {
    if (_offscreenRecheckTimer != null) return;
    _offscreenRecheckTimer = Timer.periodic(
      const Duration(milliseconds: 500),
      (_) {
        final ctx = _lastContext;
        if (ctx == null || !ctx.mounted) {
          _stopOffscreenRecheckTimer();
          return;
        }
        if (isRenderObjectVisible(ctx)) {
          _setOffscreen(false, autoPauseOffscreen: true);
        }
      },
    );
  }

  void _stopOffscreenRecheckTimer() {
    _offscreenRecheckTimer?.cancel();
    _offscreenRecheckTimer = null;
  }

  /// Checks if the widget's render object overlaps the screen viewport.
  void checkVisibility({
    required BuildContext context,
    required bool autoPauseOffscreen,
  }) {
    _lastContext = context;
    if (!autoPauseOffscreen) return;
    final visible = isRenderObjectVisible(context);
    _setOffscreen(!visible, autoPauseOffscreen: autoPauseOffscreen);
  }

  /// Evaluates whether the widget's render object is inside or overlapping the screen bounds,
  /// not hidden by an ancestor [Offstage]/[IndexedStack], and not concealed beneath
  /// an opaque route on the navigation stack.
  bool isRenderObjectVisible(BuildContext context) {
    if (_isRouteHidden) return false;

    final route = _modalRoute ?? ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      final secAnim = _secondaryAnimation ?? route.secondaryAnimation;
      if (secAnim == null || secAnim.status != AnimationStatus.forward) {
        return false;
      }
    }

    // Detect Offstage / IndexedStack inactive tabs so hidden blobs stop burning CPU/GPU.
    bool hiddenByOffstage = false;
    try {
      context.visitAncestorElements((element) {
        final widget = element.widget;
        if (widget is Offstage && widget.offstage) {
          hiddenByOffstage = true;
          return false;
        }
        return true;
      });
    } catch (_) {
      // Mock/fake BuildContexts in unit tests may not implement visitAncestorElements.
    }
    if (hiddenByOffstage) return false;

    final renderObject = context.findRenderObject();
    if (renderObject == null || !renderObject.attached) return true;
    if (renderObject is! RenderBox) return true;
    if (!renderObject.hasSize || renderObject.size.isEmpty) return true;

    final view = View.maybeOf(context);
    if (view == null) return true;
    final physicalSize = view.physicalSize;
    final pixelRatio = view.devicePixelRatio;
    if (pixelRatio <= 0.0 || physicalSize.isEmpty) return true;
    final screenSize = physicalSize / pixelRatio;

    try {
      final translation = renderObject.getTransformTo(null).getTranslation();
      final rect = Rect.fromLTWH(
        translation.x,
        translation.y,
        renderObject.size.width,
        renderObject.size.height,
      );

      // Pre-wake buffer of 50 logical pixels so animation wakes up slightly before entering viewport
      final screenBounds = Rect.fromLTWH(
        -50.0,
        -50.0,
        screenSize.width + 100.0,
        screenSize.height + 100.0,
      );

      return rect.overlaps(screenBounds);
    } catch (_) {
      return true;
    }
  }

  /// Periodic visibility check invoked every 30 animation ticks.
  ///
  /// Returns `true` if the widget has just become offscreen.
  bool checkTickVisibility({
    required BuildContext context,
    required bool autoPauseOffscreen,
  }) {
    if (!autoPauseOffscreen) return false;

    _visibilityTickCounter++;
    if (_visibilityTickCounter >= 30) {
      _visibilityTickCounter = 0;
      _lastContext = context;
      if (!isRenderObjectVisible(context)) {
        _setOffscreen(true, autoPauseOffscreen: autoPauseOffscreen);
        return true;
      }
    }
    return false;
  }

  /// Handles application lifecycle state transitions.
  void handleAppLifecycleState(
    AppLifecycleState state, {
    required bool autoPauseOnAppBackground,
  }) {
    if (!autoPauseOnAppBackground) return;
    // On desktop platforms (Linux, Windows, macOS) and web, `inactive` simply means
    // the window lost focus (e.g. user interacting with another window in Hyprland or desktop).
    // The window is still fully visible on screen. Only `paused` and `hidden` represent
    // genuine background / minimized states.
    final bool isDesktop = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.linux ||
            defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.macOS);

    final isBackground = state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        (!isDesktop && state == AppLifecycleState.inactive);

    if (isBackground != _isAppInBackground) {
      _isAppInBackground = isBackground;
      onStateChanged();
    }
  }

  /// Handles updates when widget properties change in `didUpdateWidget`.
  void handleWidgetUpdated({
    required BuildContext context,
    required bool oldAutoPauseOffscreen,
    required bool newAutoPauseOffscreen,
    required bool oldAutoPauseOnAppBackground,
    required bool newAutoPauseOnAppBackground,
    bool oldAutoPauseOnRouteChange = true,
    bool newAutoPauseOnRouteChange = true,
    RouteObserver<ModalRoute<dynamic>>? oldRouteObserver,
    RouteObserver<ModalRoute<dynamic>>? newRouteObserver,
    bool oldRespectReducedMotion = true,
    bool newRespectReducedMotion = true,
  }) {
    if (oldRespectReducedMotion != newRespectReducedMotion) {
      _updateReducedMotion(context, newRespectReducedMotion);
    }

    if (oldAutoPauseOffscreen != newAutoPauseOffscreen) {
      if (!newAutoPauseOffscreen) {
        _stopOffscreenRecheckTimer();
        _isOffscreen = false;
      } else {
        checkVisibility(
            context: context, autoPauseOffscreen: newAutoPauseOffscreen);
      }
      onStateChanged();
    }

    if (oldAutoPauseOnAppBackground != newAutoPauseOnAppBackground) {
      if (!newAutoPauseOnAppBackground) {
        _isAppInBackground = false;
      }
      onStateChanged();
    }

    if (oldAutoPauseOnRouteChange != newAutoPauseOnRouteChange ||
        oldRouteObserver != newRouteObserver) {
      _updateRouteDependencies(
        context: context,
        autoPauseOnRouteChange: newAutoPauseOnRouteChange,
        routeObserver: newRouteObserver,
      );
    }
  }

  /// Disposes scroll listeners, timers, and references.
  void dispose() {
    _stopOffscreenRecheckTimer();
    _lastContext = null;
    _removeScrollListeners();

    _routeObserver?.unsubscribe(this);
    _routeObserver = null;
    _secondaryAnimation?.removeStatusListener(_onSecondaryAnimationStatus);
    _secondaryAnimation = null;
    _modalRoute = null;
  }
}
