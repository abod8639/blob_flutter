# blob_flutter on-device benchmark

A small Android app that runs the same scenarios against either the current
source of `blob_flutter` or the published `1.1.0`, and records frame timings,
CPU time and memory on a real phone. Results are summarized in the
[Performance benchmark](../README.md#performance-benchmark) section of the
package README.

## Running

Connect one Android phone with USB debugging, unlock it and leave it alone:

```bash
./run.sh current current-1
./run.sh 1.1.0 v110-1
./run.sh 1.1.0 v110-2
./run.sh current current-2
dart tool/report.dart > report.md
```

Each run builds a release APK (arm64), installs it, waits `REST_SECONDS`
(default 60) for the phone to settle, then takes about six minutes. Running
the versions in A-B-B-A order evens out the phone warming up. Set
`ANDROID_SERIAL` when more than one device is connected, and `QUICK=true` for
a two-second-per-scenario smoke test.

## What it measures

- **Compute kernel**: `BlobMath.projectParticles` and
  `BlobMath.sortParticlesByDepth` timed directly, which is the per-frame work
  the worker isolate does.
- **Rendering scenarios**: a full-screen `BlobFlutter`, 3 s warm-up, then
  10 s measured. For each:
  - FPS (frames the framework drew);
  - build and raster times from `FrameTiming`, with jank counted as frames
    over the display's frame budget;
  - CPU time of the process from `/proc/self`, split into the UI thread, the
    raster threads and everything else (mostly the worker isolate);
  - resident memory.

Common scenarios use the legacy constructor parameters (`particleCount`,
`noiseType`, …) because both versions understand them. `variants/` adds
scenarios for features that only exist in the current version.
