import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'blob_math.dart';
import 'blob_noise_type.dart';

/// A controller for the [BlobFlutter] widget that provides programmatic
/// control over blob geometry (radius, pointSize, particleCount, scale, offset),
/// animation speed, particle physics, pinch-to-scale, and color flows.
///
/// Follows the [ChangeNotifier] contract — call [dispose] when no longer needed
/// if the controller is created externally.
///
/// Example:
/// ```dart
/// final controller = BlobController(
///   radius: 180.0,
///   pointSize: 2.5,
///   particleCount: 6000,
/// );
/// // ...
/// controller.setRadius(200.0);
/// controller.setPointSize(3.0);
/// controller.setScale(1.5);
/// controller.setCenterOffset(const Offset(20, -10));
/// controller.setNoiseType(BlobNoiseType.spiky);
/// // ...
/// controller.dispose();
/// ```
class BlobController extends ChangeNotifier {
  // ── Geometry & Topology ───────────────────────────────────────────────────
  double _radius;
  double _pointSize;
  int _particleCount;
  double _scale = 1.0;
  double _minScale = 0.1;
  double _maxScale = 10.0;
  Offset _centerOffset = Offset.zero;
  Alignment _alignment = Alignment.center;
  bool _autoFit;
  double _radiusFactor;
  bool _webTemporalInterleaving;
  int? _maxWebParticles;
  bool _isComplex;
  bool _enableDepthSort;
  bool _enableDepthCueing;
  double _depthCueingFactor;

  /// Test hook to simulate Flutter Web environment in unit tests.
  @visibleForTesting
  static bool debugOverrideIsWeb = false;

  // ── Dynamics & Noise ──────────────────────────────────────────────────────
  double _blobiness = 1.0;
  double _speed = 1.0;
  double _dispersion = 0.0;
  double _dampingFactor;
  double _autoRotationSpeed = 0.5;
  double _noiseFrequency = 1.0;
  BlobNoiseType _noiseType = BlobNoiseType.harmonic;
  BlobCustomNoiseFunction? _customNoise;
  double _viewDistance = 2.0;

  // ── Touch & Interaction ───────────────────────────────────────────────────
  double _tapScaleFactor = 0.4;
  double _touchRadiusFactor = 0.3;
  bool _hover = false;
  bool _pinchToScale = true;
  bool _dragRotation = false;
  bool _hoverRotation = false;

  // ── Color & Shaders ───────────────────────────────────────────────────────
  bool _isRainbowMode = false;
  bool _isColorAnimated = true;
  double _colorAnimationSpeed = 1.0;
  double _waveIntensity = 1.0;
  Gradient? _gradient;
  BlendMode _blendMode = BlendMode.srcOver;

  // ── Playback State ────────────────────────────────────────────────────────
  bool _isPaused = false;

  // ── Orientation / Rotation Angles ──────────────────────────────────────────
  double _baseRotationX = 0.0;
  double _baseRotationY = 0.0;
  double _dragRotationX = 0.0;
  double _dragRotationY = 0.0;

  /// Creates a [BlobController] to dynamically manipulate blob parameters at runtime.
  BlobController({
    double radius = 150.0,
    double pointSize = 2.0,
    int particleCount = 5000,
    double speed = 1.0,
    double scale = 1.0,
    double minScale = 0.1,
    double maxScale = 10.0,
    Offset centerOffset = Offset.zero,
    Alignment alignment = Alignment.center,
    double dampingFactor = 0.92,
    double tapScaleFactor = 0.4,
    double touchRadiusFactor = 0.3,
    double autoRotationSpeed = 0.5,
    double blobiness = 1.0,
    double dispersion = 0.0,
    double noiseFrequency = 1.0,
    double viewDistance = 2.0,
    double rotationX = 0.0,
    double rotationY = 0.0,
    bool hover = false,
    bool isColorAnimated = true,
    double colorAnimationSpeed = 1.0,
    double waveIntensity = 1.0,
    bool pinchToScale = true,
    bool dragRotation = false,
    bool hoverRotation = false,
    BlobNoiseType noiseType = BlobNoiseType.harmonic,
    BlobCustomNoiseFunction? customNoise,
    Gradient? gradient,
    BlendMode blendMode = BlendMode.srcOver,
    bool isPaused = false,
    bool autoFit = false,
    double radiusFactor = 0.85,
    bool webTemporalInterleaving = true,
    int? maxWebParticles = 3000,
    bool isComplex = false,
    bool enableDepthSort = true,
    bool enableDepthCueing = true,
    double depthCueingFactor = 0.4,
  })  : _radius = radius,
        _pointSize = pointSize,
        _particleCount = particleCount,
        _speed = speed,
        _scale = scale,
        _minScale = minScale,
        _maxScale = maxScale,
        _centerOffset = centerOffset,
        _alignment = alignment,
        _autoFit = autoFit,
        _radiusFactor = radiusFactor,
        _webTemporalInterleaving = webTemporalInterleaving,
        _maxWebParticles = maxWebParticles,
        _isComplex = isComplex,
        _enableDepthSort = enableDepthSort,
        _enableDepthCueing = enableDepthCueing,
        _depthCueingFactor = depthCueingFactor,
        _dampingFactor = dampingFactor,
        _tapScaleFactor = tapScaleFactor,
        _touchRadiusFactor = touchRadiusFactor,
        _autoRotationSpeed = autoRotationSpeed,
        _blobiness = blobiness,
        _dispersion = dispersion,
        _noiseFrequency = noiseFrequency,
        _viewDistance = viewDistance,
        _baseRotationX = rotationX,
        _baseRotationY = rotationY,
        _hover = hover,
        _isColorAnimated = isColorAnimated,
        _colorAnimationSpeed = colorAnimationSpeed,
        _waveIntensity = waveIntensity,
        _pinchToScale = pinchToScale,
        _dragRotation = dragRotation,
        _hoverRotation = hoverRotation,
        _noiseType = noiseType,
        _customNoise = customNoise,
        _gradient = gradient,
        _blendMode = blendMode,
        _isPaused = isPaused,
        assert(
          maxWebParticles == null || maxWebParticles > 0,
          "BlobController: 'maxWebParticles' must be positive or null (received $maxWebParticles). "
          'Example fix: BlobController(maxWebParticles: 3000).',
        ),
        assert(
          radiusFactor > 0.0 && radiusFactor <= 2.0,
          "BlobController: 'radiusFactor' must be between 0.0 and 2.0 (received $radiusFactor). "
          'Example fix: BlobController(radiusFactor: 0.85).',
        ),
        assert(
          depthCueingFactor >= 0.0 && depthCueingFactor <= 1.0,
          "BlobController: 'depthCueingFactor' must be between 0.0 and 1.0 (received $depthCueingFactor). "
          'Example fix: BlobController(depthCueingFactor: 0.4).',
        ),
        assert(
          radius > 0.0,
          "BlobController: 'radius' must be greater than 0.0 (received $radius). "
          'Example fix: BlobController(radius: 150.0).',
        ),
        assert(
          pointSize > 0.0,
          "BlobController: 'pointSize' must be greater than 0.0 (received $pointSize). "
          'Example fix: BlobController(pointSize: 2.0).',
        ),
        assert(
          particleCount > 0,
          "BlobController: 'particleCount' must be greater than 0 (received $particleCount). "
          'Example fix: BlobController(particleCount: 5000).',
        ),
        assert(
          speed >= 0.0,
          "BlobController: 'speed' must be non-negative (received $speed). "
          'Example fix: BlobController(speed: 1.0).',
        ),
        assert(
          scale > 0.0,
          "BlobController: 'scale' must be greater than 0.0 (received $scale). "
          'Example fix: BlobController(scale: 1.0).',
        ),
        assert(
          minScale > 0.0 && minScale <= maxScale,
          "BlobController: 'minScale' ($minScale) must be greater than 0.0 and less than or equal to 'maxScale' ($maxScale). "
          'Example fix: BlobController(minScale: 0.1, maxScale: 10.0).',
        ),
        assert(
          dampingFactor >= 0.0 && dampingFactor <= 1.0,
          "BlobController: 'dampingFactor' must be between 0.0 and 1.0 (received $dampingFactor). "
          'Example fix: BlobController(dampingFactor: 0.92).',
        ),
        assert(
          tapScaleFactor >= 0.0,
          "BlobController: 'tapScaleFactor' must be non-negative (received $tapScaleFactor). "
          'Example fix: BlobController(tapScaleFactor: 0.4).',
        ),
        assert(
          touchRadiusFactor >= 0.0,
          "BlobController: 'touchRadiusFactor' must be non-negative (received $touchRadiusFactor). "
          'Example fix: BlobController(touchRadiusFactor: 0.3).',
        ),
        assert(
          blobiness >= 0.0,
          "BlobController: 'blobiness' must be non-negative (received $blobiness). "
          'Example fix: BlobController(blobiness: 1.0).',
        ),
        assert(
          dispersion >= 0.0,
          "BlobController: 'dispersion' must be non-negative (received $dispersion). "
          'Example fix: BlobController(dispersion: 0.0).',
        ),
        assert(
          noiseFrequency >= 0.0,
          "BlobController: 'noiseFrequency' must be non-negative (received $noiseFrequency). "
          'Example fix: BlobController(noiseFrequency: 1.0).',
        ),
        assert(
          viewDistance > 0.0,
          "BlobController: 'viewDistance' must be greater than 0.0 (received $viewDistance). "
          'Example fix: BlobController(viewDistance: 2.0).',
        ),
        assert(
          colorAnimationSpeed >= 0.0,
          "BlobController: 'colorAnimationSpeed' must be non-negative (received $colorAnimationSpeed). "
          'Example fix: BlobController(colorAnimationSpeed: 1.0).',
        ),
        assert(
          waveIntensity >= 0.0,
          "BlobController: 'waveIntensity' must be non-negative (received $waveIntensity). "
          'Example fix: BlobController(waveIntensity: 1.0).',
        );

  // ── Geometry Getters ──────────────────────────────────────────────────────

  /// Base sphere radius in logical pixels.
  double get radius => _radius;

  /// Rendered size of each particle point in logical pixels.
  double get pointSize => _pointSize;

  /// Total number of 3D particles distributed on the sphere.
  int get particleCount => _particleCount;

  /// Effective particle count taking into account web budget constraints.
  ///
  /// On Flutter Web (`kIsWeb`), returns `min(particleCount, maxWebParticles)`
  /// if [maxWebParticles] is non-null. On Native platforms, returns [particleCount].
  int get effectiveParticleCount {
    if ((kIsWeb || debugOverrideIsWeb) &&
        _maxWebParticles != null &&
        _maxWebParticles! > 0) {
      return math.min(_particleCount, _maxWebParticles!);
    }
    return _particleCount;
  }

  /// Whether temporal interleaving is enabled on Flutter Web to alternate particle updates
  /// across successive frames for smooth 60 FPS performance on single-threaded JavaScript.
  bool get webTemporalInterleaving => _webTemporalInterleaving;

  /// Maximum particle cap automatically enforced when running on Flutter Web.
  ///
  /// Prevents single-threaded JavaScript main event loop lockups when high particle counts
  /// (e.g. 5,000 to 10,000) are configured for native platforms. Set to `null` to disable capping.
  int? get maxWebParticles => _maxWebParticles;

  /// Whether temporal interleaving / striding across frames is enabled.
  ///
  /// When `true`, particle projection is interleaved across alternating frames
  /// (even and odd strides) to cut CPU computation time in half.
  /// When `false` (default), all particles are computed fully on every frame.
  bool get isComplex => _isComplex;

  /// Whether depth sorting (Painter's algorithm: back-to-front rendering) is enabled.
  /// When `true` (default), particles are sorted by their 3D depth (Z) so that
  /// foreground particles properly occlude background particles.
  bool get enableDepthSort => _enableDepthSort;

  /// Whether depth-cueing (size attenuation across depth slices) is enabled.
  /// When `true` (default), distant particles appear smaller and nearer particles appear larger.
  bool get enableDepthCueing => _enableDepthCueing;

  /// Intensity of depth-cueing perspective scaling. Range: `[0.0, 1.0]`. Default: 0.4.
  double get depthCueingFactor => _depthCueingFactor;

  /// Current zoom/scale multiplier applied to the blob radius. Default: 1.0.
  double get scale => _scale;

  /// Minimum allowable scale limit for pinch gestures and setters.
  double get minScale => _minScale;

  /// Maximum allowable scale limit for pinch gestures and setters.
  double get maxScale => _maxScale;

  /// Pixel offset translation applied to the center of the blob projection.
  Offset get centerOffset => _centerOffset;

  /// Alignment of the blob within its parent viewport box.
  Alignment get alignment => _alignment;

  /// Effective radius after scale factor is applied (`radius * scale`).
  double get effectiveRadius => _radius * _scale;

  /// Whether the blob automatically resizes its radius to fit its container viewport.
  bool get autoFit => _autoFit;

  /// Multiplier applied to half the minimum container dimension when [autoFit] is enabled.
  /// Default: 0.85 (leaves 15% breathing room for wave undulations and particle displacement).
  double get radiusFactor => _radiusFactor;

  // ── Dynamics & Physics Getters ────────────────────────────────────────────

  /// Noise amplitude: how much the sphere surface is displaced.
  /// 0.0 = perfect sphere, higher = more distorted.
  double get blobiness => _blobiness;

  /// Animation speed multiplier. 1.0 = normal, 2.0 = double, 0.5 = half.
  double get speed => _speed;

  /// Radial dispersion. 0.0 = default shape, 1.0 = particles pushed far out.
  double get dispersion => _dispersion;

  /// Scale multiplier applied to particle dispersion on touch/tap.
  /// Range: `[0.0, 5.0]`. Default: 0.4.
  double get tapScaleFactor => _tapScaleFactor;

  /// Multiplier for the touch interaction radius.
  /// Range: `[0.1, 5.0]`. Default: 0.3.
  double get touchRadiusFactor => _touchRadiusFactor;

  /// Damping factor applied each frame: 1.0 = no decay, 0.0 = instant stop.
  /// Range: `[0.0, 1.0]`.
  double get dampingFactor => _dampingFactor;

  /// Constant background auto-rotation speed (Y-axis spin).
  double get autoRotationSpeed => _autoRotationSpeed;

  /// Noise frequency multiplier: controls how dense/spiky the waves are.
  double get noiseFrequency => _noiseFrequency;

  /// The procedural noise deformation algorithm used to shape the blob.
  BlobNoiseType get noiseType => _noiseType;

  /// User-defined procedural noise algorithm when [noiseType] is [BlobNoiseType.custom].
  BlobCustomNoiseFunction? get customNoise => _customNoise;

  /// Perspective/3D depth camera distance.
  double get viewDistance => _viewDistance;

  /// Whether hover interaction is enabled on mouse movement without clicking.
  bool get hover => _hover;

  /// Whether pinch-to-scale two-finger zoom interaction is enabled.
  bool get pinchToScale => _pinchToScale;

  /// Whether dragging/swiping rotates the blob in 3D.
  bool get dragRotation => _dragRotation;

  /// Whether moving the mouse cursor without clicking rotates the blob in 3D.
  bool get hoverRotation => _hoverRotation;

  // ── Color & Shader Getters ────────────────────────────────────────────────

  /// Whether the color gradient cycles through a rainbow sequence.
  bool get isRainbowMode => _isRainbowMode;

  /// Whether the colors animate dynamically across the blob or stay static.
  bool get isColorAnimated => _isColorAnimated;

  /// Speed of color animation/wave motion. 0.0 = static/fixed colors.
  double get colorAnimationSpeed => _colorAnimationSpeed;

  /// Wave distortion intensity applied to the color gradient.
  /// 0.0 = clean geometric gradient, 1.0 = liquid/organic wave shimmer.
  double get waveIntensity => _waveIntensity;

  /// Optional runtime gradient override.
  Gradient? get gradient => _gradient;

  /// The canvas blend mode applied when drawing particle points.
  ///
  /// Defaults to [BlendMode.srcOver]. Using additive blend modes such as
  /// [BlendMode.plus] or [BlendMode.screen] creates luminous neon and glowing cyberpunk
  /// visuals as overlapping particles accumulate brightness.
  BlendMode get blendMode => _blendMode;

  /// Current total X-axis rotation angle (pitch/tilt) in radians.
  /// Combines persistent orientation ([baseRotationX]) with active drag inertia.
  double get rotationX => _baseRotationX + _dragRotationX;

  /// Current total Y-axis rotation angle (yaw/turn) in radians.
  /// Combines persistent orientation ([baseRotationY]) with active drag inertia.
  double get rotationY => _baseRotationY + _dragRotationY;

  /// Base persistent X-axis rotation angle (pitch/tilt) in radians.
  double get baseRotationX => _baseRotationX;

  /// Base persistent Y-axis rotation angle (yaw/turn) in radians.
  double get baseRotationY => _baseRotationY;

  /// Dynamically sets the base orientation pitch angle (X-axis) in radians.
  void setRotationX(double value) {
    if (_baseRotationX != value) {
      _baseRotationX = value;
      notifyListeners();
    }
  }

  /// Dynamically sets the base orientation yaw angle (Y-axis) in radians.
  void setRotationY(double value) {
    if (_baseRotationY != value) {
      _baseRotationY = value;
      notifyListeners();
    }
  }

  /// Dynamically sets both orientation angles (pitch and yaw) in radians.
  void setRotation({double? x, double? y}) {
    bool changed = false;
    if (x != null && _baseRotationX != x) {
      _baseRotationX = x;
      changed = true;
    }
    if (y != null && _baseRotationY != y) {
      _baseRotationY = y;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  // ── Playback State & Controls ─────────────────────────────────────────────

  /// Whether the animation loop is currently paused.
  bool get isPaused => _isPaused;

  /// Pauses the rendering and calculation loop, stopping the ticker completely
  /// and reducing CPU and battery consumption to zero.
  void pause() {
    if (_isPaused) return;
    _isPaused = true;
    notifyListeners();
  }

  /// Resumes the animation loop if it was paused.
  void resume() {
    if (!_isPaused) return;
    _isPaused = false;
    notifyListeners();
  }

  /// Sets the paused state explicitly.
  void setIsPaused(bool paused) {
    if (_isPaused == paused) return;
    _isPaused = paused;
    notifyListeners();
  }

  // ── Geometry Setters ──────────────────────────────────────────────────────

  /// Dynamically sets the sphere radius. Clamped to `[1.0, 5000.0]`.
  void setRadius(double value) {
    final clamped = value.clamp(1.0, 5000.0);
    if (_radius != clamped) {
      _radius = clamped;
      notifyListeners();
    }
  }

  /// Dynamically sets the point size of rendered particles. Clamped to `[0.1, 100.0]`.
  void setPointSize(double value) {
    final clamped = value.clamp(0.1, 100.0);
    if (_pointSize != clamped) {
      _pointSize = clamped;
      notifyListeners();
    }
  }

  /// Dynamically sets the particle count. Clamped to `[10, 100000]`.
  /// This will trigger buffer reallocation and worker restart in the widget.
  void setParticleCount(int value) {
    final clamped = value.clamp(10, 100000);
    if (_particleCount != clamped) {
      _particleCount = clamped;
      notifyListeners();
    }
  }

  /// Sets whether temporal interleaving is enabled on Flutter Web.
  void setWebTemporalInterleaving(bool value) {
    if (_webTemporalInterleaving != value) {
      _webTemporalInterleaving = value;
      notifyListeners();
    }
  }

  /// Sets the maximum particle cap for Flutter Web.
  void setMaxWebParticles(int? value) {
    assert(
      value == null || value > 0,
      "BlobController: 'maxWebParticles' must be positive or null (received $value). "
      'Example fix: controller.setMaxWebParticles(3000).',
    );
    if (_maxWebParticles != value) {
      _maxWebParticles = value;
      notifyListeners();
    }
  }

  /// Sets whether temporal interleaving / striding across frames is enabled.
  void setIsComplex(bool value) {
    if (_isComplex != value) {
      _isComplex = value;
      notifyListeners();
    }
  }

  /// Sets whether depth sorting is enabled.
  void setEnableDepthSort(bool value) {
    if (_enableDepthSort != value) {
      _enableDepthSort = value;
      notifyListeners();
    }
  }

  /// Sets whether depth-cueing size attenuation is enabled.
  void setEnableDepthCueing(bool value) {
    if (_enableDepthCueing != value) {
      _enableDepthCueing = value;
      notifyListeners();
    }
  }

  /// Sets the intensity of depth-cueing perspective scaling. Clamped to `[0.0, 1.0]`.
  void setDepthCueingFactor(double value) {
    final clamped = value.clamp(0.0, 1.0);
    if (_depthCueingFactor != clamped) {
      _depthCueingFactor = clamped;
      notifyListeners();
    }
  }

  /// Dynamically sets the scale multiplier. Clamped within `[minScale, maxScale]`.
  void setScale(double value) {
    final clamped = value.clamp(_minScale, _maxScale);
    if (_scale != clamped) {
      _scale = clamped;
      notifyListeners();
    }
  }

  /// Configures the minimum and maximum allowable scale limits.
  ///
  /// Allows tests to disable debug assertions to verify the [FlutterError.reportError] fallback.
  @visibleForTesting
  static bool debugEnableAssertsInSetScaleLimits = true;

  /// In debug mode, asserts are raised immediately for invalid inputs.
  /// In profile/release mode, invalid values are reported via
  /// [FlutterError.reportError] and silently ignored.
  void setScaleLimits({double? minScale, double? maxScale}) {
    final double effectiveMin = minScale ?? _minScale;
    final double effectiveMax = maxScale ?? _maxScale;

    // Validate: minScale must be > 0 and <= effectiveMax.
    assert(() {
      if (!debugEnableAssertsInSetScaleLimits) return true;
      assert(
        effectiveMin > 0.0,
        "BlobController.setScaleLimits: 'minScale' must be > 0.0 (received $effectiveMin). "
        'Example fix: setScaleLimits(minScale: 0.1, maxScale: 10.0).',
      );
      assert(
        effectiveMin <= effectiveMax,
        "BlobController.setScaleLimits: 'minScale' ($effectiveMin) must be <= 'maxScale' ($effectiveMax). "
        'Example fix: setScaleLimits(minScale: 0.1, maxScale: 10.0).',
      );
      return true;
    }());

    if (effectiveMin <= 0.0 || effectiveMin > effectiveMax) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: ArgumentError(
          "BlobController.setScaleLimits received invalid arguments: "
          "minScale=$effectiveMin, maxScale=$effectiveMax. "
          "Requires minScale > 0.0 and minScale <= maxScale. "
          "Call was ignored.",
        ),
        library: 'blob_flutter',
        context:
            ErrorDescription('while calling BlobController.setScaleLimits'),
      ));
      return;
    }

    bool changed = false;
    if (minScale != null && minScale != _minScale) {
      _minScale = minScale;
      changed = true;
    }
    if (maxScale != null && maxScale >= _minScale && maxScale != _maxScale) {
      _maxScale = maxScale;
      changed = true;
    }
    if (changed) {
      _scale = _scale.clamp(_minScale, _maxScale);
      notifyListeners();
    }
  }

  /// Applies a relative scale factor multiplier (useful for pinch gestures).
  void applyScaleFactor(double factor) {
    if (factor <= 0.0) return;
    setScale(_scale * factor);
  }

  /// Zooms in by the given step amount (default +0.1).
  void zoomIn([double step = 0.1]) => setScale(_scale + step);

  /// Zooms out by the given step amount (default -0.1).
  void zoomOut([double step = 0.1]) => setScale(_scale - step);

  /// Dynamically sets the center pixel offset translation.
  void setCenterOffset(Offset value) {
    if (_centerOffset != value) {
      _centerOffset = value;
      notifyListeners();
    }
  }

  /// Dynamically sets the viewport alignment.
  void setAlignment(Alignment value) {
    if (_alignment != value) {
      _alignment = value;
      notifyListeners();
    }
  }

  /// Enables or disables pinch-to-scale gesture handling.
  void setPinchToScale(bool value) {
    if (_pinchToScale != value) {
      _pinchToScale = value;
      notifyListeners();
    }
  }

  /// Enables or disables automatic responsive radius calculation based on container bounds.
  void setAutoFit(bool value) {
    if (_autoFit != value) {
      _autoFit = value;
      notifyListeners();
    }
  }

  /// Sets the responsive radius multiplier when [autoFit] is enabled. Clamped to `[0.05, 2.0]`.
  void setRadiusFactor(double value) {
    final clamped = value.clamp(0.05, 2.0);
    if (_radiusFactor != clamped) {
      _radiusFactor = clamped;
      notifyListeners();
    }
  }

  // ── Dynamics & Physics Setters ────────────────────────────────────────────

  /// Sets the noise amplitude. Clamped to `[0.0, 5.0]`.
  void setBlobiness(double value) {
    final clamped = value.clamp(0.0, 5.0);
    if (_blobiness != clamped) {
      _blobiness = clamped;
      notifyListeners();
    }
  }

  /// Sets the animation speed multiplier. Clamped to `[0.0, 10.0]`.
  void setSpeed(double value) {
    final clamped = value.clamp(0.0, 10.0);
    if (_speed != clamped) {
      _speed = clamped;
      notifyListeners();
    }
  }

  /// Sets the dispersion level. Clamped to `[0.0, 3.0]`.
  void setDispersion(double value) {
    final clamped = value.clamp(0.0, 3.0);
    if (_dispersion != clamped) {
      _dispersion = clamped;
      notifyListeners();
    }
  }

  /// Sets the tap scale factor. Clamped to be non-negative.
  void setTapScaleFactor(double value) {
    final clamped = value.clamp(0.0, double.infinity);
    if (_tapScaleFactor != clamped) {
      _tapScaleFactor = clamped;
      notifyListeners();
    }
  }

  /// Sets the touch interaction radius multiplier. Clamped to `[0.1, 10.0]`.
  void setTouchRadiusFactor(double value) {
    final clamped = value.clamp(0.1, 10.0);
    if (_touchRadiusFactor != clamped) {
      _touchRadiusFactor = clamped;
      notifyListeners();
    }
  }

  /// Sets the damping factor dynamically. Clamped to `[0.0, 1.0]`.
  void setDampingFactor(double value) {
    final clamped = value.clamp(0.0, 1.0);
    if (_dampingFactor != clamped) {
      _dampingFactor = clamped;
      notifyListeners();
    }
  }

  /// Sets the background auto-rotation speed. Clamped to `[-3.0, 3.0]`.
  void setAutoRotationSpeed(double value) {
    final clamped = value.clamp(-3.0, 3.0);
    if (_autoRotationSpeed != clamped) {
      _autoRotationSpeed = clamped;
      notifyListeners();
    }
  }

  /// Sets the noise frequency multiplier. Clamped to `[0.1, 5.0]`.
  void setNoiseFrequency(double value) {
    final clamped = value.clamp(0.1, 5.0);
    if (_noiseFrequency != clamped) {
      _noiseFrequency = clamped;
      notifyListeners();
    }
  }

  /// Sets the procedural noise deformation algorithm used to shape the blob.
  void setNoiseType(BlobNoiseType value) {
    if (_noiseType != value) {
      _noiseType = value;
      notifyListeners();
    }
  }

  /// Sets the custom procedural noise function and optionally switches [noiseType]
  /// to [BlobNoiseType.custom].
  void setCustomNoise(BlobCustomNoiseFunction? value,
      {bool switchToCustom = true}) {
    if (_customNoise != value ||
        (switchToCustom && _noiseType != BlobNoiseType.custom)) {
      _customNoise = value;
      if (switchToCustom && value != null) {
        _noiseType = BlobNoiseType.custom;
      }
      notifyListeners();
    }
  }

  /// Sets the perspective camera distance. Clamped to `[0.8, 5.0]`.
  void setViewDistance(double value) {
    final clamped = value.clamp(0.8, 5.0);
    if (_viewDistance != clamped) {
      _viewDistance = clamped;
      notifyListeners();
    }
  }

  /// Sets whether the color gradient cycles through a rainbow sequence.
  void setIsRainbowMode(bool value) {
    if (_isRainbowMode != value) {
      _isRainbowMode = value;
      notifyListeners();
    }
  }

  /// Sets whether the color gradient is animated or static.
  void setIsColorAnimated(bool value) {
    if (_isColorAnimated != value) {
      _isColorAnimated = value;
      notifyListeners();
    }
  }

  /// Sets the color animation speed. Clamped to `[0.0, 10.0]`.
  void setColorAnimationSpeed(double value) {
    final clamped = value.clamp(0.0, 10.0);
    if (_colorAnimationSpeed != clamped) {
      _colorAnimationSpeed = clamped;
      notifyListeners();
    }
  }

  /// Sets the wave distortion intensity. Clamped to `[0.0, 5.0]`.
  void setWaveIntensity(double value) {
    final clamped = value.clamp(0.0, 5.0);
    if (_waveIntensity != clamped) {
      _waveIntensity = clamped;
      notifyListeners();
    }
  }

  /// Dynamically changes the gradient at runtime.
  void setGradient(Gradient? value) {
    if (_gradient != value) {
      _gradient = value;
      notifyListeners();
    }
  }

  /// Sets the canvas blend mode applied when rendering particles.
  ///
  /// Setting this to [BlendMode.plus] or [BlendMode.screen] produces vibrant
  /// glowing and neon visuals as overlapping particles accumulate brightness.
  void setBlendMode(BlendMode value) {
    if (_blendMode != value) {
      _blendMode = value;
      notifyListeners();
    }
  }

  /// Sets whether hover interaction is enabled on mouse movement without clicking.
  void setHover(bool value) {
    if (_hover != value) {
      _hover = value;
      notifyListeners();
    }
  }

  /// Alias for [setHover].
  void setIsHoverEnabled(bool value) => setHover(value);

  /// Sets whether dragging/swiping rotates the blob in 3D.
  void setDragRotation(bool value) {
    if (_dragRotation != value) {
      _dragRotation = value;
      notifyListeners();
    }
  }

  /// Sets whether moving the mouse cursor without clicking rotates the blob in 3D.
  void setHoverRotation(bool value) {
    if (_hoverRotation != value) {
      _hoverRotation = value;
      notifyListeners();
    }
  }

  // ── Drag Rotation & Damping ───────────────────────────────────────────────

  /// Adds an angular velocity impulse from a drag gesture.
  /// Delta is in screen pixels — sensitivity is applied internally.
  void addRotationImpulse(Offset delta) {
    _dragRotationX += delta.dy * 0.005;
    _dragRotationY += delta.dx * 0.005;
    notifyListeners();
  }

  /// LOGIC-02: Called every tick from the widget's animation loop.
  /// Applies exponential decay to the rotation so it naturally comes to rest.
  /// Returns true if the rotation is still non-negligible (needs repaint).
  bool applyDamping() {
    _dragRotationX *= _dampingFactor;
    _dragRotationY *= _dampingFactor;

    // Snap to zero below threshold to prevent infinite tiny values
    if (_dragRotationX.abs() < 0.0001) _dragRotationX = 0.0;
    if (_dragRotationY.abs() < 0.0001) _dragRotationY = 0.0;

    return _dragRotationX != 0.0 || _dragRotationY != 0.0;
  }

  // ── Resets ────────────────────────────────────────────────────────────────

  /// Resets accumulated rotation to zero immediately.
  void resetRotation() {
    if (_baseRotationX != 0.0 ||
        _baseRotationY != 0.0 ||
        _dragRotationX != 0.0 ||
        _dragRotationY != 0.0) {
      _baseRotationX = 0.0;
      _baseRotationY = 0.0;
      _dragRotationX = 0.0;
      _dragRotationY = 0.0;
      notifyListeners();
    }
  }

  /// Resets scale factor back to 1.0.
  void resetScale() => setScale(1.0);

  /// Resets center offset translation back to [Offset.zero].
  void resetCenterOffset() => setCenterOffset(Offset.zero);

  /// Resets scale, center offset, and rotation.
  void resetGeometry() {
    bool changed = false;
    if (_scale != 1.0) {
      _scale = 1.0;
      changed = true;
    }
    if (_centerOffset != Offset.zero) {
      _centerOffset = Offset.zero;
      changed = true;
    }
    if (_baseRotationX != 0.0 ||
        _baseRotationY != 0.0 ||
        _dragRotationX != 0.0 ||
        _dragRotationY != 0.0) {
      _baseRotationX = 0.0;
      _baseRotationY = 0.0;
      _dragRotationX = 0.0;
      _dragRotationY = 0.0;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  /// Resets all transform properties (rotation, scale, centerOffset, dispersion).
  void resetAll() {
    bool changed = false;
    if (_scale != 1.0) {
      _scale = 1.0;
      changed = true;
    }
    if (_centerOffset != Offset.zero) {
      _centerOffset = Offset.zero;
      changed = true;
    }
    if (_baseRotationX != 0.0 ||
        _baseRotationY != 0.0 ||
        _dragRotationX != 0.0 ||
        _dragRotationY != 0.0) {
      _baseRotationX = 0.0;
      _baseRotationY = 0.0;
      _dragRotationX = 0.0;
      _dragRotationY = 0.0;
      changed = true;
    }
    if (_dispersion != 0.0) {
      _dispersion = 0.0;
      changed = true;
    }
    if (changed) notifyListeners();
  }
}
