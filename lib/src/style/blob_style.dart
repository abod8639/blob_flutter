import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'blob_colors.dart';
import 'blob_interaction.dart';
import 'blob_motion.dart';
import 'blob_performance.dart';
import 'blob_shape.dart';

export 'blob_colors.dart';
export 'blob_interaction.dart';
export 'blob_motion.dart';
export 'blob_performance.dart';
export 'blob_shape.dart';

T _pick<T>(T a, T b, double t) => t < 0.5 ? a : b;

/// Semantic operational states for AI voice assistants and conversational UIs.
enum BlobAssistantState {
  /// Waiting calmly in standby mode.
  idle,

  /// Actively listening to user speech or microphone input.
  listening,

  /// Processing or reasoning before responding.
  thinking,

  /// Actively speaking or outputting synthesized audio.
  speaking,

  /// Error or interrupted state requiring user attention.
  error,
}

/// Complete visual, interactive, and performance style description for [BlobFlutter].
///
/// Encapsulates geometry ([shape]), dynamics ([motion]), shader colors ([colors]),
/// gestures ([interaction]), and fidelity ([performance]).
///
/// Every component is immutable, `const`-friendly, comparable with `==`, and supports
/// `copyWith` and `lerp` for smooth runtime transitions with `BlobController.animateTo`.
@immutable
class BlobStyle with Diagnosticable {
  /// Geometry: particle count, size, noise algorithm, perspective depth, and placement.
  final BlobShape shape;

  /// Animation: speed, deformation intensity, spin, and drag inertia.
  final BlobMotion motion;

  /// Gradient, color flow, shimmer, rainbow mode, and canvas blending.
  final BlobColors colors;

  /// Which gestures the blob reacts to, sensitivity, and zoom bounds.
  final BlobInteraction interaction;

  /// Frame-rate and fidelity trade-offs.
  final BlobPerformance performance;

  /// Creates a style. Every group defaults to its library defaults.
  const BlobStyle({
    this.shape = const BlobShape(),
    this.motion = const BlobMotion(),
    this.colors = const BlobColors(),
    this.interaction = BlobInteraction.touch,
    this.performance = BlobPerformance.balanced,
  });

  // ── Presets ─────────────────────────────────────────────────────────────────

  /// Glowing cyan-to-magenta particles with additive blending.
  static const BlobStyle neon = BlobStyle(
    shape: BlobShape(
      particleSize: 1.6,
      noise: BlobNoise.simplex,
    ),
    colors: BlobColors(
      gradient: LinearGradient(
        colors: [Color(0xFF00F5D4), Color(0xFFFF00E5)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      shimmer: 1.5,
      blendMode: BlendMode.plus,
    ),
  );

  /// Rolling ocean surface in blues and mint.
  static const BlobStyle ocean = BlobStyle(
    shape: BlobShape(noise: BlobNoise.wave),
    motion: BlobMotion(speed: 0.8),
    colors: BlobColors(
      gradient: LinearGradient(
        colors: [Color(0xFF023E8A), Color(0xFF00B4D8), Color(0xFF06D6A0)],
      ),
    ),
  );

  /// Slow, gentle, and battery-friendly; suited to decorative backgrounds.
  static const BlobStyle calm = BlobStyle(
    shape: BlobShape(
      particleCount: 2500,
    ),
    motion: BlobMotion(speed: 0.6, intensity: 0.6, spin: 0.2),
    colors: BlobColors(
      gradient: LinearGradient(colors: [Color(0xFF7B2CBF), Color(0xFF4ECDC4)]),
      flow: 0.5,
    ),
    performance: BlobPerformance(maxFrameRate: 30, maxFps: 30),
  );

  // ── AI Voice Assistant Presets ──────────────────────────────────────────────

  /// Calm standby orb suited to an idle AI voice assistant.
  static const BlobStyle aiIdle = BlobStyle(
    shape: BlobShape(
      particleCount: 4000,
      particleSize: 1.7,
      topology: BlobTopology.sphere,
      noise: BlobNoise.harmonic,
      noiseFrequency: 0.9,
      depthCueing: 0.5,
    ),
    motion: BlobMotion(speed: 0.45, intensity: 0.45, spin: 0.25),
    colors: BlobColors(
      gradient: LinearGradient(
        colors: [Color(0xFF3A86FF), Color(0xFF4361EE), Color(0xFF7209B7)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      flow: 0.6,
      shimmer: 0.7,
      blendMode: BlendMode.plus,
    ),
  );

  /// Luminous, responsive 3D orb suited to an AI assistant listening for voice input.
  static const BlobStyle aiListening = BlobStyle(
    shape: BlobShape(
      particleCount: 5500,
      particleSize: 1.7,
      topology: BlobTopology.sphere,
      noise: BlobNoise.simplex,
      noiseFrequency: 1.25,
      depthCueing: 0.55,
    ),
    motion: BlobMotion(speed: 1.0, intensity: 0.6, spin: 0.65),
    colors: BlobColors(
      gradient: LinearGradient(
        colors: [Color(0xFF00F5D4), Color(0xFF00BBF9), Color(0xFF3A86FF)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      flow: 1.3,
      shimmer: 1.2,
      blendMode: BlendMode.plus,
    ),
  );

  /// Swirling luminous vortex orb suited to an AI assistant processing or thinking.
  static const BlobStyle aiThinking = BlobStyle(
    shape: BlobShape(
      particleCount: 5500,
      particleSize: 1.7,
      topology: BlobTopology.sphere,
      noise: BlobNoise.vortex,
      noiseFrequency: 1.15,
      depthCueing: 0.55,
      initialRotation: BlobRotation(x: 0.35, y: 0.0),
    ),
    motion: BlobMotion(speed: 1.5, intensity: 0.65, spin: 1.5),
    colors: BlobColors(
      gradient: LinearGradient(
        colors: [Color(0xFF9B5DE5), Color(0xFF00BBF9), Color(0xFF00F5D4)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      flow: 1.8,
      shimmer: 1.4,
      blendMode: BlendMode.plus,
    ),
  );

  /// Energetic audio-ready orb suited to an AI assistant speaking.
  static const BlobStyle aiSpeaking = BlobStyle(
    shape: BlobShape(
      particleCount: 5500,
      particleSize: 1.85,
      topology: BlobTopology.sphere,
      noise: BlobNoise.harmonic,
      noiseFrequency: 1.2,
      depthCueing: 0.55,
    ),
    motion: BlobMotion(speed: 1.15, intensity: 0.8, spin: 0.5),
    colors: BlobColors(
      gradient: LinearGradient(
        colors: [Color(0xFF00F5D4), Color(0xFF4CC9F0), Color(0xFFF72585)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      flow: 1.5,
      shimmer: 1.4,
      blendMode: BlendMode.plus,
    ),
  );

  /// High-contrast alert sphere suited to an AI assistant error state.
  static const BlobStyle aiError = BlobStyle(
    shape: BlobShape(
      particleCount: 4000,
      particleSize: 2.0,
      topology: BlobTopology.sphere,
      noise: BlobNoise.spiky,
    ),
    motion: BlobMotion(speed: 0.8, intensity: 1.1, spin: 0.3),
    colors: BlobColors(
      gradient: LinearGradient(
        colors: [Color(0xFFFF4D6D), Color(0xFFFF8FA3)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      flow: 1.0,
      shimmer: 1.0,
      blendMode: BlendMode.plus,
    ),
  );

  /// Returns the preset style matching the given AI assistant [state].
  static BlobStyle fromAssistantState(BlobAssistantState state) =>
      switch (state) {
        BlobAssistantState.idle => aiIdle,
        BlobAssistantState.listening => aiListening,
        BlobAssistantState.thinking => aiThinking,
        BlobAssistantState.speaking => aiSpeaking,
        BlobAssistantState.error => aiError,
      };

  /// Creates a copy with the given groups replaced.
  BlobStyle copyWith({
    BlobShape? shape,
    BlobMotion? motion,
    BlobColors? colors,
    BlobInteraction? interaction,
    BlobPerformance? performance,
  }) {
    return BlobStyle(
      shape: shape ?? this.shape,
      motion: motion ?? this.motion,
      colors: colors ?? this.colors,
      interaction: interaction ?? this.interaction,
      performance: performance ?? this.performance,
    );
  }

  /// Interpolates between two styles.
  static BlobStyle lerp(BlobStyle a, BlobStyle b, double t) {
    if (identical(a, b) || t == 0.0) return a;
    if (t == 1.0) return b;
    return BlobStyle(
      shape: BlobShape.lerp(a.shape, b.shape, t),
      motion: BlobMotion.lerp(a.motion, b.motion, t),
      colors: BlobColors.lerp(a.colors, b.colors, t),
      interaction: BlobInteraction.lerp(a.interaction, b.interaction, t),
      performance: _pick(a.performance, b.performance, t),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BlobStyle &&
          other.shape == shape &&
          other.motion == motion &&
          other.colors == colors &&
          other.interaction == interaction &&
          other.performance == performance;

  @override
  int get hashCode =>
      Object.hash(shape, motion, colors, interaction, performance);

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<BlobShape>('shape', shape))
      ..add(DiagnosticsProperty<BlobMotion>('motion', motion))
      ..add(DiagnosticsProperty<BlobColors>('colors', colors))
      ..add(DiagnosticsProperty<BlobInteraction>('interaction', interaction))
      ..add(DiagnosticsProperty<BlobPerformance>('performance', performance));
  }
}
