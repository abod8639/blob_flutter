/// Defines the procedural 3D noise deformation algorithm used to morph the particle sphere.
enum BlobNoiseType {
  /// Classic harmonic sine-cosine wave superposition.
  /// Produces smooth, fluid, organic liquid blob motion.
  harmonic,

  /// Sharp ridges, peaks, and spiky tentacles.
  /// Produces an urchin, virus, or crystalline spiky surface.
  spiky,

  /// Fractal Brownian Motion (fBm / multi-octave noise).
  /// Produces complex, turbulent cloud/terrain surface details.
  fractal,

  /// Worley/Cellular pseudo-noise.
  /// Produces segmented, biological cell, bubble, or faceted clusters.
  cellular,

  /// Twisting vortex/tornado deformation along the Y-axis.
  /// Produces a swirling galaxy/cyclone deformation.
  vortex,

  /// Symmetrical harmonic standing waves derived from spherical coordinates.
  /// Produces acoustic cymatics and quantum orbital symmetric geometries.
  sphericalHarmonics,

  /// Ultra-smooth 3D simplex noise with uniform omni-directional deformation.
  /// Produces natural flowing liquid with zero directional axis artifacts.
  simplex,

  /// Flat full square carpet/net with multi-directional undulating wave heights.
  /// Produces a floating planar square water/grid mesh rippling like a wave carpet.
  wave,

  /// User-defined procedural noise algorithm.
  ///
  /// Evaluates custom displacement using a provided `BlobCustomNoiseFunction`,
  /// giving full freedom to define custom mathematical 3D deformations.
  custom,

  /// Faceted crystalline ridges built from three inexpensive harmonic waves.
  crystalline,

  /// Soft, layered cloud-like surface built from a small harmonic stack.
  nebula,
}
