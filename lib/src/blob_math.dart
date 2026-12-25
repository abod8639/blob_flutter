import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;

import 'blob_audio.dart';
import 'blob_noise_type.dart';
import 'style/blob_interaction.dart' show BlobTouchMode;
import 'style/blob_shape.dart' show BlobTopology;

/// Function signature for a single-particle noise displacement function.
///
/// Selected once per frame via [BlobMath._selectNoise], then called for every
/// particle.  This moves the [BlobNoiseType] switch from O(particleCount) to
/// O(1) per frame.
typedef _NoiseFunc = double Function(
  double px,
  double py,
  double pz,
  double f,
  double time,
  double time15,
  double blobiness,
);

/// Function signature for a user-defined 3D procedural noise algorithm.
///
/// Evaluates the radial displacement of a particle located at ([px], [py], [pz])
/// on the unit sphere, given the noise [frequency], elapsed animation [time],
/// and global deformation factor [blobiness].
///
/// The returned double is the displacement multiplier (centered around 1.0).
/// Displacements > 1.0 push the particle outward; values < 1.0 pull it inward.
typedef BlobCustomNoiseFunction = double Function(
  double px,
  double py,
  double pz,
  double frequency,
  double time,
  double blobiness,
);

/// Utility class for all 3D particle mathematics.
///
/// Uses a flat [Float32List] for the base sphere (BUG-07 fix):
/// Points are packed as `[x0,y0,z0, x1,y1,z1, ...]`.
/// Access via index `i*3`, `i*3+1`, `i*3+2`.
class BlobMath {
  /// Constant: 2π, used for time wrapping.
  static const double twoPi = pi * 2.0;

  /// Constant: golden angle in radians for Fibonacci lattice.
  static const double _goldenAngle = pi * (3.0 - 2.2360679774997896);

  /// Computes the azimuthal angle $\phi = \text{atan2}(pz, px)$ in radians,
  /// bounded within `[-π, π]`.
  ///
  /// Accepts any real values (including negative). Useful for cylindrical, vortex,
  /// or longitude-dependent deformation.
  static double azimuth(double px, double pz) => atan2(pz, px);

  /// Computes the elevation (polar) angle $\theta = \text{asin}(py)$ in radians,
  /// safely clamped within `[-π/2, π/2]`.
  ///
  /// Accepts negative values; prevents `NaN` by clamping [py] to `[-1.0, 1.0]`.
  /// Useful for latitude-dependent deformation (such as ring compression or polar flattening).
  static double elevation(double py) => asin(py.clamp(-1.0, 1.0));

  /// Computes the 2D planar distance $\sqrt{x^2 + z^2}$ from the vertical Y-axis.
  ///
  /// Accepts negative values; always returns a value `>= 0.0`.
  static double distance2D(double x, double z) => sqrt(x * x + z * z);

  /// Smooth Hermite interpolation between [edge0] and [edge1].
  ///
  /// Accepts negative values for all parameters. Returns `0.0` when [x] `<=`
  /// [edge0] and `1.0` when [x] `>=` [edge1].
  static double smoothstep(double edge0, double edge1, double x) {
    if (edge0 == edge1) return x < edge0 ? 0.0 : 1.0;
    final double t = ((x - edge0) / (edge1 - edge0)).clamp(0.0, 1.0);
    return t * t * (3.0 - 2.0 * t);
  }

  /// Guards a displacement value against `NaN` and `Infinity`, clamping it to
  /// the safe range `[min, max]`. Defaults to `[0.05, 5.0]`.
  ///
  /// Accepts any double (including negative values, which are clamped to [min]).
  static double clampDisplacement(double value,
      [double min = 0.05, double max = 5.0]) {
    if (value.isNaN || value.isInfinite) return 1.0;
    if (value < min) return min;
    if (value > max) return max;
    return value;
  }

  // Simplex 3D gradients and static permutation table
  static final Float32List _grad3 = Float32List.fromList([
    1,
    1,
    0,
    -1,
    1,
    0,
    1,
    -1,
    0,
    -1,
    -1,
    0,
    1,
    0,
    1,
    -1,
    0,
    1,
    1,
    0,
    -1,
    -1,
    0,
    -1,
    0,
    1,
    1,
    0,
    -1,
    1,
    0,
    1,
    -1,
    0,
    -1,
    -1,
    1,
    1,
    0,
    0,
    -1,
    1,
    -1,
    1,
    0,
    0,
    -1,
    -1,
  ]);

  static final Uint8List _perm = _initPerm();

  static Uint8List _initPerm() {
    final p = Uint8List(512);
    // Fixed deterministic seed permutation for zero frame allocations and consistency
    final base = List<int>.generate(256, (i) => (i * 151 + 73) & 255);
    for (int i = 0; i < 512; i++) {
      p[i] = base[i & 255];
    }
    return p;
  }

  /// Evaluates 3D Simplex noise at coordinates ([x], [y], [z]).
  /// Returns value approximately in range `[-1.0, 1.0]`.
  static double fastSimplex3D(double xin, double yin, double zin) {
    const double f3 = 1.0 / 3.0;
    final double s = (xin + yin + zin) * f3;
    final int i = (xin + s).floor();
    final int j = (yin + s).floor();
    final int k = (zin + s).floor();

    const double g3 = 1.0 / 6.0;
    final double t = (i + j + k) * g3;
    final double x00 = i - t;
    final double y00 = j - t;
    final double z00 = k - t;
    final double x0 = xin - x00;
    final double y0 = yin - y00;
    final double z0 = zin - z00;

    int i1, j1, k1;
    int i2, j2, k2;

    if (x0 >= y0) {
      if (y0 >= z0) {
        i1 = 1;
        j1 = 0;
        k1 = 0;
        i2 = 1;
        j2 = 1;
        k2 = 0;
      } else if (x0 >= z0) {
        i1 = 1;
        j1 = 0;
        k1 = 0;
        i2 = 1;
        j2 = 0;
        k2 = 1;
      } else {
        i1 = 0;
        j1 = 0;
        k1 = 1;
        i2 = 1;
        j2 = 0;
        k2 = 1;
      }
    } else {
      if (y0 < z0) {
        i1 = 0;
        j1 = 0;
        k1 = 1;
        i2 = 0;
        j2 = 1;
        k2 = 1;
      } else if (x0 < z0) {
        i1 = 0;
        j1 = 1;
        k1 = 0;
        i2 = 0;
        j2 = 1;
        k2 = 1;
      } else {
        i1 = 0;
        j1 = 1;
        k1 = 0;
        i2 = 1;
        j2 = 1;
        k2 = 0;
      }
    }

    final double x1 = x0 - i1 + g3;
    final double y1 = y0 - j1 + g3;
    final double z1 = z0 - k1 + g3;
    final double x2 = x0 - i2 + 2.0 * g3;
    final double y2 = y0 - j2 + 2.0 * g3;
    final double z2 = z0 - k2 + 2.0 * g3;
    final double x3 = x0 - 1.0 + 3.0 * g3;
    final double y3 = y0 - 1.0 + 3.0 * g3;
    final double z3 = z0 - 1.0 + 3.0 * g3;

    final int ii = i & 255;
    final int jj = j & 255;
    final int kk = k & 255;

    double n0 = 0.0, n1 = 0.0, n2 = 0.0, n3 = 0.0;

    double t0 = 0.6 - x0 * x0 - y0 * y0 - z0 * z0;
    if (t0 > 0) {
      t0 *= t0;
      final int gi0 = (_perm[ii + _perm[jj + _perm[kk]]] % 12) * 3;
      n0 = t0 *
          t0 *
          (_grad3[gi0] * x0 + _grad3[gi0 + 1] * y0 + _grad3[gi0 + 2] * z0);
    }

    double t1 = 0.6 - x1 * x1 - y1 * y1 - z1 * z1;
    if (t1 > 0) {
      t1 *= t1;
      final int gi1 =
          (_perm[ii + i1 + _perm[jj + j1 + _perm[kk + k1]]] % 12) * 3;
      n1 = t1 *
          t1 *
          (_grad3[gi1] * x1 + _grad3[gi1 + 1] * y1 + _grad3[gi1 + 2] * z1);
    }

    double t2 = 0.6 - x2 * x2 - y2 * y2 - z2 * z2;
    if (t2 > 0) {
      t2 *= t2;
      final int gi2 =
          (_perm[ii + i2 + _perm[jj + j2 + _perm[kk + k2]]] % 12) * 3;
      n2 = t2 *
          t2 *
          (_grad3[gi2] * x2 + _grad3[gi2 + 1] * y2 + _grad3[gi2 + 2] * z2);
    }

    double t3 = 0.6 - x3 * x3 - y3 * y3 - z3 * z3;
    if (t3 > 0) {
      t3 *= t3;
      final int gi3 = (_perm[ii + 1 + _perm[jj + 1 + _perm[kk + 1]]] % 12) * 3;
      n3 = t3 *
          t3 *
          (_grad3[gi3] * x3 + _grad3[gi3 + 1] * y3 + _grad3[gi3 + 2] * z3);
    }

    return 32.0 * (n0 + n1 + n2 + n3);
  }

  // ── Per-particle noise functions ────────────────────────────────────────────
  //
  // Each static method corresponds to one [BlobNoiseType] variant and is
  // selected once per frame by [_selectNoise], eliminating the O(particleCount)
  // switch that previously ran inside the particle loop.

  static double _harmonicNoise(double px, double py, double pz, double f,
      double time, double time15, double blobiness) {
    final double n = sin(px * 3.0 * f + time) *
        cos(py * 2.0 * f - time) *
        sin(pz * 4.0 * f + time15);
    return 1.0 + n * 0.3 * blobiness;
  }

  static double _spikyNoise(double px, double py, double pz, double f,
      double time, double time15, double blobiness) {
    final double raw = (sin(px * 4.0 * f + time) +
            cos(py * 4.0 * f - time) +
            sin(pz * 4.0 * f + time15)) *
        0.3333333333333333;
    final double spike = 1.0 - raw.abs();
    final double n = spike * spike * spike;
    return 1.0 + (n * 0.6 - 0.1) * blobiness;
  }

  static double _fractalNoise(double px, double py, double pz, double f,
      double time, double time15, double blobiness) {
    double n = sin(px * 2.0 * f + time) *
        cos(py * 2.0 * f - time) *
        sin(pz * 2.0 * f + time);
    n += 0.5 * (sin(px * 4.0 * f - time15) * cos(py * 4.0 * f + time15));
    n += 0.25 *
        (sin(px * 8.0 * f + time * 2.0) * sin(pz * 8.0 * f - time * 2.0));
    return 1.0 + n * 0.22 * blobiness;
  }

  static double _cellularNoise(double px, double py, double pz, double f,
      double time, double time15, double blobiness) {
    final double c1 = cos(px * 3.0 * f + time);
    final double c2 = cos(py * 3.0 * f - time);
    final double c3 = cos(pz * 3.0 * f + time15);
    final double cell =
        sqrt((c1 * c1 + c2 * c2 + c3 * c3) * 0.3333333333333333);
    return 1.0 + (cell - 0.58) * 0.5 * blobiness;
  }

  static double _vortexNoise(double px, double py, double pz, double f,
      double time, double time15, double blobiness) {
    final double angle = py * 3.0 + time;
    final double cosA = cos(angle);
    final double sinA = sin(angle);
    final double tx = px * cosA - pz * sinA;
    final double tz = px * sinA + pz * cosA;
    final double n =
        sin(tx * 3.0 * f) * cos(tz * 3.0 * f + time) * cos(py * 2.0 * f);
    return 1.0 + n * 0.35 * blobiness;
  }

  static double _sphericalHarmonicsNoise(double px, double py, double pz,
      double f, double time, double time15, double blobiness) {
    final double phi = atan2(pz, px);
    final double theta = asin(py.clamp(-1.0, 1.0));
    final double n = sin(4.0 * phi * f + time) * cos(3.0 * theta * f + time15);
    return 1.0 + n * 0.35 * blobiness;
  }

  static double _simplexNoise(double px, double py, double pz, double f,
      double time, double time15, double blobiness) {
    final double n = fastSimplex3D(
      px * f * 1.5 + sin(time * 0.5) * 0.2,
      py * f * 1.5 + cos(time * 0.5) * 0.2,
      pz * f * 1.5 + time * 0.3,
    );
    return 1.0 + n * 0.35 * blobiness;
  }

  static double _waveNoise(double px, double py, double pz, double f,
      double time, double time15, double blobiness) {
    // 1. Semi-flat oblate spheroid profile (compresses Y-axis)
    final double flatFactor = (blobiness * 0.7 + 0.3).clamp(0.2, 1.5);
    final double flatR = 1.0 / sqrt(1.0 + 5.0 * py * py);
    final double baseShape = 1.0 + (flatR - 1.0) * flatFactor;

    // 2. Multi-directional traveling wave synthesis
    // Primary swell along diagonal vector (0.85, 0.52)
    final double d1 = px * 0.85 + pz * 0.52;
    final double phase1 = d1 * 3.5 * f + time * 2.2;
    // Stokes wave sharpening (crest sharpening via second harmonic)
    final double w1 = sin(phase1) + 0.3 * cos(phase1 * 2.0);

    // Crossing swell for realistic water surface interference
    final double d2 = -px * 0.52 + pz * 0.85;
    final double phase2 = d2 * 2.8 * f - time * 1.6;
    final double w2 = cos(phase2) * 0.65;

    // Radial concentric ripples expanding from center
    final double dist = sqrt(px * px + pz * pz);
    final double phase3 = dist * 5.0 * f - time15 * 1.8;
    final double w3 = sin(phase3) * 0.45;

    // Capillary surface shimmer
    final double phase4 = (px + pz) * 6.0 * f + time * 3.0;
    final double w4 = cos(phase4) * 0.2;

    final double wave = (w1 + w2 + w3 + w4) * 0.38;

    // Modulate semi-flat base with wave displacement and blobiness
    final double displacement = baseShape * (1.0 + wave * 0.4 * blobiness);
    return displacement.clamp(0.1, 4.0);
  }

  // Three harmonic evaluations create sharp, faceted ridges without the
  // neighborhood searches used by cellular noise or the four-corner simplex
  // evaluation. This keeps the cost close to the existing spiky model.
  static double _crystallineNoise(double px, double py, double pz, double f,
      double time, double time15, double blobiness) {
    final double wave = (sin(px * 3.2 * f + time * 0.35) +
            sin(py * 3.2 * f - time15 * 0.35) +
            cos(pz * 3.2 * f + time * 0.25)) *
        0.3333333333333333;
    final double ridge = 1.0 - wave.abs();
    final double facet = ridge * ridge;
    return 1.0 + (facet - 0.22) * 0.72 * blobiness;
  }

  // A compact six-wave stack gives the sphere broad cloudy forms plus finer
  // detail. It uses no allocations, square roots, or simplex lattice lookups.
  static double _nebulaNoise(double px, double py, double pz, double f,
      double time, double time15, double blobiness) {
    final double broad =
        sin(px * 1.8 * f + time * 0.45) * cos(py * 2.1 * f - time * 0.35);
    final double detail = sin(py * 3.7 * f + pz * 1.3 * f + time15 * 0.5) *
        cos(pz * 3.4 * f - px * 1.2 * f - time * 0.4);
    final double fine = sin((px - pz) * 6.0 * f + time * 0.3) *
        cos((py + pz) * 5.5 * f - time15 * 0.3);
    return 1.0 +
        (broad * 0.52 + detail * 0.30 + fine * 0.12) * 0.42 * blobiness;
  }

  /// Returns the noise function matching [type].
  ///
  /// Called **once per frame**, before the particle loop, so that the inner
  /// loop body contains only a direct function call with no branching.
  static _NoiseFunc _selectNoise(BlobNoiseType type,
      [BlobCustomNoiseFunction? customNoise]) {
    switch (type) {
      case BlobNoiseType.harmonic:
        return _harmonicNoise;
      case BlobNoiseType.spiky:
        return _spikyNoise;
      case BlobNoiseType.fractal:
        return _fractalNoise;
      case BlobNoiseType.cellular:
        return _cellularNoise;
      case BlobNoiseType.vortex:
        return _vortexNoise;
      case BlobNoiseType.sphericalHarmonics:
        return _sphericalHarmonicsNoise;
      case BlobNoiseType.simplex:
        return _simplexNoise;
      case BlobNoiseType.wave:
        return _waveNoise;
      case BlobNoiseType.crystalline:
        return _crystallineNoise;
      case BlobNoiseType.nebula:
        return _nebulaNoise;
      case BlobNoiseType.custom:
        if (customNoise != null) {
          return (px, py, pz, f, time, time15, blobiness) {
            final double val = customNoise(px, py, pz, f, time, blobiness);
            if (val.isNaN || val.isInfinite) return 1.0;
            return val < 0.05 ? 0.05 : (val > 5.0 ? 5.0 : val);
          };
        }
        return _harmonicNoise;
    }
  }

  /// Evaluates procedural noise displacement for [type]. Exposed for testing.
  static double evaluateNoiseForTesting(
    BlobNoiseType type,
    double px,
    double py,
    double pz,
    double f,
    double time,
    double time15,
    double blobiness, [
    BlobCustomNoiseFunction? customNoise,
  ]) {
    return _selectNoise(type, customNoise)(
        px, py, pz, f, time, time15, blobiness);
  }

  static final Map<int, Float32List> _sphereCache = {};
  static final Map<(BlobTopology, int), Float32List> _topologyCache = {};

  /// Maximum distinct sphere sizes held in memory at once.
  /// Prevents unbounded memory growth when [particleCount] is changed frequently
  /// (e.g. via a Slider). Oldest entry is evicted when the limit is reached.
  static const int _maxCacheEntries = 8;

  /// Generates 3D particle coordinates for the requested [topology], stored
  /// in a flat [Float32List] of length `samples * 3`.
  ///
  /// Layout: `[x0, y0, z0, x1, y1, z1, ...]`
  static Float32List generateTopology(BlobTopology topology, int samples) {
    assert(samples > 0, 'samples must be greater than 0');
    if (topology == BlobTopology.sphere) {
      return generateFibonacciSphere(samples);
    }

    final key = (topology, samples);
    final cached = _topologyCache[key];
    if (cached != null) return cached;

    if (_topologyCache.length >= _maxCacheEntries) {
      _topologyCache.remove(_topologyCache.keys.first);
    }

    final buffer = Float32List(samples * 3);
    switch (topology) {
      case BlobTopology.sphere:
        break;
      case BlobTopology.torus:
        const double majorR = 0.70;
        const double minorR = 0.30;
        const double r2a = 0.7548776662466927;
        const double r2b = 0.5698402909980532;
        for (int i = 0; i < samples; i++) {
          final double u = twoPi * ((i * r2a) % 1.0);
          final double v = twoPi * ((i * r2b) % 1.0);
          final double ringR = majorR + minorR * cos(v);
          final int idx = i * 3;
          buffer[idx] = ringR * cos(u);
          buffer[idx + 1] = minorR * sin(v);
          buffer[idx + 2] = ringR * sin(u);
        }
      case BlobTopology.ring:
        const double rMinSq = 0.58 * 0.58;
        const double rMaxSq = 1.02 * 1.02;
        const double r2a = 0.7548776662466927;
        const double r2b = 0.5698402909980532;
        const double phi = 0.6180339887498949;
        for (int i = 0; i < samples; i++) {
          final double u = (i * r2a) % 1.0;
          final double v = (i * r2b) % 1.0;
          final double rad = sqrt(rMinSq + u * (rMaxSq - rMinSq));
          final double theta = twoPi * v;
          final double y = (((i * phi) % 1.0) - 0.5) * 0.14;
          final int idx = i * 3;
          buffer[idx] = rad * cos(theta);
          buffer[idx + 1] = y;
          buffer[idx + 2] = rad * sin(theta);
        }
      case BlobTopology.cube:
        const double h = 0.72;
        const double r2a = 0.7548776662466927;
        const double r2b = 0.5698402909980532;
        for (int i = 0; i < samples; i++) {
          final int face = i % 6;
          final int k = i ~/ 6;
          final double u =
              samples <= 6 ? 0.0 : (((k * r2a) % 1.0) * 2.0 - 1.0) * h;
          final double v =
              samples <= 6 ? 0.0 : (((k * r2b) % 1.0) * 2.0 - 1.0) * h;
          final int idx = i * 3;
          switch (face) {
            case 0:
              buffer[idx] = h;
              buffer[idx + 1] = u;
              buffer[idx + 2] = v;
            case 1:
              buffer[idx] = -h;
              buffer[idx + 1] = u;
              buffer[idx + 2] = v;
            case 2:
              buffer[idx] = u;
              buffer[idx + 1] = h;
              buffer[idx + 2] = v;
            case 3:
              buffer[idx] = u;
              buffer[idx + 1] = -h;
              buffer[idx + 2] = v;
            case 4:
              buffer[idx] = u;
              buffer[idx + 1] = v;
              buffer[idx + 2] = h;
            default:
              buffer[idx] = u;
              buffer[idx + 1] = v;
              buffer[idx + 2] = -h;
          }
        }
      case BlobTopology.helix:
        const double rBase = 0.55;
        const double turns = 2.5;
        const double phi = 0.6180339887498949;
        for (int i = 0; i < samples; i++) {
          final int strand = i & 1;
          final int k = i >> 1;
          final int strandCount = (samples + 1 - strand) >> 1;
          final double t = strandCount > 1 ? k / (strandCount - 1) : 0.5;
          final double angle = t * twoPi * turns + strand * pi;
          final double tubeR = 0.055 * sqrt((i * phi) % 1.0);
          final double subAngle = _goldenAngle * i;
          final double r = rBase + tubeR * cos(subAngle);
          final int idx = i * 3;
          buffer[idx] = r * cos(angle);
          buffer[idx + 1] = (t * 2.0 - 1.0) * 0.85 + tubeR * sin(subAngle);
          buffer[idx + 2] = r * sin(angle);
        }
    }

    _topologyCache[key] = buffer;
    return buffer;
  }

  /// Generates points evenly distributed on a unit sphere using the Fibonacci
  /// lattice algorithm, stored in a flat [Float32List] of length `samples * 3`.
  ///
  /// Layout: `[x0, y0, z0, x1, y1, z1, ...]`
  ///
  /// BUG-01 fix: Guards against [samples] <= 1 to prevent division by zero.
  static Float32List generateFibonacciSphere(int samples) {
    assert(samples > 0, 'samples must be greater than 0');
    // PERF-08: Bounded Fibonacci Sphere Cache.
    // Return cached buffer if available.
    if (_sphereCache.containsKey(samples)) {
      return _sphereCache[samples]!;
    }
    // Evict the oldest entry to keep memory bounded.
    if (_sphereCache.length >= _maxCacheEntries) {
      _sphereCache.remove(_sphereCache.keys.first);
    }
    final buffer = Float32List(samples * 3);

    for (int i = 0; i < samples; i++) {
      // BUG-01: safe division — when samples == 1, y = 0.0
      final double y = samples > 1 ? 1.0 - (i / (samples - 1)) * 2.0 : 0.0;

      final double radiusAtY = sqrt((1.0 - y * y).clamp(0.0, 1.0));
      final double theta = _goldenAngle * i;

      buffer[i * 3] = cos(theta) * radiusAtY; // x
      buffer[i * 3 + 1] = y; // y
      buffer[i * 3 + 2] = sin(theta) * radiusAtY; // z
    }
    _sphereCache[samples] = buffer;
    return buffer;
  }

  /// Wraps [time] to stay within `[0, 2π * 100]` to prevent floating-point
  /// precision degradation over long runtimes (LOGIC-01 fix).
  static double wrapTime(double time) {
    const double limit = twoPi * 100.0;
    return time % limit;
  }

  static final Float32List _noCache = Float32List(0);

  /// Sound-driven displacement for [x], [y], [z] on the unit sphere, from an
  /// audio buffer laid out as [BlobAudioLayout]. Exposed for testing.
  @visibleForTesting
  static double audioDisplacementForTesting(
    Float32List audio,
    double x,
    double y,
    double z, {
    double rotationX = 0.0,
    double rotationY = 0.0,
  }) {
    final double cy = cos(rotationY), sy = sin(rotationY);
    final double cx = cos(rotationX), sx = sin(rotationX);
    return _AudioField(
            audio, cy, sy, sx * sy, cx, -sx * cy, -cx * sy, sx, cx * cy)
        .sphere(x, y, z);
  }

  /// Height of the wave carpet at grid position ([u], [v]) in `[-1, 1]`.
  /// Sphere displacement from [noise], plus the audio deformation if any.
  static double _sphereDisplacement(
      _NoiseFunc noise,
      _AudioField? audio,
      double px,
      double py,
      double pz,
      double f,
      double time,
      double time15,
      double blobiness) {
    final double d = noise(px, py, pz, f, time, time15, blobiness);
    if (audio == null) return d;
    final double withAudio = d + audio.sphere(px, py, pz);
    // Loud passages must never fold the surface through the centre.
    return withAudio < 0.2 ? 0.2 : withAudio;
  }

  /// Wave-carpet height at (u, v), plus the audio deformation if any.
  static double _waveDisplacement(_AudioField? audio, double u, double v,
      double f, double time, double time15, double blobiness) {
    final double h = _waveHeight(u, v, f, time, time15, blobiness);
    return audio == null ? h : h + audio.carpet(u, v);
  }

  static double _waveHeight(double u, double v, double f, double time,
      double time15, double blobiness) {
    final double phase1 = (u + v) * 3.5 * f + time * 2.5;
    final double w1 = sin(phase1) + 0.25 * cos(phase1 * 2.0);
    final double phase2 = (u - v) * 3.0 * f - time * 1.8;
    final double w2 = cos(phase2) * 0.65;
    final double rSq = sqrt(u * u + v * v);
    final double phase3 = rSq * 5.5 * f - time15 * 1.6;
    final double w3 = sin(phase3) * 0.45;
    final double phase4 = (u * 2.0 - v * 3.0) * 3.0 * f + time * 3.0;
    final double w4 = cos(phase4) * 0.2;
    return (w1 + w2 + w3 + w4) * 0.18 * blobiness;
  }

  /// Projects 3D sphere particles onto a 2D viewport with organic noise
  /// displacement, multi-touch dispersion, and perspective rotation.
  ///
  /// The noise algorithm is selected **once** via [_selectNoise] before the
  /// particle loop, avoiding O(count) branch evaluations per frame.
  ///
  /// [startIndex] and [stride] select the particles updated this frame. On
  /// their own, the others keep last frame's position. With [displacements]
  /// (a per-particle noise cache of at least [count] floats, kept between
  /// frames) only the noise is limited to that subset: every particle is
  /// still rotated and projected with the current camera.
  ///
  /// [audio] (laid out as [BlobAudioLayout], empty when silent) adds the
  /// sound-reactive deformation on top of the noise.
  static void projectParticles({
    required int count,
    required double radius,
    double scale = 1.0,
    double centerOffsetX = 0.0,
    double centerOffsetY = 0.0,
    required double blobiness,
    required double dispersion,
    required double rotationX,
    required double rotationY,
    required double time,
    required double viewportWidth,
    required double viewportHeight,
    required Float32List activeTouches,
    required Float32List baseSphere,
    required Float32List projectedPoints,
    required double autoRotationSpeed,
    required double noiseFrequency,
    required double viewDistance,
    BlobNoiseType noiseType = BlobNoiseType.harmonic,
    BlobCustomNoiseFunction? customNoise,
    double touchRadiusFactor = 1.0,
    BlobTouchMode touchMode = BlobTouchMode.repel,
    int startIndex = 0,
    int stride = 1,
    Float32List? depths,
    Float32List? displacements,
    Float32List? audio,
  }) {
    final double centerX = (viewportWidth / 2.0) + centerOffsetX;
    final double centerY = (viewportHeight / 2.0) + centerOffsetY;
    final double effectiveRadius = radius * scale;
    final double focalLength = effectiveRadius * viewDistance;

    // Auto-rotation angle derived from time and autoRotationSpeed.
    // For [BlobNoiseType.wave], disable auto-rotation so the carpet stays stationary
    // while 'speed' and 'time' exclusively drive wave noise propagation.
    final double autoRotY =
        noiseType == BlobNoiseType.wave ? 0.0 : time * autoRotationSpeed;
    final double totalRotY = autoRotY + rotationY;
    final double cosRotY = cos(totalRotY);
    final double sinRotY = sin(totalRotY);
    final double cosRotX = cos(rotationX);
    final double sinRotX = sin(rotationX);

    // Precompute combined 3x3 rotation matrix R = Rx * Ry
    // Eliminates per-particle matrix calculation and dependency stalls
    final double m00 = cosRotY;
    final double m02 = sinRotY;
    final double m10 = sinRotX * sinRotY;
    final double m11 = cosRotX;
    final double m12 = -sinRotX * cosRotY;
    final double m20 = -cosRotX * sinRotY;
    final double m21 = sinRotX;
    final double m22 = cosRotX * cosRotY;
    final bool isPitchZero = rotationX == 0.0;

    // Precalculate time constant for noise functions
    final double time15 = time * 1.5;
    final double f = noiseFrequency;

    // Cache variables for touch interaction
    final bool hasPointers = activeTouches.isNotEmpty;
    final int touchCount = activeTouches.length ~/ 2;
    final double effectiveTouchRadius =
        effectiveRadius * 2.0 * touchRadiusFactor;
    final double effectiveTouchRadiusSq =
        effectiveTouchRadius * effectiveTouchRadius;

    // Precompute touch bounding box (AABB) for early-exit rejection
    double touchMinX = double.infinity;
    double touchMaxX = -double.infinity;
    double touchMinY = double.infinity;
    double touchMaxY = -double.infinity;
    if (hasPointers) {
      for (int t = 0; t < touchCount; t++) {
        final double tx = activeTouches[t * 2];
        final double ty = activeTouches[t * 2 + 1];
        if (tx < touchMinX) touchMinX = tx;
        if (tx > touchMaxX) touchMaxX = tx;
        if (ty < touchMinY) touchMinY = ty;
        if (ty > touchMaxY) touchMaxY = ty;
      }
      touchMinX -= effectiveTouchRadius;
      touchMaxX += effectiveTouchRadius;
      touchMinY -= effectiveTouchRadius;
      touchMaxY += effectiveTouchRadius;
    }

    // ── Select noise function ONCE per frame (O(1)) ──────────────────────────
    final _NoiseFunc noise = _selectNoise(noiseType, customNoise);
    final _AudioField? audioField =
        audio != null && audio.length >= BlobAudioLayout.length
            ? _AudioField(audio, m00, m02, m10, m11, m12, m20, m21, m22)
            : null;
    // No local closures in this function: a variable captured by one lives
    // in a heap context instead of a register for the whole function, which
    // made every particle loop ~20% slower.

    final bool isWave = noiseType == BlobNoiseType.wave;
    final bool hasInteraction = hasPointers || dispersion > 0.0;

    // ── Interleaved noise cache ──────────────────────────────────────────────
    // Noise is the expensive part. With a cache, only this frame's subset
    // (startIndex, stride) gets fresh noise, but every particle is rotated and
    // projected, so interleaving never leaves half the blob a frame behind.
    final bool cached = displacements != null && displacements.length >= count;
    final Float32List cache = cached ? displacements : _noCache;
    final int projectStart = cached ? 0 : startIndex;
    final int projectStride = cached ? 1 : stride;
    final int waveCols = count > 0 ? max(1, sqrt(count).round()) : 1;
    final int waveRows = count > 0 ? max(1, (count / waveCols).ceil()) : 1;
    if (cached) {
      if (isWave) {
        final int lastRow = count - (waveRows - 1) * waveCols;
        final double invRows = waveRows > 1 ? 2.0 / (waveRows - 1) : 0.0;
        int r = startIndex ~/ waveCols;
        int c = startIndex % waveCols;
        for (int i = startIndex; i < count; i += stride) {
          final int ptsInRow = (r == waveRows - 1) ? lastRow : waveCols;
          final double u =
              ptsInRow > 1 ? (c / (ptsInRow - 1)) * 2.0 - 1.0 : 0.0;
          final double v = waveRows > 1 ? r * invRows - 1.0 : 0.0;
          cache[i] =
              _waveDisplacement(audioField, u, v, f, time, time15, blobiness);
          c += stride;
          while (c >= waveCols && r < waveRows - 1) {
            c -= waveCols;
            r++;
          }
        }
      } else if (audioField == null && noiseType != BlobNoiseType.custom) {
        // Specialized per-noise loops eliminate indirect function calls so
        // Dart AOT & Wasm inline trig directly inside each hot loop.
        switch (noiseType) {
          case BlobNoiseType.harmonic:
            for (int i = startIndex; i < count; i += stride) {
              final int base = i * 3;
              cache[i] = _harmonicNoise(baseSphere[base], baseSphere[base + 1],
                  baseSphere[base + 2], f, time, time15, blobiness);
            }
          case BlobNoiseType.spiky:
            for (int i = startIndex; i < count; i += stride) {
              final int base = i * 3;
              cache[i] = _spikyNoise(baseSphere[base], baseSphere[base + 1],
                  baseSphere[base + 2], f, time, time15, blobiness);
            }
          case BlobNoiseType.fractal:
            for (int i = startIndex; i < count; i += stride) {
              final int base = i * 3;
              cache[i] = _fractalNoise(baseSphere[base], baseSphere[base + 1],
                  baseSphere[base + 2], f, time, time15, blobiness);
            }
          case BlobNoiseType.cellular:
            for (int i = startIndex; i < count; i += stride) {
              final int base = i * 3;
              cache[i] = _cellularNoise(baseSphere[base], baseSphere[base + 1],
                  baseSphere[base + 2], f, time, time15, blobiness);
            }
          case BlobNoiseType.vortex:
            for (int i = startIndex; i < count; i += stride) {
              final int base = i * 3;
              cache[i] = _vortexNoise(baseSphere[base], baseSphere[base + 1],
                  baseSphere[base + 2], f, time, time15, blobiness);
            }
          case BlobNoiseType.sphericalHarmonics:
            for (int i = startIndex; i < count; i += stride) {
              final int base = i * 3;
              cache[i] = _sphericalHarmonicsNoise(
                  baseSphere[base],
                  baseSphere[base + 1],
                  baseSphere[base + 2],
                  f,
                  time,
                  time15,
                  blobiness);
            }
          case BlobNoiseType.simplex:
            for (int i = startIndex; i < count; i += stride) {
              final int base = i * 3;
              cache[i] = _simplexNoise(baseSphere[base], baseSphere[base + 1],
                  baseSphere[base + 2], f, time, time15, blobiness);
            }
          case BlobNoiseType.crystalline:
            for (int i = startIndex; i < count; i += stride) {
              final int base = i * 3;
              cache[i] = _crystallineNoise(
                  baseSphere[base],
                  baseSphere[base + 1],
                  baseSphere[base + 2],
                  f,
                  time,
                  time15,
                  blobiness);
            }
          case BlobNoiseType.nebula:
            for (int i = startIndex; i < count; i += stride) {
              final int base = i * 3;
              cache[i] = _nebulaNoise(baseSphere[base], baseSphere[base + 1],
                  baseSphere[base + 2], f, time, time15, blobiness);
            }
          case BlobNoiseType.wave:
          case BlobNoiseType.custom:
            break;
        }
      } else {
        for (int i = startIndex; i < count; i += stride) {
          final int base = i * 3;
          cache[i] = _sphereDisplacement(
              noise,
              audioField,
              baseSphere[base],
              baseSphere[base + 1],
              baseSphere[base + 2],
              f,
              time,
              time15,
              blobiness);
        }
      }
    }

    if (isWave) {
      // Constants for flat square carpet tilt (approx. 50 deg for 3D perspective)
      const double sinTilt = 0.7660444; // sin(50°)
      const double cosTilt = 0.6427876; // cos(50°)
      final int cols = waveCols;
      final int rows = waveRows;
      final int lastRowPts = count - (rows - 1) * cols;
      final double invRows = rows > 1 ? 2.0 / (rows - 1) : 0.0;

      if (!hasInteraction) {
        // Fast path for wave (no touch / dispersion, no per-particle ~/ or %)
        int r = projectStart ~/ cols;
        int c = projectStart % cols;
        for (int i = projectStart; i < count; i += projectStride) {
          final int ptsInRow = (r == rows - 1) ? lastRowPts : cols;

          final double u =
              ptsInRow > 1 ? (c / (ptsInRow - 1)) * 2.0 - 1.0 : 0.0;
          final double v = rows > 1 ? r * invRows - 1.0 : 0.0;

          final double h = cached
              ? cache[i]
              : _waveDisplacement(audioField, u, v, f, time, time15, blobiness);

          final double px = u;
          final double py = v * sinTilt + h * cosTilt;
          final double pz = v * cosTilt - h * sinTilt;

          final double rx = px * m00 + pz * m02;
          final double ry = isPitchZero ? py : (px * m10 + py * m11 + pz * m12);
          final double rz =
              px * m20 + (isPitchZero ? 0.0 : py * m21) + pz * m22;
          if (depths != null) {
            depths[i] = rz;
          }

          double safeZ = viewDistance + rz;
          if (safeZ < 0.65) {
            safeZ = 0.65;
          } else if (safeZ > 20.0) {
            safeZ = 20.0;
          }
          final double baseScale2 = focalLength / safeZ;

          final int outIndex = i * 2;
          projectedPoints[outIndex] = centerX + rx * baseScale2;
          projectedPoints[outIndex + 1] = centerY + ry * baseScale2;

          c += projectStride;
          while (c >= cols && r < rows - 1) {
            c -= cols;
            r++;
          }
        }
      } else {
        // Interactive path for wave (touch interaction & dispersion, no ~/ or %)
        int r = projectStart ~/ cols;
        int c = projectStart % cols;
        for (int i = projectStart; i < count; i += projectStride) {
          final int ptsInRow = (r == rows - 1) ? lastRowPts : cols;

          final double u =
              ptsInRow > 1 ? (c / (ptsInRow - 1)) * 2.0 - 1.0 : 0.0;
          final double v = rows > 1 ? r * invRows - 1.0 : 0.0;

          c += projectStride;
          while (c >= cols && r < rows - 1) {
            c -= cols;
            r++;
          }

          final double h = cached
              ? cache[i]
              : _waveDisplacement(audioField, u, v, f, time, time15, blobiness);

          final double px = u;
          final double py = v * sinTilt + h * cosTilt;
          final double pz = v * cosTilt - h * sinTilt;

          final double rx = px * m00 + pz * m02;
          final double ry = isPitchZero ? py : (px * m10 + py * m11 + pz * m12);
          final double rz =
              px * m20 + (isPitchZero ? 0.0 : py * m21) + pz * m22;
          if (depths != null) {
            depths[i] = rz;
          }

          double safeZ = viewDistance + rz;
          if (safeZ < 0.65) {
            safeZ = 0.65;
          } else if (safeZ > 20.0) {
            safeZ = 20.0;
          }
          final double baseScale2 = focalLength / safeZ;

          final double screenX = centerX + rx * baseScale2;
          final double screenY = centerY + ry * baseScale2;

          final int outIndex = i * 2;
          if (touchMode == BlobTouchMode.repel) {
            double extraPush = 0.0;
            if (hasPointers) {
              if (screenX >= touchMinX &&
                  screenX <= touchMaxX &&
                  screenY >= touchMinY &&
                  screenY <= touchMaxY) {
                for (int t = 0; t < touchCount; t++) {
                  final double dx = screenX - activeTouches[t * 2];
                  final double dy = screenY - activeTouches[t * 2 + 1];
                  final double distSq = dx * dx + dy * dy;
                  if (distSq < effectiveTouchRadiusSq) {
                    final double normDistSq = distSq / effectiveTouchRadiusSq;
                    final double influence = 1.0 - normDistSq;
                    final double smoothInfluence = influence * influence;
                    extraPush += dispersion * smoothInfluence * 2.5;
                  }
                }
              }
            } else if (dispersion > 0.0) {
              extraPush = dispersion;
            }
            if (extraPush > 0.0) {
              final double pushScale =
                  1.0 + (extraPush > 4.0 ? 4.0 : extraPush);
              final double scaledBase = baseScale2 * pushScale;
              projectedPoints[outIndex] = centerX + rx * scaledBase;
              projectedPoints[outIndex + 1] = centerY + ry * scaledBase;
            } else {
              projectedPoints[outIndex] = screenX;
              projectedPoints[outIndex + 1] = screenY;
            }
          } else if (touchMode == BlobTouchMode.attract) {
            double outX = screenX;
            double outY = screenY;
            if (hasPointers) {
              if (screenX >= touchMinX &&
                  screenX <= touchMaxX &&
                  screenY >= touchMinY &&
                  screenY <= touchMaxY) {
                for (int t = 0; t < touchCount; t++) {
                  final double tx = activeTouches[t * 2];
                  final double ty = activeTouches[t * 2 + 1];
                  final double dx = tx - outX;
                  final double dy = ty - outY;
                  final double distSq = dx * dx + dy * dy;
                  if (distSq < effectiveTouchRadiusSq) {
                    final double influence =
                        1.0 - (distSq / effectiveTouchRadiusSq);
                    final double pull =
                        (dispersion * influence * influence * 0.65)
                            .clamp(0.0, 0.9);
                    outX += dx * pull;
                    outY += dy * pull;
                  }
                }
              }
            } else if (dispersion > 0.0) {
              final double contract = 1.0 / (1.0 + dispersion * 0.5);
              outX = centerX + (screenX - centerX) * contract;
              outY = centerY + (screenY - centerY) * contract;
            }
            projectedPoints[outIndex] = outX;
            projectedPoints[outIndex + 1] = outY;
          } else {
            double outX = screenX;
            double outY = screenY;
            if (hasPointers) {
              if (screenX >= touchMinX &&
                  screenX <= touchMaxX &&
                  screenY >= touchMinY &&
                  screenY <= touchMaxY) {
                for (int t = 0; t < touchCount; t++) {
                  final double tx = activeTouches[t * 2];
                  final double ty = activeTouches[t * 2 + 1];
                  final double dx = outX - tx;
                  final double dy = outY - ty;
                  final double distSq = dx * dx + dy * dy;
                  if (distSq < effectiveTouchRadiusSq) {
                    final double influence =
                        1.0 - (distSq / effectiveTouchRadiusSq);
                    final double angle =
                        dispersion * influence * influence * 2.2;
                    final double c = cos(angle);
                    final double s = sin(angle);
                    outX = tx + (dx * c - dy * s);
                    outY = ty + (dx * s + dy * c);
                  }
                }
              }
            } else if (dispersion > 0.0) {
              final double dx = screenX - centerX;
              final double dy = screenY - centerY;
              final double angle = dispersion * 1.5;
              final double c = cos(angle);
              final double s = sin(angle);
              outX = centerX + (dx * c - dy * s);
              outY = centerY + (dx * s + dy * c);
            }
            projectedPoints[outIndex] = outX;
            projectedPoints[outIndex + 1] = outY;
          }
        }
      }
    } else if (!hasInteraction) {
      // ── Ultra-Fast Path (Zero touch / dispersion branches - 99.9% of frames) ──
      if (!cached && audioField == null && noiseType != BlobNoiseType.custom) {
        // Inline-friendly specialized loop per noise type (eliminates indirect calls).
        switch (noiseType) {
          case BlobNoiseType.harmonic:
            for (int i = projectStart; i < count; i += projectStride) {
              final int base = i * 3;
              final double bx = baseSphere[base];
              final double by = baseSphere[base + 1];
              final double bz = baseSphere[base + 2];
              final double d =
                  _harmonicNoise(bx, by, bz, f, time, time15, blobiness);
              final double px = bx * d, py = by * d, pz = bz * d;
              final double rx = px * m00 + pz * m02;
              final double ry =
                  isPitchZero ? py : (px * m10 + py * m11 + pz * m12);
              final double rz =
                  px * m20 + (isPitchZero ? 0.0 : py * m21) + pz * m22;
              if (depths != null) depths[i] = rz;
              double safeZ = viewDistance + rz;
              if (safeZ < 0.65) {
                safeZ = 0.65;
              } else if (safeZ > 20.0) {
                safeZ = 20.0;
              }
              final double s = focalLength / safeZ;
              final int o = i * 2;
              projectedPoints[o] = centerX + rx * s;
              projectedPoints[o + 1] = centerY + ry * s;
            }
          case BlobNoiseType.simplex:
            for (int i = projectStart; i < count; i += projectStride) {
              final int base = i * 3;
              final double bx = baseSphere[base];
              final double by = baseSphere[base + 1];
              final double bz = baseSphere[base + 2];
              final double d =
                  _simplexNoise(bx, by, bz, f, time, time15, blobiness);
              final double px = bx * d, py = by * d, pz = bz * d;
              final double rx = px * m00 + pz * m02;
              final double ry =
                  isPitchZero ? py : (px * m10 + py * m11 + pz * m12);
              final double rz =
                  px * m20 + (isPitchZero ? 0.0 : py * m21) + pz * m22;
              if (depths != null) depths[i] = rz;
              double safeZ = viewDistance + rz;
              if (safeZ < 0.65) {
                safeZ = 0.65;
              } else if (safeZ > 20.0) {
                safeZ = 20.0;
              }
              final double s = focalLength / safeZ;
              final int o = i * 2;
              projectedPoints[o] = centerX + rx * s;
              projectedPoints[o + 1] = centerY + ry * s;
            }
          case BlobNoiseType.spiky:
            for (int i = projectStart; i < count; i += projectStride) {
              final int base = i * 3;
              final double bx = baseSphere[base];
              final double by = baseSphere[base + 1];
              final double bz = baseSphere[base + 2];
              final double d =
                  _spikyNoise(bx, by, bz, f, time, time15, blobiness);
              final double px = bx * d, py = by * d, pz = bz * d;
              final double rx = px * m00 + pz * m02;
              final double ry =
                  isPitchZero ? py : (px * m10 + py * m11 + pz * m12);
              final double rz =
                  px * m20 + (isPitchZero ? 0.0 : py * m21) + pz * m22;
              if (depths != null) depths[i] = rz;
              double safeZ = viewDistance + rz;
              if (safeZ < 0.65) {
                safeZ = 0.65;
              } else if (safeZ > 20.0) {
                safeZ = 20.0;
              }
              final double s = focalLength / safeZ;
              final int o = i * 2;
              projectedPoints[o] = centerX + rx * s;
              projectedPoints[o + 1] = centerY + ry * s;
            }
          case BlobNoiseType.fractal:
            for (int i = projectStart; i < count; i += projectStride) {
              final int base = i * 3;
              final double bx = baseSphere[base];
              final double by = baseSphere[base + 1];
              final double bz = baseSphere[base + 2];
              final double d =
                  _fractalNoise(bx, by, bz, f, time, time15, blobiness);
              final double px = bx * d, py = by * d, pz = bz * d;
              final double rx = px * m00 + pz * m02;
              final double ry =
                  isPitchZero ? py : (px * m10 + py * m11 + pz * m12);
              final double rz =
                  px * m20 + (isPitchZero ? 0.0 : py * m21) + pz * m22;
              if (depths != null) depths[i] = rz;
              double safeZ = viewDistance + rz;
              if (safeZ < 0.65) {
                safeZ = 0.65;
              } else if (safeZ > 20.0) {
                safeZ = 20.0;
              }
              final double s = focalLength / safeZ;
              final int o = i * 2;
              projectedPoints[o] = centerX + rx * s;
              projectedPoints[o + 1] = centerY + ry * s;
            }
          case BlobNoiseType.cellular:
            for (int i = projectStart; i < count; i += projectStride) {
              final int base = i * 3;
              final double bx = baseSphere[base];
              final double by = baseSphere[base + 1];
              final double bz = baseSphere[base + 2];
              final double d =
                  _cellularNoise(bx, by, bz, f, time, time15, blobiness);
              final double px = bx * d, py = by * d, pz = bz * d;
              final double rx = px * m00 + pz * m02;
              final double ry =
                  isPitchZero ? py : (px * m10 + py * m11 + pz * m12);
              final double rz =
                  px * m20 + (isPitchZero ? 0.0 : py * m21) + pz * m22;
              if (depths != null) depths[i] = rz;
              double safeZ = viewDistance + rz;
              if (safeZ < 0.65) {
                safeZ = 0.65;
              } else if (safeZ > 20.0) {
                safeZ = 20.0;
              }
              final double s = focalLength / safeZ;
              final int o = i * 2;
              projectedPoints[o] = centerX + rx * s;
              projectedPoints[o + 1] = centerY + ry * s;
            }
          case BlobNoiseType.vortex:
            for (int i = projectStart; i < count; i += projectStride) {
              final int base = i * 3;
              final double bx = baseSphere[base];
              final double by = baseSphere[base + 1];
              final double bz = baseSphere[base + 2];
              final double d =
                  _vortexNoise(bx, by, bz, f, time, time15, blobiness);
              final double px = bx * d, py = by * d, pz = bz * d;
              final double rx = px * m00 + pz * m02;
              final double ry =
                  isPitchZero ? py : (px * m10 + py * m11 + pz * m12);
              final double rz =
                  px * m20 + (isPitchZero ? 0.0 : py * m21) + pz * m22;
              if (depths != null) depths[i] = rz;
              double safeZ = viewDistance + rz;
              if (safeZ < 0.65) {
                safeZ = 0.65;
              } else if (safeZ > 20.0) {
                safeZ = 20.0;
              }
              final double s = focalLength / safeZ;
              final int o = i * 2;
              projectedPoints[o] = centerX + rx * s;
              projectedPoints[o + 1] = centerY + ry * s;
            }
          case BlobNoiseType.sphericalHarmonics:
            for (int i = projectStart; i < count; i += projectStride) {
              final int base = i * 3;
              final double bx = baseSphere[base];
              final double by = baseSphere[base + 1];
              final double bz = baseSphere[base + 2];
              final double d = _sphericalHarmonicsNoise(
                  bx, by, bz, f, time, time15, blobiness);
              final double px = bx * d, py = by * d, pz = bz * d;
              final double rx = px * m00 + pz * m02;
              final double ry =
                  isPitchZero ? py : (px * m10 + py * m11 + pz * m12);
              final double rz =
                  px * m20 + (isPitchZero ? 0.0 : py * m21) + pz * m22;
              if (depths != null) depths[i] = rz;
              double safeZ = viewDistance + rz;
              if (safeZ < 0.65) {
                safeZ = 0.65;
              } else if (safeZ > 20.0) {
                safeZ = 20.0;
              }
              final double s = focalLength / safeZ;
              final int o = i * 2;
              projectedPoints[o] = centerX + rx * s;
              projectedPoints[o + 1] = centerY + ry * s;
            }
          case BlobNoiseType.crystalline:
            for (int i = projectStart; i < count; i += projectStride) {
              final int base = i * 3;
              final double bx = baseSphere[base];
              final double by = baseSphere[base + 1];
              final double bz = baseSphere[base + 2];
              final double d =
                  _crystallineNoise(bx, by, bz, f, time, time15, blobiness);
              final double px = bx * d, py = by * d, pz = bz * d;
              final double rx = px * m00 + pz * m02;
              final double ry =
                  isPitchZero ? py : (px * m10 + py * m11 + pz * m12);
              final double rz =
                  px * m20 + (isPitchZero ? 0.0 : py * m21) + pz * m22;
              if (depths != null) depths[i] = rz;
              double safeZ = viewDistance + rz;
              if (safeZ < 0.65) {
                safeZ = 0.65;
              } else if (safeZ > 20.0) {
                safeZ = 20.0;
              }
              final double s = focalLength / safeZ;
              final int o = i * 2;
              projectedPoints[o] = centerX + rx * s;
              projectedPoints[o + 1] = centerY + ry * s;
            }
          case BlobNoiseType.nebula:
            for (int i = projectStart; i < count; i += projectStride) {
              final int base = i * 3;
              final double bx = baseSphere[base];
              final double by = baseSphere[base + 1];
              final double bz = baseSphere[base + 2];
              final double d =
                  _nebulaNoise(bx, by, bz, f, time, time15, blobiness);
              final double px = bx * d, py = by * d, pz = bz * d;
              final double rx = px * m00 + pz * m02;
              final double ry =
                  isPitchZero ? py : (px * m10 + py * m11 + pz * m12);
              final double rz =
                  px * m20 + (isPitchZero ? 0.0 : py * m21) + pz * m22;
              if (depths != null) depths[i] = rz;
              double safeZ = viewDistance + rz;
              if (safeZ < 0.65) {
                safeZ = 0.65;
              } else if (safeZ > 20.0) {
                safeZ = 20.0;
              }
              final double s = focalLength / safeZ;
              final int o = i * 2;
              projectedPoints[o] = centerX + rx * s;
              projectedPoints[o + 1] = centerY + ry * s;
            }
          case BlobNoiseType.wave:
          case BlobNoiseType.custom:
            break;
        }
      } else {
        for (int i = projectStart; i < count; i += projectStride) {
          final int base = i * 3;
          double px = baseSphere[base];
          double py = baseSphere[base + 1];
          double pz = baseSphere[base + 2];

          final double displacement = cached
              ? cache[i]
              : _sphereDisplacement(
                  noise, audioField, px, py, pz, f, time, time15, blobiness);
          px *= displacement;
          py *= displacement;
          pz *= displacement;

          final double rx = px * m00 + pz * m02;
          final double ry = isPitchZero ? py : (px * m10 + py * m11 + pz * m12);
          final double rz =
              px * m20 + (isPitchZero ? 0.0 : py * m21) + pz * m22;
          if (depths != null) {
            depths[i] = rz;
          }

          double safeZ = viewDistance + rz;
          if (safeZ < 0.65) {
            safeZ = 0.65;
          } else if (safeZ > 20.0) {
            safeZ = 20.0;
          }
          final double baseScale2 = focalLength / safeZ;

          final int outIndex = i * 2;
          projectedPoints[outIndex] = centerX + rx * baseScale2;
          projectedPoints[outIndex + 1] = centerY + ry * baseScale2;
        }
      }
    } else {
      // ── Interactive Path (Touch / Dispersion Active) ──
      for (int i = projectStart; i < count; i += projectStride) {
        final int base = i * 3;
        double px = baseSphere[base];
        double py = baseSphere[base + 1];
        double pz = baseSphere[base + 2];

        final double displacement = cached
            ? cache[i]
            : _sphereDisplacement(
                noise, audioField, px, py, pz, f, time, time15, blobiness);
        px *= displacement;
        py *= displacement;
        pz *= displacement;

        final double rx = px * m00 + pz * m02;
        final double ry = isPitchZero ? py : (px * m10 + py * m11 + pz * m12);
        final double rz = px * m20 + (isPitchZero ? 0.0 : py * m21) + pz * m22;
        if (depths != null) {
          depths[i] = rz;
        }

        double safeZ = viewDistance + rz;
        if (safeZ < 0.65) {
          safeZ = 0.65;
        } else if (safeZ > 20.0) {
          safeZ = 20.0;
        }
        final double baseScale2 = focalLength / safeZ;

        final double screenX = centerX + rx * baseScale2;
        final double screenY = centerY + ry * baseScale2;

        final int outIndex = i * 2;
        if (touchMode == BlobTouchMode.repel) {
          double extraPush = 0.0;
          if (hasPointers) {
            if (screenX >= touchMinX &&
                screenX <= touchMaxX &&
                screenY >= touchMinY &&
                screenY <= touchMaxY) {
              for (int t = 0; t < touchCount; t++) {
                final double dx = screenX - activeTouches[t * 2];
                final double dy = screenY - activeTouches[t * 2 + 1];
                final double distSq = dx * dx + dy * dy;
                if (distSq < effectiveTouchRadiusSq) {
                  final double normDistSq = distSq / effectiveTouchRadiusSq;
                  final double influence = 1.0 - normDistSq;
                  final double smoothInfluence = influence * influence;
                  extraPush += dispersion * smoothInfluence * 2.5;
                }
              }
            }
          } else if (dispersion > 0.0) {
            extraPush = dispersion;
          }
          if (extraPush > 0.0) {
            final double pushScale = 1.0 + (extraPush > 4.0 ? 4.0 : extraPush);
            final double scaledBase = baseScale2 * pushScale;
            projectedPoints[outIndex] = centerX + rx * scaledBase;
            projectedPoints[outIndex + 1] = centerY + ry * scaledBase;
          } else {
            projectedPoints[outIndex] = screenX;
            projectedPoints[outIndex + 1] = screenY;
          }
        } else if (touchMode == BlobTouchMode.attract) {
          double outX = screenX;
          double outY = screenY;
          if (hasPointers) {
            if (screenX >= touchMinX &&
                screenX <= touchMaxX &&
                screenY >= touchMinY &&
                screenY <= touchMaxY) {
              for (int t = 0; t < touchCount; t++) {
                final double tx = activeTouches[t * 2];
                final double ty = activeTouches[t * 2 + 1];
                final double dx = tx - outX;
                final double dy = ty - outY;
                final double distSq = dx * dx + dy * dy;
                if (distSq < effectiveTouchRadiusSq) {
                  final double influence =
                      1.0 - (distSq / effectiveTouchRadiusSq);
                  final double pull =
                      (dispersion * influence * influence * 0.65)
                          .clamp(0.0, 0.9);
                  outX += dx * pull;
                  outY += dy * pull;
                }
              }
            }
          } else if (dispersion > 0.0) {
            final double contract = 1.0 / (1.0 + dispersion * 0.5);
            outX = centerX + (screenX - centerX) * contract;
            outY = centerY + (screenY - centerY) * contract;
          }
          projectedPoints[outIndex] = outX;
          projectedPoints[outIndex + 1] = outY;
        } else {
          double outX = screenX;
          double outY = screenY;
          if (hasPointers) {
            if (screenX >= touchMinX &&
                screenX <= touchMaxX &&
                screenY >= touchMinY &&
                screenY <= touchMaxY) {
              for (int t = 0; t < touchCount; t++) {
                final double tx = activeTouches[t * 2];
                final double ty = activeTouches[t * 2 + 1];
                final double dx = outX - tx;
                final double dy = outY - ty;
                final double distSq = dx * dx + dy * dy;
                if (distSq < effectiveTouchRadiusSq) {
                  final double influence =
                      1.0 - (distSq / effectiveTouchRadiusSq);
                  final double angle = dispersion * influence * influence * 2.2;
                  final double c = cos(angle);
                  final double s = sin(angle);
                  outX = tx + (dx * c - dy * s);
                  outY = ty + (dx * s + dy * c);
                }
              }
            }
          } else if (dispersion > 0.0) {
            final double dx = screenX - centerX;
            final double dy = screenY - centerY;
            final double angle = dispersion * 1.5;
            final double c = cos(angle);
            final double s = sin(angle);
            outX = centerX + (dx * c - dy * s);
            outY = centerY + (dx * s + dy * c);
          }
          projectedPoints[outIndex] = outX;
          projectedPoints[outIndex + 1] = outY;
        }
      }
    }
  }

  /// Performs an O(N) Depth Binning / Bucket Sort on 2D projected particles
  /// based on their depth (rz) values, ordering them from farthest to nearest
  /// (Painter's Algorithm order) with zero heap allocations.
  ///
  /// [sourcePoints]: Input 2D coordinates `[x0, y0, x1, y1, ...]`.
  /// [depths]: Input depth values `[z0, z1, ...]` where larger rz is farther from camera.
  /// [sortedPoints]: Output 2D coordinates sorted from back to front.
  /// [scratchBinCounts], [scratchBinOffsets], [scratchParticleBins]: Optional pre-allocated
  /// typed buffers to guarantee zero per-frame garbage collection.
  static void sortParticlesByDepth({
    required int count,
    required Float32List sourcePoints,
    required Float32List depths,
    required Float32List sortedPoints,
    Int32List? scratchBinCounts,
    Int32List? scratchBinOffsets,
    Uint8List? scratchParticleBins,
    int numBins = 64,
  }) {
    if (count <= 1) {
      if (count == 1 && !identical(sourcePoints, sortedPoints)) {
        sortedPoints[0] = sourcePoints[0];
        sortedPoints[1] = sourcePoints[1];
      }
      return;
    }

    double minZ = depths[0];
    double maxZ = depths[0];
    for (int i = 1; i < count; i++) {
      final double z = depths[i];
      if (z < minZ) minZ = z;
      if (z > maxZ) maxZ = z;
    }

    if (maxZ.isNaN ||
        minZ.isNaN ||
        maxZ.isInfinite ||
        minZ.isInfinite ||
        maxZ - minZ < 1e-6) {
      if (!identical(sourcePoints, sortedPoints)) {
        sortedPoints.setRange(0, count * 2, sourcePoints);
      }
      return;
    }

    final Int32List binCounts = scratchBinCounts ?? Int32List(numBins);
    final Int32List binOffsets = scratchBinOffsets ?? Int32List(numBins);
    final Uint8List particleBins = scratchParticleBins ?? Uint8List(count);

    binCounts.fillRange(0, numBins, 0);
    final double invRange = numBins / (maxZ - minZ);

    for (int i = 0; i < count; i++) {
      final double z = depths[i];
      int bin = ((maxZ - z) * invRange).toInt();
      if (bin < 0) {
        bin = 0;
      } else if (bin >= numBins) {
        bin = numBins - 1;
      }
      particleBins[i] = bin;
      binCounts[bin]++;
    }

    binOffsets[0] = 0;
    for (int b = 1; b < numBins; b++) {
      binOffsets[b] = binOffsets[b - 1] + binCounts[b - 1];
    }

    for (int i = 0; i < count; i++) {
      final int bin = particleBins[i];
      final int destIndex = binOffsets[bin]++;
      final int srcPos = i * 2;
      final int dstPos = destIndex * 2;
      sortedPoints[dstPos] = sourcePoints[srcPos];
      sortedPoints[dstPos + 1] = sourcePoints[srcPos + 1];
    }
  }
}

/// Sound-reactive deformation for one frame, decoded from a
/// [BlobAudioLayout] buffer.
///
/// Each band owns a spatial scale, the way a vibrating membrane responds:
/// bass swells the body in broad, slowly drifting lobes, mids raise medium
/// ripples and highs a fine, fast shimmer. Beat pulses travel as a ring
/// from the point facing the camera across the body, like a drop on water.
/// Everything is evaluated in object space, so it turns with the blob.
class _AudioField {
  _AudioField(Float32List a, double m00, double m02, double m10, double m11,
      double m12, double m20, double m21, double m22)
      : bass = a[BlobAudioLayout.bass] * 0.12,
        mid = a[BlobAudioLayout.mid] * 0.09,
        treble = a[BlobAudioLayout.treble] * 0.05,
        _t = a[BlobAudioLayout.clock] {
    for (int k = 0; k < BlobAudioLayout.maxPulses; k++) {
      final int o = BlobAudioLayout.pulses + k * BlobAudioLayout.pulseStride;
      final double age = a[o];
      final double strength = a[o + 1];
      if (strength <= 0.0 || age >= BlobAudioLayout.pulseLifetime) continue;
      // Soft 40 ms attack, then the ring fades as it spreads.
      final double amp = strength *
          0.11 *
          exp(-age * 2.2) *
          (age < attack ? age / attack : 1.0);
      if (amp < 1e-4) continue;
      // View-space origin (towards the camera is -z) into object space: Rᵀv.
      final double vx = a[o + 2], vy = a[o + 3];
      final double inv = 1.0 / sqrt(vx * vx + vy * vy + 1.0);
      final double x = vx * inv, y = vy * inv, z = -inv;
      final int n = pulseCount++;
      ox[n] = m00 * x + m10 * y + m20 * z;
      oy[n] = m11 * y + m21 * z;
      oz[n] = m02 * x + m12 * y + m22 * z;
      front[n] = 0.12 + age * waveSpeed;
      _amp[n] = amp;
    }
  }

  static const double attack = 0.04;

  /// Angular speed of a beat ring (radians per second): it reaches the
  /// silhouette in about half a second.
  static const double waveSpeed = 2.6;

  /// Angular half-width of a beat ring.
  static const double ringWidth = 0.3;

  final double bass;
  final double mid;
  final double treble;
  final double _t;
  int pulseCount = 0;
  final Float64List ox = Float64List(BlobAudioLayout.maxPulses);
  final Float64List oy = Float64List(BlobAudioLayout.maxPulses);
  final Float64List oz = Float64List(BlobAudioLayout.maxPulses);
  final Float64List front = Float64List(BlobAudioLayout.maxPulses);
  final Float64List _amp = Float64List(BlobAudioLayout.maxPulses);

  double bands(double x, double y, double z) {
    final double t = _t;
    double d = 0.0;
    if (bass > 0.0) {
      // Mostly a swell, with a broad bulge drifting around the body.
      final double lobe =
          0.6 * sin(1.7 * x + 0.9 * t) + 0.4 * cos(1.9 * y + 1.2 * z - 0.7 * t);
      d += bass * (0.55 + 0.45 * lobe);
    }
    if (mid > 0.0) {
      d += mid * sin(3.3 * x + 2.0 * z + 1.7 * t) * cos(2.9 * y - 1.3 * t);
    }
    if (treble > 0.0) {
      d += treble *
          sin(9.0 * x + 4.3 * t) *
          sin(8.0 * y - 3.7 * t) *
          sin(9.5 * z + 5.1 * t);
    }
    return d;
  }

  /// Ricker ("Mexican hat") profile: a crest with a shallow trough on
  /// either side, which reads as a ripple instead of a bump.
  double ring(double angle, double front, double amp) {
    final double s = (angle - front) / ringWidth;
    if (s > 3.0 || s < -3.0) return 0.0;
    final double s2 = s * s;
    return amp * (1.0 - 2.0 * s2) * exp(-s2);
  }

  /// Radial offset for a point on the unit sphere or normalized 3D topology.
  double sphere(double x, double y, double z) {
    final double lenSq = x * x + y * y + z * z;
    final double invLen = lenSq > 1e-8 ? 1.0 / sqrt(lenSq) : 0.0;
    final double nx = x * invLen;
    final double ny = y * invLen;
    final double nz = z * invLen;
    double d = bands(nx, ny, nz);
    for (int k = 0; k < pulseCount; k++) {
      double c = nx * ox[k] + ny * oy[k] + nz * oz[k];
      if (c > 1.0) c = 1.0;
      if (c < -1.0) c = -1.0;
      d += ring(acos(c), front[k], _amp[k]);
    }
    return d;
  }

  /// Height offset for the wave carpet at grid position ([u], [v]); beat
  /// rings spread from the carpet's centre.
  double carpet(double u, double v) {
    double d = bands(u, v, 0.0);
    if (pulseCount > 0) {
      final double angle = sqrt(u * u + v * v) * 1.3;
      for (int k = 0; k < pulseCount; k++) {
        d += ring(angle, front[k], _amp[k]);
      }
    }
    return d;
  }
}
