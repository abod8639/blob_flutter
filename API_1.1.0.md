## Customization Properties

### Widget Properties (`BlobFlutter`)

Configure the initial state of your blob directly in the widget.

| Property                   | Type                       | Default       | Description                                                                                                             |
| :------------------------- | :------------------------- | :------------ | :---------------------------------------------------------------------------------------------------------------------- |
| `particleCount`            | `int`                      | `5000`        | Total number of particles on the sphere (higher counts increase density but may affect performance).                    |
| `radius`                   | `double`                   | `150.0`       | Base radius in logical pixels.                                                                                          |
| `autoFit`                  | `bool`                     | `false`       | Dynamically resizes the radius to fit parent container bounds `(min(w, h) / 2.0) * radiusFactor`.                       |
| `radiusFactor`             | `double`                   | `0.85`        | Multiplier applied to half the minimum container dimension when `autoFit` is active (leaves room for wave crests).      |
| `enableDepthSort`          | `bool`                     | `true`        | Linear $O(N)$ bucket sort in isolate; renders particles back-to-front (Painter's algorithm) to prevent depth artifacts. |
| `enableDepthCueing`        | `bool`                     | `true`        | Dynamic perspective scaling and opacity attenuation across depth slices for authentic 3D realism.                       |
| `depthCueingFactor`        | `double`                   | `0.4`         | Intensity of depth-cueing perspective scaling (`[0.0, 1.0]`).                                                           |
| `pointSize`                | `double`                   | `2.0`         | Diameter of each rendered particle.                                                                                     |
| `rotationX` / `rotationY`  | `double`                   | `0.0`         | Initial base 3D orientation angles (pitch & yaw) in radians.                                                            |
| `noiseType`                | `Enum`                     | `harmonic`    | Procedural 3D noise algorithm used.                                                                                     |
| `customNoise`              | `BlobCustomNoiseFunction?` | `null`        | Custom procedural displacement function used when `noiseType` is `BlobNoiseType.custom`.                                |
| `controller`               | `BlobController?`          | `null`        | External controller for runtime manipulation.                                                                           |
| `gradient`                 | `Gradient`                 | `Linear`      | Color gradient (Linear, Radial, or Sweep) mapped in 3D object space.                                                    |
| `isComplex`                | `bool`                     | `false`       | Enables temporal frame interleaving (striding) across alternating frames to halve per-frame CPU calculations.           |
| `webTemporalInterleaving`  | `bool`                     | `true`        | Automatically enables frame interleaving on Flutter Web to guarantee smooth 60 FPS.                                     |
| `maxWebParticles`          | `int?`                     | `3000`        | Automatic particle cap on Flutter Web to safeguard single-threaded JS performance.                                      |
| `autoPlay`                 | `bool`                     | `true`        | Whether the animation loop starts automatically. Set to `false` for battery savings on static views or widget tests.    |
| `autoPauseOffscreen`       | `bool`                     | `true`        | Automatically halts ticker and isolate (0% CPU/GPU) when scrolled out of viewport.                                      |
| `autoPauseOnAppBackground` | `bool`                     | `true`        | Automatically pauses when application is minimized, hidden, or in the background.                                       |
| `autoPauseOnRouteChange`   | `bool`                     | `true`        | Automatically pauses when navigated away from via Navigator routes (`ModalRoute`).                                      |
| `routeObserver`            | `RouteObserver?`           | `null`        | Optional observer for navigation route transitions.                                                                     |
| `interactive`              | `bool`                     | `true`        | When `false`, touches pass through seamlessly to underlying widgets in a `Stack`.                                       |
| `hitTestBehavior`          | `HitTestBehavior`          | `translucent` | Hit-test event dispatching behavior (`translucent`, `opaque`, `deferToChild`).                                          |

> [!TIP]
> **Performance & Particle Count (`particleCount`):**
> Increasing the particle count enhances visual fullness and detail, but directly increases computation time in the isolate and vertex drawing load on the GPU:
>
> - **1,000 – 3,000:** Ideal for low-end devices, battery-sensitive apps, or subtle background elements.
> - **3,000 – 6,000 (Default: `5000`):** Sweet spot for smooth 60/120 FPS on most modern mobile devices.
> - **8,000 – 20,000+:** Recommended for modern flagship phones, desktop, or web applications with capable GPUs.
>
> _(Note: These figures are approximations and may vary depending on target device hardware and workload)._

### Controller Properties (`BlobController`)

Manipulate the blob dynamically at runtime using the controller methods.

| Setter Method                             | Valid Range / Type  | Description                                                                      |
| :---------------------------------------- | :------------------ | :------------------------------------------------------------------------------- |
| `pause()`                                 | -                   | Stops the animation ticker completely (0% CPU/battery usage).                    |
| `resume()`                                | -                   | Resumes the animation loop if paused.                                            |
| `isPaused`                                | `true`/`false`      | Getter checking whether the animation loop is currently paused.                  |
| `setParticleCount(val)`                   | `10` - `100000`     | Dynamically sets particle count (reallocates buffers).                           |
| `setAutoFit(val)`                         | `true`/`false`      | Toggles dynamic viewport-fitting radius.                                         |
| `setRadiusFactor(val)`                    | `double`            | Changes container dimension multiplier in auto-fit mode.                         |
| `setEnableDepthSort(val)`                 | `true`/`false`      | Toggles isolate $O(N)$ Z-depth sorting (Painter's algorithm).                    |
| `setEnableDepthCueing(val)`               | `true`/`false`      | Toggles atmospheric perspective depth scaling.                                   |
| `setDepthCueingFactor(val)`               | `0.0` - `1.0`       | Adjusts depth attenuation strength.                                              |
| `setIsComplex(val)`                       | `true`/`false`      | Enables/disables temporal frame interleaving (striding).                         |
| `setWebTemporalInterleaving(val)`         | `true`/`false`      | Toggles temporal frame interleaving on Web.                                      |
| `setMaxWebParticles(val)`                 | `int?`              | Sets or clears web particle count limit.                                         |
| `setBlobiness(val)`                       | `0.0` - `5.0`       | Amplitude of noise displacement.                                                 |
| `setSpeed(val)`                           | `0.0` - `10.0`      | Playback speed of the animation.                                                 |
| `setRotationX(val)` / `setRotationY(val)` | `double` (radians)  | Sets persistent 3D orientation pitch & yaw angles.                               |
| `setRotation({x, y})`                     | `double?` (radians) | Sets both 3D orientation angles simultaneously.                                  |
| `setDispersion(val)`                      | `0.0` - `3.0`       | Outward radial displacement.                                                     |
| `setNoiseFrequency(val)`                  | `0.1` - `5.0`       | Density of the noise ripples.                                                    |
| `setNoiseType(type)`                      | `Enum`              | Changes the deformation algorithm.                                               |
| `setCustomNoise(fn, {switchToCustom})`    | `Function?`         | Sets custom procedural noise callback and optionally sets noiseType to `custom`. |
| `setIsRainbowMode(bool)`                  | `true`/`false`      | Cycles colors through the HSV spectrum.                                          |
| `zoomIn(val)` / `zoomOut`                 | -                   | Scales the blob size dynamically.                                                |

_(Check the source code for a complete list of advanced physics and shader properties)._

---
