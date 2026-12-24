<div align="center">

# Blob Flutter (3D Particle Blob)

[![Cyberpunk Blob Banner](https://github.com/abod8639/media/blob/main/blob_flutter/Picsart_2.png?raw=true)](https://blob-flutter-3d.web.app/)

**A high-performance, interactive 3D particle blob for Flutter.**<br>
_Powered by procedural noise algorithms, multi-threaded Isolate computation, and GPU Fragment Shaders._

[![Flutter](https://img.shields.io/badge/Flutter-%2302569B.svg?style=&logo=Flutter&logoColor=white)]()
[![downloads](https://img.shields.io/pub/dm/blob_flutter)](https://pub.dev/packages/blob_flutter/score)
[![Dart](https://img.shields.io/badge/Dart-%230175C2.svg?style=&logo=dart&logoColor=white)]()

[![Platform](https://img.shields.io/badge/Platform-Flutter%20%7C%20Web%20--%20Linux%20--%20Windows%20--%20MacOS%20--%20Android%20--%20iOS-02569B?style=&logo=flutter)](https://pub.dev/packages/blob_flutter)

[![Pub Points](https://img.shields.io/pub/points/blob_flutter?style=&logo=dart&color=2E8B57)](https://pub.dev/packages/blob_flutter/score)
[![Pub Likes](https://img.shields.io/pub/likes/blob_flutter?style=&logo=flutter&color=blueviolet)](https://pub.dev/packages/blob_flutter)
[![License: MIT](https://img.shields.io/badge/License-MIT-purple.svg?style=&)](https://opensource.org/licenses/MIT)
[![GitHub Stars](https://img.shields.io/github/stars/abod8639/blob_flutter?style=&logo=github&color=gold)](https://github.com/abod8639/blob_flutter)

[![Codecov](https://img.shields.io/codecov/c/github/abod8639/blob_flutter?style=&logo=codecov&logoColor=white)](https://codecov.io/gh/abod8639/blob_flutter)
[![Pub Version](https://img.shields.io/pub/v/blob_flutter?style=&logo=dart&color=blue)](https://pub.dev/packages/blob_flutter)
[![Live Demo](https://img.shields.io/badge/Live%20Demo-Try%20Online-purple?style=&logo=googlechrome&logoColor=white)](https://blob-flutter-3d.web.app/)

[Live Demo](https://blob-flutter-3d.web.app/) • [Features](#features) • [What's New](#whats-new) • [Quick Start](#quick-start) • [Algorithms](#procedural-noise-algorithms) • [Controller](#controller-usage) • [Audio Reactivity](#audio-reactivity) • [Error Handling](#error-handling) • [Architecture](#architecture--performance)

</div>

---

<p align="center">
  <img src="https://github.com/abod8639/media/blob/main/blob_flutter/Screenshot_1.png?raw=true" width="24%" alt="Screenshot 1" />
  <img src="https://github.com/abod8639/media/blob/main/blob_flutter/Screenshot_3.png?raw=true" width="24%" alt="Screenshot 3" />
  <img src="https://github.com/abod8639/media/blob/main/blob_flutter/Screenshot_5.png?raw=true" width="24%" alt="Screenshot 5" />
  <img src="https://github.com/abod8639/media/blob/main/blob_flutter/Screenshot_4.png?raw=true" width="24%" alt="Screenshot 4" />
</p>

<p align="center">
  <a href="https://blob-flutter-3d.web.app/">
    <img src="https://img.shields.io/badge/%20Live%20Demo-Experience%20Blob%20Online-purple?style=for-the-badge&logo=googlechrome&logoColor=pink" alt="Live Demo" />
  </a>
</p>

## Features

- **Zero-Jank Architecture**: Heavy 3D math and vertex projections run in a background `Isolate` for sustained 60/120 FPS.
- **Hardware-Accelerated Shaders**: High-performance GPU fragment shaders for fluid color gradients and shimmer effects.
- **11 Procedural Noise Models**: Smooth waves, crystalline ridges, nebula-like layers, cosmic vortex, cellular bubbles, carpet nets, and custom math formulas.
- **Fluid Touch Interaction**: Natural drag rotation, mouse hover tracking, and tap dispersion with customizable hit testing.
- **Sound-Reactive Surface**: Feed bass, mid and treble levels and beats; each band moves the surface at its own scale and beats send ripples across it.
- **Zero-Allocation Pipeline**: Pre-allocated typed buffers prevent Garbage Collection (GC) pauses during animation.
- **Single GPU Draw Call**: Flattens and renders thousands of particles in a single call via `Canvas.drawRawPoints`.

---

## What's New

- **Audio reactivity (`setAudioLevels`, `audioPulse`, `BlobAudioSmoother`)**: bass swells the body, mids ripple it, highs shimmer and beats travel across it as waves — without touching speed, rotation or size, plus built-in attack/release smoothing and onset detection for mics and AI voice streams. See [Audio reactivity](#audio-reactivity).
- **3D Geometric Topologies (`BlobTopology`)**: switch dynamically between `sphere`, `torus`, `ring`, `cube`, and `helix` in `BlobShape(topology: ...)` without restarting the worker isolate.
- **AI Voice Assistant Presets (`BlobAssistantState`)**: ready-made `BlobStyle.aiIdle`, `aiListening`, `aiThinking`, `aiSpeaking`, `aiError` presets and `controller.setAssistantState(...)` for conversational UIs.
- **Simple, grouped configuration**: one `BlobStyle` with five groups (`shape`, `motion`, `colors`, `interaction`, `performance`), ready-made presets, and smooth `animateTo` transitions. See [Quick Start](#quick-start).
- **Real 3D Colors (`uColor3D`)**: Shader gradients now rotate and turn with the 3D blob in real-time instead of staying fixed like a flat 2D wallpaper.
- **Depth Sorting (`enableDepthSort`)**: Back-to-front $O(N)$ sorting ensures front particles properly cover rear ones, removing visual glitching.
- **Atmospheric Depth-Cueing (`enableDepthCueing`)**: Distant particles scale down and softly fade, creating authentic depth and volume.
- **Responsive Auto-Fit (`autoFit`)**: Automatically resizes the blob to fit any screen, container, or device orientation without manual pixel calculations.
- **Fast Web Performance (`isComplex`)**: Alternates calculation frames on Flutter Web to keep single-threaded JavaScript smooth and responsive.
- **Smart Battery Saver**: Automatically sleeps (0% CPU & GPU) when scrolled offscreen, when the app is minimized, or when navigating to another page.
- **Reduced-Motion Accessibility (`respectReducedMotion`)**: Automatically respects system reduced-motion settings (`MediaQuery.disableAnimations`) by pausing continuous animations and displaying a clean static frame.
- **Canvas Blend Modes (`blendMode`)**: Hardware-accelerated blend modes (e.g. `BlendMode.plus`, `BlendMode.screen`) create cinematic neon, cyberpunk, and glowing particle effects with zero blur overhead.

---

## Quick Start

### 1. Install

```
flutter pub add blob_flutter
```

### 2. Import

```dart
import 'package:blob_flutter/blob_flutter.dart';
```

### 3. Use

```dart
const BlobFlutter();                                  // Simplest
BlobFlutter(style: BlobStyle.calm);                   // Preset
BlobFlutter(
  style: const BlobStyle(
    colors: BlobColors.linear([Color(0xFF00F5D4), Color(0xFF7B2CBF)]),
  ),
  semanticLabel: 'Glowing particle sphere',
);
```

The library is organized into three flexible levels:

#### Level 1 — Presets & One-Liners

```dart
const BlobFlutter()                      // Sensible defaults
BlobFlutter(style: BlobStyle.neon)       // Presets: neon, ocean, calm
BlobFlutter(style: BlobStyle.aiThinking) // AI presets: aiIdle, aiListening, aiThinking, aiSpeaking, aiError
```

#### Level 2 — describe what you want, group by group

A `BlobStyle` has five groups. Set only the ones you care about:

```dart
BlobFlutter(
  style: const BlobStyle(
    shape: BlobShape(particleCount: 4000, noise: BlobNoise.vortex),   // geometry
    motion: BlobMotion(speed: 0.6, intensity: 1.2),                  // animation
    colors: BlobColors.linear([Colors.cyan, Colors.purple]),         // coloring
    interaction: BlobInteraction.full,                               // gestures
    performance: BlobPerformance.battery,                            // fps & fidelity
  ),
  semanticLabel: 'Ambient particle animation',
)
```

| Group             | What it controls                                    | Handy shortcuts                                                  |
| :---------------- | :-------------------------------------------------- | :--------------------------------------------------------------- |
| `BlobShape`       | particles, size, noise, depth, position             | `BlobShape.fill()` fills the parent                              |
| `BlobMotion`      | speed, intensity, spin, drag inertia                | `BlobMotion.still`                                               |
| `BlobColors`      | gradient, flow, shimmer, rainbow, blend mode        | `.linear([...])`, `.radial`, `.sweep`, `.solid(c)`, `.rainbow()` |
| `BlobInteraction` | tap push, drag rotate, pinch zoom, hover            | `.none` (pass-through), `.touch` (default), `.full`              |
| `BlobPerformance` | max fps, interleaving, depth slices, glow, lighting | `.battery`, `.low`, `.high` (default), `.quality`                 |

#### Level 3 — change it while running

```dart
final blob = BlobController(style: BlobStyle.calm);

BlobFlutter(controller: blob);

blob.motion = blob.motion.copyWith(speed: 2.0);         // change one group
blob.colors = const BlobColors.linear([Colors.orange, Colors.pink]);
blob.performance = BlobPerformance.battery;

await blob.animateTo(BlobStyle.neon);                   // smooth transition

blob.pause();                                           // runtime control
blob.resume();
blob.zoomTo(1.5);
```

Every group is immutable, comparable with `==` (value equality prevents redundant shader/buffer rebuilds across widget rebuilds), and supports `copyWith` and `lerp`.

---

## Accessibility & Semantics

By default, blobs are treated as decorative visual backgrounds and excluded from the semantics tree with `ExcludeSemantics`. When displaying an interactive or informative blob, pass `semanticLabel`:

```dart
BlobFlutter(
  semanticLabel: 'Interactive liquid particle blob',
  style: const BlobStyle(colors: BlobColors.rainbow()),
)
```

## Error Handling & Crash Reporting

Fatal shader or computation errors are reported automatically via `FlutterError.reportError`, ensuring integrations with **Sentry**, **Firebase Crashlytics**, or custom error zones capture failures.

To add custom UI alerts or application telemetry, supply `onError`:

```dart
BlobFlutter(
  onError: (error, stackTrace) {
    // Custom UI or custom telemetry:
    showSnackBar('Rendering switched to CPU fallback mode');
  },
)
```

## Real-Time Performance & Metrics

Track live frame-rates, particle counts, and worker status directly via the controller's reactive `stats` listenable (`ValueListenable<BlobStats>`):

```dart
ValueListenableBuilder<BlobStats>(
  valueListenable: controller.stats,
  builder: (context, stats, child) {
    return Text('${stats.fps} FPS | ${stats.particleCount} particles');
  },
)
```

---

## Controller Usage

```dart
class MyBlob extends StatefulWidget {
  const MyBlob({super.key});

  @override
  State<MyBlob> createState() => _MyBlobState();
}

class _MyBlobState extends State<MyBlob> {
  final _blob = BlobController(
    style: const BlobStyle(
      shape: BlobShape(noise: BlobNoise.simplex),
      interaction: BlobInteraction.full,
    ),
  );

  @override
  void dispose() {
    _blob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onDoubleTap: () =>
          _blob.shape = _blob.shape.copyWith(noise: BlobNoise.spiky),
      child: BlobFlutter(controller: _blob),
    );
  }
}
```

### Batching and animation

```dart
// Several changes, one notification (and one repaint while paused).
blob.update((b) {
  b.motion = b.motion.copyWith(intensity: 2.0);
  b.colors = const BlobColors.rainbow();
});

// Morph to another style: numbers, positions and gradients are interpolated;
// discrete values (noise, particle count) switch halfway.
await blob.animateTo(BlobStyle.ocean, duration: const Duration(seconds: 1));
```

### Performance statistics

```dart
BlobFlutter(
  controller: blob,
  onStats: (stats) => debugPrint('$stats'), // ~once per second while animating
)
// BlobFrameStats(fps: 59.8, compute: 0.42 ms, particles: 5000, worker: true)
```

With `BlobPerformance(adaptive: true)` the blob uses the same measurements to step down by itself (interleaved frames, then 30 fps) when a device cannot keep up.

### Audio Reactivity

Turn the 3D particle blob into a dynamic music visualizer, game audio reactor, or sound-reactive voice assistant. The internal audio engine deforms the 3D surface in real-time based on frequency bands (bass, mid, treble) and beat drop pulses.

#### 1. Frequency Bands & Visual Effects

Feed normalized levels (`0.0` = silence, `1.0` = loud, up to `2.0` for heavy punch) from your audio player, microphone stream, or FFT visualizer:

| Input / Method | Physical Effect on the 3D Blob |
| :--- | :--- |
| `setAudioLevels(bass: ...)` | **Bass**: Swells and expands the entire 3D body with low-frequency momentum. |
| `setAudioLevels(mid: ...)` | **Mid**: Generates dynamic body ripples corresponding to vocals and instruments. |
| `setAudioLevels(treble: ...)` | **Treble**: Produces an energetic, fine surface shimmer on high frequencies. |
| `audioPulse(strength)` | **Beat Drop / Percussion**: Fires an expanding shockwave ripple across the surface (up to 4 simultaneous waves, fading naturally over ~1.4s). |
| `clearAudio()` | **Reset**: Clears all sound-driven deformations and returns smoothly to the base noise state. |

> [!TIP]
> **Zero Overhead When Inactive:** When no audio is playing (`isAudioActive == false`), the audio subsystem allocates zero bytes and uses zero additional CPU cycles.

---

#### 2. Complete Integration Example

Connect a `BlobController` to `BlobFlutter.controlled` and update audio levels as your audio stream plays:

```dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:blob_flutter/blob_flutter.dart';

class AudioVisualizerPage extends StatefulWidget {
  const AudioVisualizerPage({super.key});

  @override
  State<AudioVisualizerPage> createState() => _AudioVisualizerPageState();
}

class _AudioVisualizerPageState extends State<AudioVisualizerPage> {
  late final BlobController _controller;
  Timer? _audioTimer;

  @override
  void initState() {
    super.initState();
    // 1. Initialize the controller with your desired visual style
    _controller = BlobController(
      style: BlobStyle.neon.copyWith(
        motion: const BlobMotion(speed: 0.5),
      ),
    );

    // 2. Start feeding audio frequency levels (e.g. from an audio player / mic stream)
    _startAudioFeed();
  }

  void _startAudioFeed() {
    // In production, listen to your audio stream or microphone FFT data.
    // Here we periodically update the frequency bands:
    _audioTimer = Timer.periodic(const Duration(milliseconds: 30), (timer) {
      if (!mounted) return;

      _controller.setAudioLevels(
        bass: 0.8,    // Low-end punch (swells body)
        mid: 0.4,     // Vocal/instrument body ripples
        treble: 0.2,  // High-end surface shimmer
      );
    });
  }

  void _onBeatDetected() {
    // 3. Fire an expanding shockwave ripple on drum kicks or beat drops
    _controller.audioPulse(1.5); // Strength from 0.0 to 2.0
  }

  @override
  void dispose() {
    _audioTimer?.cancel();
    _controller.clearAudio();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: BlobFlutter.controlled(
          controller: _controller,
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _onBeatDetected,
        tooltip: 'Trigger Beat Pulse',
        child: const Icon(Icons.music_note),
      ),
    );
  }
}
```

#### 3. AI Voice Assistants & `BlobAudioSmoother`

Use `BlobAssistantState` presets together with `BlobAudioSmoother` for zero-boilerplate conversational voice orbs:

```dart
final controller = BlobController(style: BlobStyle.aiIdle);
final smoother = BlobAudioSmoother();

// Smoothly morph between assistant states:
await controller.setAssistantState(BlobAssistantState.listening);
await controller.setAssistantState(BlobAssistantState.thinking);
await controller.setAssistantState(BlobAssistantState.speaking);

// Feed raw mic/TTS amplitude (0.0..1.0) or FFT spectrum bins:
smoother.feedAmplitude(controller, micLevel);
// Or: smoother.feedSpectrum(controller, fftBins);
```

#### 4. Best Practices for Audio Visualization

1. **Input Smoothing**: For natural organic motion without harsh spikes, apply exponential smoothing (fast attack: ~40ms, gradual release: ~150ms) to your raw FFT bands before passing them to `setAudioLevels()`.
2. **Beat Onsets**: Call `audioPulse(1.0)` whenever your beat detector spots a transient peak or kick drum. The engine automatically handles multiple overlapping ripples.
3. **Standstill Visualizer**: Setting `motion: BlobMotion(speed: 0.0)` creates a stationary 3D blob that *only* comes to life and animates when sound or voice is active.

> [!NOTE]
> **Upgrading from earlier versions:** the per-property parameters (`BlobFlutter(radius: ..., noiseType: ...)`) and controller setters (`setSpeed`, `setGradient`, …) still work but are **deprecated** and will be removed in 2.0. Your IDE shows the replacement for each one, e.g. `controller.setSpeed(2)` → `controller.motion = controller.motion.copyWith(speed: 2)`.

In debug builds, each deprecated call site also prints a warning once, with the replacement filled in from your own values:

```dart
blob_flutter: BlobController(
  speed,
  blobiness,
  hover,
  pinchToScale,
  noiseType,
  gradient)
  uses deprecated parameters that will be removed in blob_flutter 2.0.
Move them into `style:`:
  BlobController(
    style: BlobStyle(
      shape: BlobShape(noise: BlobNoise.vortex),
      motion: BlobMotion(speed: 0.6, intensity: 1.2),
      colors: BlobColors(gradient: …),
      interaction: BlobInteraction(gestures: {BlobGesture.hover}),
    ),
  )
blob_flutter: BlobController.setSpeed() is deprecated and will be removed in blob_flutter 2.0.
Use instead: controller.motion = controller.motion.copyWith(speed: value);
```

Nothing is printed in profile or release builds. To silence the warnings while you migrate, set `BlobFlutter.debugDeprecationWarnings = false;` (for example in `main()` or your test setup).

> [!TIP]
> When a `controller` is passed to `BlobFlutter`, it is the single source of truth: pass the style to `BlobController(style: ...)`, not to the widget.

---

## Procedural Noise Algorithms

Choose from 11 distinct mathematical displacement models with `BlobNoise` (e.g. `BlobShape(noise: BlobNoise.vortex)`):

| Algorithm              | Visual Characteristics                                    | Best For                                              |
| :--------------------- | :-------------------------------------------------------- | :---------------------------------------------------- |
| `harmonic`             | Smooth, organic, fluid liquid blob motion.                | Liquid effects, calm assistants                       |
| `spiky`                | Sharp peaks, crystalline spikes, urchin geometry.         | Audio visualizers, energetic UI                       |
| `fractal`              | Multi-octave turbulent cloud and terrain details.         | Complex, textured surfaces                            |
| `cellular`             | Segmented clusters, biological cells, bubbles.            | Organic, microscopic visuals                          |
| `vortex`               | Swirling cyclone, spiral galaxy, tornado.                 | Loading spinners, portals                             |
| `sphericalHarmonics`   | Acoustic cymatics, nodal patterns, quantum fields.        | High-tech, futuristic UI                              |
| `simplex`              | Omni-directional, artifact-free smooth flow.              | Clean, continuous deformation                         |
| `wave`                 | Flat full square carpet/net with undulating wave ripples. | Floating wave nets, square carpets, audio grids       |
| `crystalline`          | Faceted, branching-looking ridges on a spherical surface. | Crystal or high-energy orb visuals                    |
| `nebula`               | Soft broad clouds layered with finer spherical detail.    | Atmospheric, cosmic orb visuals                       |
| `BlobNoise.custom(fn)` | User-defined mathematical procedural noise algorithm.     | Custom 3D shapes, stars, toruses, hearts, custom math |

---

## Custom Procedural Noise & 3D Math Engine

With `BlobNoise.custom(...)`, you have complete creative freedom to sculpt custom 3D geometries, pulsating crystals, hollow toruses, swirling spirals, or bespoke mathematical motions.

### 1. Custom Noise Function Signature

A custom noise function evaluates per-particle displacement in 3D space:

```dart
typedef BlobCustomNoiseFunction = double Function(
  double px,        // Particle X on unit sphere (-1.0 to 1.0)
  double py,        // Particle Y on unit sphere (-1.0 to 1.0)
  double pz,        // Particle Z on unit sphere (-1.0 to 1.0)
  double frequency, // BlobShape.frequency
  double time,      // Animation time in seconds
  double blobiness, // BlobMotion.intensity
);
```

### 2. Built-in Math Helpers in `BlobMath`

`BlobMath` provides high-performance, allocation-free static utilities for sculpting 3D particles:

- **`BlobMath.azimuth(px, pz)`**: Azimuthal angle $\phi = \text{atan2}(pz, px)$, with $-\pi < \phi \le \pi$ (ideal for longitude/spiral twisting).
- **`BlobMath.elevation(py)`**: Elevation angle $\theta = \text{asin}(py)$, with $-\pi/2 \le \theta \le \pi/2$, with safe clamping against `NaN`.
- **`BlobMath.distance2D(x, z)`**: Planar radial distance $\sqrt{x^2 + z^2}$ from the Y-axis.
- **`BlobMath.fastSimplex3D(x, y, z)`**: High-speed Simplex 3D noise for organic, terrain-like surfaces.
- **`BlobMath.smoothstep(edge0, edge1, x)`**: Hermite interpolation for smooth borders and transitions.
- **`BlobMath.clampDisplacement(val)`**: Automatic safeguard against `NaN` or `Infinity`, clamping values safely to `[0.05, 5.0]`.

### 3. Usage Examples

```dart
// In a style:
BlobFlutter(
  style: BlobStyle(
    shape: BlobShape(
      noise: BlobNoise.custom((px, py, pz, f, time, intensity) {
        final double r = BlobMath.distance2D(px, pz);
        return 1.0 + cos(r * 8.0 * f - time * 3.0) * 0.25 * intensity;
      }),
    ),
  ),
)

// Or switched at runtime:
blob.shape = blob.shape.copyWith(
  noise: BlobNoise.custom((px, py, pz, f, time, intensity) {
    return 1.0 + BlobMath.fastSimplex3D(px * f, py * f, pz * f + time) * 0.35 * intensity;
  }),
);
```

### 4. Golden Rules for Glitch-Free Shapes

1. **The 1.0 Anchor:** Displacements scale the unit sphere. Always write equations relative to `1.0` (e.g. `1.0 + (wave * blobiness)`).
2. **Safe from NaN & Isolate Closures:** Custom noise closures run synchronously on the main thread (<0.5ms for 3,000 particles), allowing you to write any lambda or closure without Isolate serialization errors. All returns are automatically protected from `NaN` and `Infinity`.
3. **Zero Heap Allocations:** The function is invoked per-particle every frame. Keep all calculations on `double` primitives without instantiating objects or collections.

### 5. Practical Shape Recipes

```dart
// 1. Classic 5-Point 3D Star
final star = BlobNoise.custom((px, py, pz, f, time, blobiness) {
  final double angle = atan2(py, px) + time * 0.4;
  final double star2D = max(0.0, cos(5.0 * angle));
  final double sharpPoints = pow(star2D, 2.5).toDouble();
  final double zProfile = max(0.0, 1.0 - pz.abs() * 2.0);
  return (0.45 + sharpPoints * zProfile * 1.5) * blobiness;
});


// 2. Saturn Planet & Glowing Equatorial Ring
final saturn = BlobNoise.custom((px, py, pz, f, time, blobiness) {
  final double yDist = py.abs();
  final double ring = yDist < 0.15 ? pow(0.9 - yDist / 0.35, 5.0).toDouble() * 1.5 : 0.0;
  return (0.55 + ring) * blobiness;
});

blob.shape = blob.shape.copyWith(noise: star);
```

---

## Customization Properties

### `BlobShape`

| Property          | Default                   | Description                                                                                                                            |
| :---------------- | :------------------------ | :------------------------------------------------------------------------------------------------------------------------------------- |
| `size`            | `BlobSize.fixed(150)`     | Fixed radius (`BlobSize.fixed(150)`) or dynamic sizing to parent container (`BlobSize.fit(factor: 0.85)`).                           |
| `particleCount`   | `5000`                    | Number of particles.                                                                                                                   |
| `particleSize`    | `2.0`                     | Diameter of each particle in logical pixels.                                                                                           |
| `particleShape`   | `BlobParticleShape.circle`| Visual particle primitive (`circle`, `square`, or `lines`).                                                                            |
| `topology`        | `BlobTopology.sphere`     | Base 3D geometry (`sphere`, `torus`, `ring`, `cube`, `helix`).                                                                         |
| `noise`           | `BlobNoise.harmonic`      | Deformation algorithm, or `BlobNoise.custom(fn)`.                                                                                      |
| `noiseFrequency`  | `1.0`                     | Density of the noise ripples.                                                                                                          |
| `depthCueing`     | `0.4`                     | Perspective depth shading factor in `[0, 1]` (`0` renders flat 2D; `1` maximally exaggerates depth). Requires `BlobPerformance.depthCueing`. |
| `cameraDistance`  | `2.0`                     | Perspective strength (smaller = stronger).                                                                                             |
| `alignment`       | `Alignment.center`        | Position of the blob inside its bounding box.                                                                                         |
| `offset`          | `Offset.zero`             | Pixel offset of the blob center.                                                                                                       |
| `initialRotation` | `BlobRotation.zero`       | Initial orientation angles around X and Y axes in radians.                                                                             |

### `BlobMotion`

| Property    | Default | Description                                                                 |
| :---------- | :------ | :-------------------------------------------------------------------------- |
| `speed`     | `1`     | Playback speed. `0` freezes the blob and lets it stop rendering while idle. |
| `intensity` | `1`     | How strongly the surface deforms.                                           |
| `spin`      | `0.5`   | Continuous turn around the vertical axis.                                   |
| `inertia`   | `0.92`  | How long drag rotation keeps going after release.                           |

### `BlobColors`

| Property    | Default       | Description                                                                      |
| :---------- | :------------ | :------------------------------------------------------------------------------- |
| `gradient`  | blue → purple | Linear, radial or sweep gradient (up to 8 colors) wrapped around the 3D surface. |
| `flow`      | `1`           | Speed of the color flow; `0` keeps colors static.                                |
| `shimmer`   | `1`           | Liquid shimmer strength.                                                         |
| `blendMode` | `srcOver`     | `BlendMode.plus` / `screen` for neon glows on dark backgrounds (prefer `srcOver` on light themes). |
| `glow`      | `false`       | Soft luminous aura around each particle.                                         |
| `opacity`   | `1.0`         | Direct opacity multiplier in `[0, 1]` without `saveLayer` overhead.              |
| `rimLight`  | `0.0`         | 3D Fresnel edge highlight intensity in `[0, 2]` in `blob.frag`.                 |

Use `BlobColors.rainbow()` to cycle colors dynamically through the rainbow spectrum.

### `BlobInteraction`

| Property             | Default       | Description                                                            |
| :------------------- | :------------ | :--------------------------------------------------------------------- |
| `gestures`           | `{}`          | Set of enabled `BlobGesture` values (`rotate`, `zoom`, `hover`, `tilt`). |
| `sensitivity` / `hoverRadius` | `0.4` / `0.3` | How far and how wide touches push particles.                   |
| `minScale` / `maxScale` | `0.1` / `10.0` | Allowed zoom range when `BlobGesture.zoom` is active.                 |
| `touchMode`          | `repel`       | Pointer reaction (`repel`, `attract`, or `swirl`).                     |
| `stickyDrag`         | `false`       | Keeps drag orientation after release when `true`.                      |

Use `BlobInteraction.none` to let touches pass through, or `BlobInteraction.full` to enable all gestures.

### `BlobPerformance`

`BlobPerformance` controls frame-rate, interleaving, depth slices, glow layers, and GPU shader lighting fidelity — it **never** overrides or caps `BlobShape.particleCount` unless you explicitly set `web: BlobPerformanceOverride(maxParticles: ...)`.

| Property               | Default | Description                                                                                                                                    |
| :--------------------- | :------ | :--------------------------------------------------------------------------------------------------------------------------------------------- |
| `maxFrameRate`         | `null`  | Frame-rate cap (e.g. `30` for backgrounds); `null` follows the display.                                                                        |
| `temporalInterleaving` | `false` | Refresh the noise of half of the particles per frame (roughly halves CPU work); every particle is still rotated and drawn in place each frame. |
| `allowDepthCueing`     | `true`  | Allow `BlobShape.depthCueing` (one sorting pass per frame).                                                                                    |
| `depthSliceCount`      | `12`    | Number of cached back-to-front depth slices (`0` = single draw call, `4` / `12` / `16` smooth tiers).                                          |
| `glowPasses`           | `2`     | Concentric soft glow aura layers (`0` = off, `1..3` = smooth Gaussian-like falloff without blur/saveLayer).                                    |
| `lightingQuality`      | `2`     | Fragment shader lighting tier (`0` = fast 2D, `1` = 3D gradient, `2` = Fresnel + specular, `3` = dual-tone specular + core depth).             |
| `web`                  | `null`  | Optional `BlobPerformanceOverride` applied on Flutter Web only.                                                                                |
| `adaptive`             | `false` | Step down automatically on slow devices.                                                                                                       |

| Preset           | Settings                                                                                           |
| :--------------- | :------------------------------------------------------------------------------------------------- |
| `battery`        | 30 fps, interleaved, no depth slices (`0`), no glow (`0`), fast 2D shading (`0`).                  |
| `low`            | 60 fps, interleaved, 4 depth slices, 1 glow pass, basic 3D gradient (`1`).                         |
| `high` (default) | Display rate, full native updates (web interleaved), 12 slices, 2 glow passes, Fresnel + specular. |
| `quality`        | Display rate, full updates on native & web, 16 slices, 3 glow passes, dual specular + core depth.  |

> [!TIP]
> **Particle count:** 1,000–3,000 suits low-end devices and backgrounds; 3,000–6,000 (default 5000) is smooth on most modern phones; 8,000+ is for flagships, desktop and capable GPUs.

### Widget options (`BlobFlutter`)

| Property                                                                     | Default                | Description                                                  |
| :--------------------------------------------------------------------------- | :--------------------- | :----------------------------------------------------------- |
| `style`                                                                      | `null`                 | The `BlobStyle` (when no `controller` is given).             |
| `controller`                                                                 | `null`                 | A `BlobController` for runtime changes.                      |
| `onStats`                                                                    | `null`                 | Called about once per second with fps and compute time.      |
| `autoPlay`                                                                   | `true`                 | Start animating automatically.                               |
| `autoPauseOffscreen` / `autoPauseOnAppBackground` / `autoPauseOnRouteChange` | `true`                 | Stop all work (0% CPU/GPU) when not visible.                 |
| `autoPauseWhenIdle`                                                          | `true`                 | Stop rendering while `speed` is `0` and nothing moves.       |
| `respectReducedMotion`                                                       | `true`                 | Show a static frame when the system asks for reduced motion. |
| `interactive` / `hitTestBehavior`                                            | `true` / `translucent` | Pointer handling of the widget box.                          |

### Controller (`BlobController`)

| Member                                                                    | Description                                                             |
| :------------------------------------------------------------------------ | :---------------------------------------------------------------------- |
| `style`, `shape`, `motion`, `colors`, `interaction`, `performance`        | Read or replace the whole style or one group (one notification).        |
| `update((b) { ... })`                                                     | Batch several changes into one notification.                            |
| `animateTo(style, duration:, curve:)` / `stopAnimation()` / `isAnimating` | Smooth transitions between styles.                                      |
| `setAssistantState(state, duration:, curve:)`                             | Smoothly transitions to `BlobAssistantState` (`idle`, `listening`, `thinking`, `speaking`, `error`). |
| `pause()` / `resume()` / `isPaused`                                       | Stop or restart all work.                                               |
| `setAudioLevels(bass:, mid:, treble:)` / `audioPulse()` / `clearAudio()`  | Sound-reactive deformation (see [Audio reactivity](#audio-reactivity)). |
| `zoomTo(scale)` / `zoomIn()` / `zoomOut()` / `resetScale()`               | Runtime zoom within the interaction limits.                             |
| `resetRotation()` / `resetGeometry()` / `resetAll()`                      | Undo user rotation, zoom and offsets.                                   |

---

## Architecture & Performance

`BlobFlutter` is built with deep respect for both developers and end-user hardware. Every mathematical model, buffer allocation, and render pass is calculated with exacting precision to deliver sustained **60 / 120 FPS** while safeguarding device resources, thermals, and battery life:

1. **Persistent Worker Isolate**: 3D math, trigonometric deformations, and matrix rotations execute in a dedicated background worker (`BlobWorker`). The UI receives data via zero-copy `TransferableTypedData`.
2. **True 3D Object-Space Fragment Shaders (`blob.frag`)**: Rather than projecting flat 2D color coordinates across screen pixels, the GLSL fragment program reconstructs the 3D surface normal $\vec{n} = (\hat{p}_x, \hat{p}_y, \hat{p}_z)$ for each point and multiplies by the inverse pitch/yaw rotation matrix ($R^T$). Colors rotate synchronously with the 3D object in space.
3. **$O(N)$ Linear Depth Bucket Sorting**: To preserve 60/120 FPS without Garbage Collection pauses, the worker isolate sorts particles using a 64-bin linear bucket sort ($O(N)$ vs $O(N \log N)$ quicksort). Combined with tiered cached depth-cueing slices (`0` / `4` / `12` / `16`) and zero-allocation view caching in `BlobPainter`, particles render back-to-front with smooth depth-dependent scale and opacity.
4. **Single GPU Draw Call**: Particle coordinates are flattened and drawn directly to graphics hardware using `Canvas.drawRawPoints`.
5. **Zero Heap Allocation**: Coordinate caches, depth sorting bins, and calculation buffers are pre-allocated during initialization, avoiding Garbage Collector (GC) stutters.
6. **Web Temporal Striding (`isComplex`)**: On Flutter Web, where Dart executes on a single JavaScript event loop, temporal interleaving splits the noise evaluation across alternating odd/even frames while every particle is still rotated and projected each frame, so CPU time drops sharply without tearing the shape.
7. **Ultra-Fast Path Engine**: During steady-state animations (when no pointers or radial dispersions are active), the math loop transitions into an unbranched, streamlined execution path, eliminating redundant pointer and touch checks per frame.
8. **Multi-Tier Zero-Battery Lifecycle**: Tickers and isolate computations automatically shut down (0% CPU/GPU usage) when scrolled offscreen (including nested scroll views), when the app enters the background, when navigating to another route via `ModalRoute` / `RouteObserver`, or when the blob is idle (`speed: 0` with no interaction).
9. **Frame-Rate Cap (`maxFps`)**: Decorative blobs can run at e.g. 30 fps. Between frames the ticker requests nothing from the engine, so build, raster and computation all run at the capped rate while physics stays time-based.
10. **No Per-Frame Widget Rebuilds**: A single persistent `BlobPainter` is updated in place and repainted through a `Listenable`, so frames never rebuild widgets or allocate painters.

> [!NOTE]
> **Performance Scaling:** Although computation is offloaded to a background `Isolate` to keep the UI thread jank-free, mathematical transformations and GPU vertex throughput scale linearly with `particleCount`. Very high counts on budget or older hardware may impact frame rates or cause battery drain.

---

## Error Handling

`BlobFlutter` provides actionable console diagnostics with automatic CPU fallback if shaders are unavailable.
Catch issues programmatically or render custom fallback interfaces via `onError` and `errorBuilder`.

---

<div align="center">
  <i>Built with ❤️ by dexter for fluid,interactive Flutter interfaces.</i>
</div>
