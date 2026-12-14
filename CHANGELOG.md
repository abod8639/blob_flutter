## 1.2.0 not released yet

Modernization and API refinement inspired by leading Flutter animation and graphics packages (`flutter_animate`, `lottie`, `cached_network_image`, `carousel_slider`).

### Architectural Enhancements & New Features

- **3D Geometric Topologies (`BlobTopology`)**:
  - Added `BlobTopology` (`sphere`, `torus`, `ring`, `cube`, `helix`) via `BlobShape(topology: ...)` and `BlobMath.generateTopology`.
  - Topologies update dynamically inside the native Isolate and web worker without restarting workers or breaking zero-allocation buffers.
- **Expanded Visual & Interaction Freedom**:
  - **Particle Shapes (`BlobParticleShape`)**: Choose `circle`, `square`, or connected `lines` (`BlobShape.particleShape`).
  - **Glow, Opacity & 3D Rim Lighting (`BlobColors`)**: Added `glow`, `opacity` (zero-`saveLayer` alpha), and `rimLight` (Fresnel edge lighting in `blob.frag`).
  - **Touch Physics Modes (`BlobTouchMode`)**: Choose `repel`, `attract` (magnetic pull), or `swirl` (vortex rotation) via `BlobInteraction.touchMode`.
  - **Persistent Drag Orientation & Wheel Zoom**: Added `BlobInteraction.stickyDrag` (`true` retains rotated orientation after release) and mouse scroll wheel zoom (`PointerScrollEvent`) for `BlobGesture.zoom`.
- **AI Voice Assistant & Audio Smoothing**:
  - Added `BlobAudioSmoother` with attack/release envelope smoothing (`update`, `feedAmplitude`, `feedSpectrum`, `reset`) and automatic onset/beat pulse detection.
  - Added `BlobAssistantState` (`idle`, `listening`, `thinking`, `speaking`, `error`), `BlobStyle.aiIdle`, `BlobStyle.aiListening`, `BlobStyle.aiThinking`, `BlobStyle.aiSpeaking`, `BlobStyle.aiError`, `BlobStyle.fromAssistantState`, and `BlobController.setAssistantState(...)`.

- **Separated Constructors (`BlobFlutter` vs `BlobFlutter.controlled`)**:
  - `BlobFlutter(style: ...)`: Pure declarative usage.
  - `BlobFlutter.controlled(controller: ...)`: Explicit controller-driven usage.
  - Eliminates the dual-source-of-truth hazard where both `controller` and conflicting `style` parameters could be passed.
- **`BlobPlayback`**:
  - Replaced the 4-boolean trap (`autoPauseOffscreen`, `autoPauseOnAppBackground`, `autoPauseOnRouteChange`, `autoPauseWhenIdle`) with a single grouped configuration: `playback: BlobPlayback(pauseWhen: {BlobPauseReason.offscreen, BlobPauseReason.appInBackground, ...})`.
  - Presets: `BlobPlayback.continuous` (uncapped, uninterrupted playback).
- **`BlobSize` Hierarchy**:
  - Encapsulated size resolution via sealed `BlobSize` hierarchy: `BlobSize.fixed(150)` and `BlobSize.fit(factor: 0.85)`.
- **`BlobRotation`**:
  - Replaced decoupled `rotationX` and `rotationY` with `BlobRotation(x: ..., y: ...)`, supporting smooth `BlobRotation.lerp`.
- **`BlobGesture`**:
  - Replaced 4 boolean interaction flags (`rotate`, `zoom`, `hover`, `tilt`) with a unified set: `gestures: {BlobGesture.rotate, BlobGesture.zoom, ...}`.
- **Standardized Error Handling**:
  - Standardized error callbacks: `onError: BlobErrorCallback` (`void Function(BlobFlutterException error, StackTrace stackTrace)`).
  - Out-of-the-box fallback error view: `errorBuilder: BlobErrorView.builder` tear-off.
- **`BlobController` Modernization**:
  - Added imperative playback controls: `play()`, `pause()`, `toggle()`, `isPlaying`, and `resetView()`.
  - Added `ValueListenable<BlobStats> get stats` on the controller for efficient direct listening without widget callbacks.
- **Optional Extensions (`package:blob_flutter/extensions.dart`)**:
  - Clean `BlobContextX` extension providing `context.isBlobReducedMotion` without polluting the global package namespace.

### Migration Guide (v1.x → v2.0 API)

| Old API / Parameter                                                                             | Modern Replacement                                                    | Rationale                                                |
| ----------------------------------------------------------------------------------------------- | --------------------------------------------------------------------- | -------------------------------------------------------- |
| `autoPauseOffscreen`, `autoPauseOnAppBackground`, `autoPauseOnRouteChange`, `autoPauseWhenIdle` | `playback: BlobPlayback(pauseWhen: {BlobPauseReason.offscreen, ...})` | Eliminates boolean trap; clean single-set representation |
| `respectReducedMotion` on widget                                                                | `BlobPlayback(respectReducedMotion: true)`                            | Grouped with playback lifecycle                          |
| `interactive: false` or `interaction.enabled: false`                                            | `BlobInteraction.none`                                                | Single source of truth                                   |
| `rotate`, `zoom`, `hover`, `tilt` booleans                                                      | `gestures: {BlobGesture.rotate, BlobGesture.zoom, ...}`               | Clean gesture set configuration                          |
| `radius` + `fitParent` + `fitFactor`                                                            | `size: BlobSize.fixed(150)` or `BlobSize.fit(factor: 0.85)`           | Removes hidden coupling between flags                    |
| `rotationX`, `rotationY`                                                                        | `initialRotation: BlobRotation(x: 0.2, y: 0.4)`                       | Unified 3D orientation object                            |
| `strength`, `reach`                                                                             | `sensitivity`, `hoverRadius`                                          | Descriptive physical naming                              |
| `minZoom`, `maxZoom`                                                                            | `minScale`, `maxScale`                                                | Consistent with Flutter's `InteractiveViewer`            |
| `particles`, `pointSize`                                                                        | `particleCount`, `particleSize`                                       | Clear noun + unit naming                                 |
| `frequency`, `depth`                                                                            | `noiseFrequency`, `perspectiveCueing`                                 | Eliminates ambiguity with noise vs depth effects         |
| `isRainbow: true`                                                                               | `BlobColors.rainbow()`                                                | Named constructor instead of flag switching behavior     |
| `maxFps`                                                                                        | `maxFrameRate`                                                        | Clear, canonical naming                                  |
| `errorBuilder: (ctx, err) => ...`                                                               | `errorBuilder: BlobErrorView.builder`                                 | Standard tear-off builder                                |
| `onStats: (stats) => setState(...)`                                                             | `ValueListenableBuilder(valueListenable: controller.stats, ...)`      | Direct, efficient reactive listening                     |

- **Maintains Flutter 3.10 / Dart 3.0+ compatibility** with zero breaking changes for existing code.
- **Faster particle projection**: the per-particle loop no longer captures variables in closures, about 10% faster than 1.1.0 on desktop.
- **Simpler, grouped configuration — `BlobStyle`**: one immutable value with five groups — `BlobShape`, `BlobMotion`, `BlobColors`, `BlobInteraction` and `BlobPerformance` — each `const`-friendly with `copyWith`, `lerp` and `==`. Presets: `BlobStyle.neon`, `.ocean`, `.calm`; `BlobInteraction.none/touch/full`; `BlobPerformance.balanced/battery/quality/auto`; `BlobColors.linear/radial/sweep/solid/rainbow`; `BlobShape.fill`; `BlobMotion.still`.
- **`BlobNoise`**: a single value for the deformation (`BlobNoise.vortex`, `BlobNoise.custom(fn)`) instead of `noiseType` + `customNoise`.
- **`BlobController(style: ...)`** plus group properties: `blob.motion = blob.motion.copyWith(speed: 2)`, `blob.performance = BlobPerformance.battery`, and `blob.style` for the whole configuration.
- **`BlobController.update`**: batch several changes into one notification.
- **`BlobController.animateTo`**: smooth transitions between styles with any `Curve`; `stopAnimation()` and `isAnimating` included.
- **`BlobController.zoomTo`**: runtime zoom within the interaction limits.
- **`BlobPerformance.auto`**: measures its own frame cost and steps down (interleaving, then 30 fps) on slow devices.
- **`BlobInteraction.none`** at runtime makes touches pass through, without rebuilding the widget.
- **`BlobFlutter.onStats`**: periodic `BlobFrameStats` (fps, average compute time, particle count, worker usage, adaptive level).
- **Fix**: Changing `colorAnimationSpeed`, `waveIntensity`, `isColorAnimated` or leaving rainbow mode through an external controller now updates the shader immediately.
- **Deprecated** (still working, removed in 2.0): the per-property parameters and getters of `BlobFlutter` (`particleCount`, `radius`, `gradient`, `noiseType`, …), the per-property `BlobController` constructor parameters, its configuration setters (`setSpeed`, `setGradient`, …) and `setScale` (use `zoomTo`). Each deprecation message names the replacement.
- **Deprecation warnings in debug builds**: using a deprecated parameter, setter or getter prints a warning once per call site, with the `BlobStyle` replacement written out from the values you passed. Silence it with `BlobFlutter.debugDeprecationWarnings = false`. Nothing is printed in profile or release builds.
- **Audio reactivity — `BlobController.setAudioLevels`, `audioPulse`, `clearAudio`**: sound now shapes the surface coherently. Bass swells the body in broad lobes, mids raise medium ripples, highs a fine shimmer, and each beat sends a ripple from the point facing the camera across the body. It runs on its own clock (speed, rotation and size are untouched), works in the worker isolate and with interleaving, never folds the surface through the centre, and keeps a `speed: 0` blob animating while sound is active.
- **More natural depth effects**: Far particles now fade smoothly into the background instead of showing through the front at full strength, point sizes follow the same camera perspective as positions (`cameraDistance`; `depth: 1` is physically correct), and large blobs use 8 graded depth layers instead of 4 so there are no visible size bands.
- **Fix**: Interleaving (`interleave`, `webInterleave`) left half of the particles at last frame's angle, so a rotating blob looked torn and jagged. Only the noise is interleaved now (cached per particle); every particle is rotated and projected every frame.
- **Fix**: The 3D gradient showed a ring at the base radius when noise pushed particles beyond it; the shader now uses a smooth normal.
- **Frame-Rate Cap (`maxFps`, `setMaxFps`)**: Limit frames per second (e.g. `30` for decorative backgrounds). Between frames the ticker requests nothing from the engine, so building, rasterizing and computing all drop to the capped rate.
- **Idle Auto-Pause (`autoPauseWhenIdle`)**: With `speed: 0`, the ticker stops once drag inertia settles and no pointer is active, and wakes on any controller change or touch.
- **Persistent Painter**: Frames no longer rebuild widgets or allocate a new `BlobPainter`; fallback colors are only resolved when the GPU shader is unavailable.
- **Skip Unneeded Depth Sorting**: Depth sorting only runs when depth-cueing is enabled, since particle colors depend on screen position and draw order is otherwise invisible (`effectiveDepthSort`, `effectiveDepthCueing`).
- **Fix**: `customNoise` was lost when switching from an external controller back to an owned one.
- **Fix**: Drag inertia damping is now time-based, so rotation settles at the same speed on 60, 90 and 120 Hz displays (`applyDamping` accepts an optional `dt`).
- **Fix**: `webTemporalInterleaving` now actually enables frame interleaving on Flutter Web.
- **Fix**: Depth-cueing without depth sorting scaled particles by latitude instead of depth; it is now disabled unless sorting is enabled.
- **Fix**: With `isComplex` and depth sorting disabled, half of the particles were drawn from a frame two frames old on native platforms.
- **Fix**: Offscreen auto-pause now listens to every enclosing scroll view, so blobs inside nested scrollables resume when scrolled back into view.
- `isComplex` is no longer forwarded as the `CustomPaint.isComplex` raster-cache hint.
- **Accessibility Reduced-Motion Support (`respectReducedMotion`)**: Native integration with `MediaQuery.disableAnimations` to pause particle movement and display a clean static frame for users who prefer reduced motion.
- **Custom Canvas Blend Modes (`blendMode`, `setBlendMode`)**: Adds support for custom BlendModes (such as `BlendMode.plus` or `BlendMode.screen`) in `BlobFlutter` and `BlobController` to achieve luminous neon and glowing particle effects without post-processing blur filters.

## 1.1.0

- **True 3D Object-Space Shaders (`uColor3D`)**: Gradients rotate dynamically with the 3D geometry in world space instead of remaining flat in 2D screen space.
- **$O(N)$ Linear Depth Sorting & Depth-Cueing (`enableDepthSort`, `enableDepthCueing`)**: Zero-allocation 64-bin Bucket Sort in isolate ensures proper back-to-front rendering order (Painter's algorithm) with atmospheric depth scaling.
- **Responsive Auto-Fit (`autoFit`, `radiusFactor`)**: Automatically resizes the blob radius to dynamically fit parent container dimensions and screen orientation changes.
- **Flutter Web Optimization (`isComplex`, `webTemporalInterleaving`)**: Alternates calculation frames (striding) to slash per-frame CPU math on single-threaded JavaScript.
- **Zero-Battery Multi-Tier Lifecycle (`autoPauseOffscreen`, `autoPauseOnAppBackground`, `autoPauseOnRouteChange`)**: Automatically halts tickers and isolate calculations (0% CPU/GPU) when offscreen, minimized, or when navigating to another route.

## 1.0.0

- Initial release of `blob_flutter`.
- High-performance interactive 3D particle blob powered by custom GPU fragment shaders (`blob.frag`).
- Multi-threaded background computation via dedicated worker `Isolate`.
- Procedural noise models (Smooth Waves, Spikes, Cellular, Wrinkles, Crystal, Swirl, Organic Pulse, Custom).
- Fluid multi-touch drag rotation, hover tracking, and tap dispersion physics.
- Zero-allocation render loop using pre-allocated buffers and `Canvas.drawRawPoints`.
- Robust error handling hierarchy (`BlobShaderException`, `BlobWorkerException`, `BlobParameterException`) with fallback UI (`errorBuilder`, `onError`).
