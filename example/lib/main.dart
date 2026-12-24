import 'dart:async';
import 'dart:math' as math;

import 'package:blob_flutter/blob_flutter.dart';
import 'package:material_ui/material_ui.dart';

void main() => runApp(const BlobExampleApp());

class BlobExampleApp extends StatelessWidget {
  const BlobExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Blob Flutter Example',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        scaffoldBackgroundColor: const Color(0xFF0A0E17),
      ),
      home: const BlobShowcasePage(),
    );
  }
}

class BlobShowcasePage extends StatefulWidget {
  const BlobShowcasePage({super.key});

  @override
  State<BlobShowcasePage> createState() => _BlobShowcasePageState();
}

class _BlobShowcasePageState extends State<BlobShowcasePage> {
  late final BlobController _controller;
  final BlobAudioSmoother _audioSmoother = BlobAudioSmoother();

  String _selectedMode = 'neon';
  BlobTopology _topology = BlobTopology.sphere;
  bool _simulatingVoice = false;
  Timer? _voiceTimer;
  double _voicePhase = 0.0;

  @override
  void initState() {
    super.initState();
    _controller = BlobController(
      
      style: BlobStyle.neon.copyWith(
        interaction: BlobInteraction.full,
      ),
    );
  }

  @override
  void dispose() {
    _voiceTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _selectPreset(String id, BlobStyle style) {
    setState(() {
      _selectedMode = id;
      _topology = style.shape.topology;
    });
    _controller.animateTo(
      style.copyWith(interaction: BlobInteraction.full),
    );
  }

  void _selectTopology(BlobTopology topology) {
    setState(() => _topology = topology);
    _controller.shape = _controller.shape.copyWith(topology: topology);
  }

  void _toggleVoiceSimulation() {
    setState(() => _simulatingVoice = !_simulatingVoice);
    _voiceTimer?.cancel();
    if (_simulatingVoice) {
      _voiceTimer = Timer.periodic(const Duration(milliseconds: 30), (_) {
        if (!mounted) return;
        _voicePhase += 0.16;
        final double amp = (0.5 + 0.5 * math.sin(_voicePhase)) *
            (0.6 + 0.4 * math.cos(_voicePhase * 0.37));
        _audioSmoother.feedAmplitude(_controller, amp);
      });
    } else {
      _audioSmoother.reset();
      _controller.clearAudio();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Blob Flutter 3D'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          ValueListenableBuilder<BlobStats>(
            valueListenable: _controller.stats,
            builder: (context, stats, _) {
              if (stats.fps <= 0) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(right: 16.0),
                child: Center(
                  child: Text(
                    '${stats.fps.toStringAsFixed(0)} FPS',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xAAFFFFFF),
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: BlobFlutter.controlled(controller: _controller),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Drag to rotate • Pinch to scale • Tap to disperse',
                      style: TextStyle(fontSize: 12, color: Color(0x99FFFFFF)),
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final topo in BlobTopology.values)
                            Padding(
                              padding: const EdgeInsets.only(right: 8.0),
                              child: ChoiceChip(
                                label: Text(topo.name),
                                selected: _topology == topo,
                                onSelected: (_) => _selectTopology(topo),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _PresetChip(
                            label: 'Neon',
                            selected: _selectedMode == 'neon',
                            onTap: () => _selectPreset('neon', BlobStyle.neon),
                          ),
                          _PresetChip(
                            label: 'Ocean',
                            selected: _selectedMode == 'ocean',
                            onTap: () => _selectPreset('ocean', BlobStyle.ocean),
                          ),
                          _PresetChip(
                            label: 'Calm',
                            selected: _selectedMode == 'calm',
                            onTap: () => _selectPreset('calm', BlobStyle.calm),
                          ),
                          _PresetChip(
                            label: 'AI Idle', 
                            selected: _selectedMode == 'ai_idle',
                            onTap: () => _selectPreset(
                              'ai_idle',
                              BlobStyle.fromAssistantState(
                                  BlobAssistantState.idle),
                            ),
                          ),
                          _PresetChip(
                            label: 'AI Listen',
                            selected: _selectedMode == 'ai_listen',
                            onTap: () => _selectPreset(
                              'ai_listen',
                              BlobStyle.fromAssistantState(
                                  BlobAssistantState.listening),
                            ),
                          ),
                          _PresetChip(
                            label: 'AI Think',
                            selected: _selectedMode == 'ai_think',
                            onTap: () => _selectPreset(
                              'ai_think',
                              BlobStyle.fromAssistantState(
                                  BlobAssistantState.thinking),
                            ),
                          ),
                          _PresetChip(
                            label: 'AI Speak',
                            selected: _selectedMode == 'ai_speak',
                            onTap: () => _selectPreset(
                              'ai_speak',
                              BlobStyle.fromAssistantState(
                                  BlobAssistantState.speaking),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        FilledButton.tonalIcon(
                          onPressed: _toggleVoiceSimulation,
                          icon: Icon(
                            _simulatingVoice ? Icons.mic_off : Icons.mic,
                          ),
                          label: Text(
                            _simulatingVoice ? 'Stop Voice' : 'Simulate Voice',
                          ),
                        ),
                        const SizedBox(width: 12),
                        OutlinedButton.icon(
                          onPressed: () => _controller.audioPulse(1.4),
                          icon: const Icon(Icons.graphic_eq),
                          label: const Text('Pulse'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
      ),
    );
  }
}
