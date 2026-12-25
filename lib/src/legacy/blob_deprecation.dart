import 'package:flutter/foundation.dart';

import '../blob_noise_type.dart';

/// Debug-mode warnings for the per-property API that blob_flutter 1.5 removes.
///
/// The `@Deprecated` annotations already show up in the IDE; these warnings
/// also reach developers who never look at analyzer output. Each deprecated
/// call site is reported once per run through [debugPrint], with the
/// replacement written out using the values that were passed. Nothing runs in
/// profile or release builds.
class BlobDeprecation {
  BlobDeprecation._();

  /// Whether warnings are printed. See `BlobFlutter.debugDeprecationWarnings`.
  static bool enabled = true;

  static final Set<String> _reported = <String>{};
  static int _silentDepth = 0;

  /// Runs [body] without warnings: the package's own calls into the legacy
  /// API (forwarding deprecated widget parameters, for example) are not the
  /// developer's.
  static T silently<T>(T Function() body) {
    _silentDepth++;
    try {
      return body();
    } finally {
      _silentDepth--;
    }
  }

  /// Forgets which warnings were printed, so they print again.
  @visibleForTesting
  static void debugReset() => _reported.clear();

  /// Receives the warnings instead of [debugPrint] when set.
  @visibleForTesting
  static void Function(String message)? debugLog;

  /// Reports the deprecated constructor parameters of [owner] (`BlobFlutter`
  /// or `BlobController`) that are not null in [parameters].
  static void parameters(
    String owner,
    Map<String, Object?> parameters, {
    required bool hasStyle,
  }) {
    assert(() {
      final used = <String, Object?>{
        for (final e in parameters.entries)
          if (e.value != null) e.key: e.value,
      };
      if (used.isEmpty) return true;
      _report('$owner(${used.keys.join(',')})', () {
        final buffer = StringBuffer()
          ..writeln('blob_flutter: $owner(${used.keys.join(', ')}) uses '
              'deprecated parameters that will be removed in blob_flutter '
              '1.5.')
          ..writeln(hasStyle
              ? 'They override the matching values of the `style:` you also '
                  'pass. Move them into that style:'
              : 'Move them into `style:`:')
          ..writeln('  $owner(')
          ..writeln('    style: BlobStyle(');
        for (final group in _groups.entries) {
          final fields = _fieldsFor(group.key, used);
          if (fields.isEmpty) continue;
          buffer.writeln('      ${group.key}: ${group.value}('
              '${fields.entries.map((f) => '${f.key}: ${f.value}').join(', ')}'
              '),');
        }
        buffer
          ..writeln('    ),')
          ..write('  )');
        return buffer.toString();
      });
      return true;
    }());
  }

  /// Reports a call to the deprecated `BlobController` method [name].
  static void method(String name) {
    assert(() {
      _report('BlobController.$name', () {
        final String use = switch (name) {
          'setScale' => 'controller.zoomTo(value);',
          'setScaleLimits' => 'controller.interaction = controller.interaction'
              '.copyWith(minScale: min, maxScale: max);',
          'setRotation' => 'controller.shape = controller.shape'
              '.copyWith(initialRotation: BlobRotation(x: x, y: y));',
          'setMaxWebParticles' => 'controller.performance = '
              'controller.performance.copyWith('
              'web: BlobPerformanceOverride(maxParticles: value));',
          _ => () {
              final entry = _legacy[_parameterOf(name)];
              if (entry == null) {
                return 'controller.style = ...;';
              }
              final (group, field, value) = entry;
              return 'controller.$group = controller.$group'
                  '.copyWith($field: $value);';
            }(),
        };
        return 'blob_flutter: BlobController.$name() is deprecated and will '
            'be removed in blob_flutter 1.5.\n'
            'Use instead: $use';
      });
      return true;
    }());
  }

  /// Reports a read of the deprecated `BlobFlutter` getter [name].
  static void getter(String name) {
    assert(() {
      _report('BlobFlutter.$name', () {
        final String replacement = switch (name) {
          'autoPauseOffscreen' ||
          'autoPauseOnAppBackground' ||
          'autoPauseOnRouteChange' =>
            'widget.playback.pauseWhen',
          'autoPlay' => 'widget.playback.autoPlay',
          'maxWebParticles' =>
            'widget.effectiveStyle.performance.web?.maxParticles',
          'interactive' =>
            'widget.effectiveStyle.interaction.gestures.isNotEmpty',
          'hitTestBehavior' =>
            'widget.effectiveStyle.interaction.hitTestBehavior',
          _ => () {
              final entry = _legacy[name];
              if (entry == null) return 'widget.effectiveStyle';
              final (group, field, _) = entry;
              return 'widget.effectiveStyle.$group.$field';
            }(),
        };
        return 'blob_flutter: the BlobFlutter.$name getter is deprecated and '
            'will be removed in blob_flutter 1.5.\n'
            'Read instead: $replacement';
      });
      return true;
    }());
  }

  static void _report(String key, String Function() message) {
    if (!enabled || _silentDepth > 0 || !_reported.add(key)) return;
    final formatted = message();
    final log = debugLog;
    if (log != null) {
      log(formatted);
    } else {
      debugPrint(formatted);
    }
  }

  static const Map<String, String> _groups = {
    'shape': 'BlobShape',
    'motion': 'BlobMotion',
    'colors': 'BlobColors',
    'interaction': 'BlobInteraction',
    'performance': 'BlobPerformance',
  };

  /// Legacy name -> (style group, field, placeholder value).
  static const Map<String, (String, String, String)> _legacy = {
    'particleCount': ('shape', 'particleCount', 'value'),
    'radius': ('shape', 'size', 'BlobSize.fixed(value)'),
    'pointSize': ('shape', 'particleSize', 'value'),
    'autoFit': ('shape', 'size', 'BlobSize.fit()'),
    'radiusFactor': ('shape', 'size', 'BlobSize.fit(factor: value)'),
    'noiseType': ('shape', 'noise', 'BlobNoise.vortex'),
    'customNoise': ('shape', 'noise', 'BlobNoise.custom(yourFunction)'),
    'noiseFrequency': ('shape', 'noiseFrequency', 'value'),
    'enableDepthCueing': ('shape', 'depthCueing', '0.4 /* 0 turns it off */'),
    'depthCueingFactor': ('shape', 'depthCueing', 'value'),
    'viewDistance': ('shape', 'cameraDistance', 'value'),
    'alignment': ('shape', 'alignment', 'value'),
    'centerOffset': ('shape', 'offset', 'value'),
    'rotationX': ('shape', 'initialRotation', 'BlobRotation(x: value)'),
    'rotationY': ('shape', 'initialRotation', 'BlobRotation(y: value)'),
    'speed': ('motion', 'speed', 'value'),
    'blobiness': ('motion', 'intensity', 'value'),
    'autoRotationSpeed': ('motion', 'spin', 'value'),
    'dampingFactor': ('motion', 'inertia', 'value'),
    'gradient': ('colors', 'gradient', 'value'),
    'isColorAnimated': ('colors', 'flow', '1.0 /* 0 turns it off */'),
    'colorAnimationSpeed': ('colors', 'flow', 'value'),
    'waveIntensity': ('colors', 'shimmer', 'value'),
    'blendMode': ('colors', 'blendMode', 'value'),
    'isRainbowMode': ('colors', 'isRainbow', 'value'),
    'pinchToScale': ('interaction', 'gestures', '{BlobGesture.zoom}'),
    'dragRotation': ('interaction', 'gestures', '{BlobGesture.rotate}'),
    'hover': ('interaction', 'gestures', '{BlobGesture.hover}'),
    'hoverRotation': ('interaction', 'gestures', '{BlobGesture.tilt}'),
    'tapScaleFactor': ('interaction', 'sensitivity', 'value'),
    'touchRadiusFactor': ('interaction', 'hoverRadius', 'value'),
    'minScale': ('interaction', 'minScale', 'value'),
    'maxScale': ('interaction', 'maxScale', 'value'),
    'interactive': (
      'interaction',
      'gestures',
      '{} /* or BlobInteraction.none */'
    ),
    'hitTestBehavior': ('interaction', 'hitTestBehavior', 'value'),
    'maxFps': ('performance', 'maxFrameRate', 'value'),
    'isComplex': ('performance', 'temporalInterleaving', 'value'),
    'enableDepthSort': ('performance', 'allowDepthCueing', 'value'),
    'webTemporalInterleaving': (
      'performance',
      'web',
      'BlobPerformanceOverride(temporalInterleaving: value)'
    ),
    'maxWebParticles': (
      'performance',
      'web',
      'BlobPerformanceOverride(maxParticles: value)'
    ),
  };

  /// `setSpeed` -> `speed`, `setIsHoverEnabled` -> `hover`.
  static String _parameterOf(String method) => switch (method) {
        'setIsHoverEnabled' => 'hover',
        _ => method[3].toLowerCase() + method.substring(4),
      };

  /// The style fields of [group] that replace the [used] legacy parameters.
  static Map<String, String> _fieldsFor(
      String group, Map<String, Object?> used) {
    final fields = <String, String>{};
    for (final e in _legacy.entries) {
      if (e.value.$1 != group || !used.containsKey(e.key)) continue;
      fields[e.value.$2] = _valueFor(e.value.$2, used) ?? _format(used[e.key]);
    }
    return fields;
  }

  /// Values that combine several legacy parameters into one field.
  static String? _valueFor(String field, Map<String, Object?> used) {
    switch (field) {
      case 'noise':
        if (used['customNoise'] != null) {
          return 'BlobNoise.custom(yourFunction)';
        }
        final type = used['noiseType'];
        return type is BlobNoiseType ? 'BlobNoise.${type.name}' : null;
      case 'flow':
        if (used['isColorAnimated'] == false) return '0';
        return _format(used['colorAnimationSpeed'] ?? 1.0);
      case 'depthCueing':
        if (used['enableDepthCueing'] == false) return '0';
        return _format(used['depthCueingFactor'] ?? 0.4);
      case 'gestures':
        if (used['interactive'] == false) return '{}';
        final list = <String>[
          if (used['dragRotation'] == true) 'BlobGesture.rotate',
          if (used['pinchToScale'] == true) 'BlobGesture.zoom',
          if (used['hover'] == true) 'BlobGesture.hover',
          if (used['hoverRotation'] == true) 'BlobGesture.tilt',
        ];
        return '{${list.join(', ')}}';
      case 'web':
        if (used['maxWebParticles'] != null) {
          return 'BlobPerformanceOverride(maxParticles: ${_format(used['maxWebParticles'])})';
        }
        return null;
    }
    return null;
  }

  static String _format(Object? value) =>
      value is num || value is bool ? '$value' : '…';
}
