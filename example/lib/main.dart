import 'package:blob_flutter/blob_flutter.dart';
import 'package:flutter/material.dart';

final RouteObserver<ModalRoute<void>> blobRouteObserver =
    RouteObserver<ModalRoute<void>>();

void main() => runApp(const BlobExampleApp());

class BlobExampleApp extends StatelessWidget {
  const BlobExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Blob Flutter Demo',
      debugShowCheckedModeBanner: false,
      navigatorObservers: [blobRouteObserver],
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        scaffoldBackgroundColor: const Color(0xFF0A0E17),
      ),
      home: const BlobShowcasePage(),
    );
  }
}
//*   ___________________________________________
//*  /                                           \
//* |    ✨ THANK YOU FOR USING blob_flutter ✨   |
//* |                                             |
//* |   If this library helped you build          |
//* |   something amazing, please consider        |
//* |   giving it a star! It means a lot.         |
//* |                                             |
//* |        ⭐ [ star ]  particles_network       |
//*  \___________________________________________/
//*           !  !
//*           !  !
//*           L_ !

class BlobShowcasePage extends StatefulWidget {
  const BlobShowcasePage({super.key});

  @override
  State<BlobShowcasePage> createState() => _BlobShowcasePageState();
}

class _BlobShowcasePageState extends State<BlobShowcasePage> {
  late final BlobController _controller;

  static const List<List<Color>> _palettes = [
    [Color(0xFF00F5D4), Color(0xFF7B2CBF)], // Cyberpunk Cyan & Purple
    [Color(0xFFFF007F), Color(0xFFFFBE0B)], // Sunset Pink & Gold
    [Color(0xFF00B4D8), Color(0xFF06D6A0)], // Ocean Blue & Mint
    [Color(0xFFFF69B4), Color(0xFFFF0054)], // Fire Orange & Red
    [Color(0xFFFFD700), Color(0xFF8B00FF)], // Gold & Purple
    [Color(0xFF4ECDC4), Color(0xFF1A535C)], // Mint & Dark Teal
    [Color(0xFF8B00FF), Color(0xFF4ECDC4)], // Purple & Mint
  ];

  int _selectedPalette = 0;
  bool _isRainbow = false;
  bool _ecoMode = false;
  BlobNoise _selectedNoise = BlobNoise.harmonic;
  double _speed = 1.0;
  double _intensity = 1.0;
  bool _showSliders = false;

  @override
  void initState() {
    super.initState();
    _controller = BlobController(
      style: BlobStyle(
        shape: const BlobShape(
          size: BlobSize.fit(factor: 0.85),
          particleCount: 5000,
          particleSize: 2.0,
          noise: BlobNoise.harmonic,
          noiseFrequency: 1.0,
          depthCueing: 0.4,
        ),
        motion: const BlobMotion(
          speed: 1.0,
          intensity: 1.0,
          spin: 0.5,
          inertia: 0.92,
        ),
        colors: BlobColors.linear(_palettes[_selectedPalette]),
        interaction: BlobInteraction.full,
        performance: const BlobPerformance(
          allowDepthCueing: true,
          adaptive: true,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _selectPalette(int index) {
    setState(() {
      _selectedPalette = index;
      _isRainbow = false;
    });
    // Cross-fade to the new colors instead of switching instantly.
    _controller.animateTo(
      _controller.style.copyWith(colors: BlobColors.linear(_palettes[index])),
      duration: const Duration(milliseconds: 600),
    );
  }

  void _toggleEco() {
    setState(() => _ecoMode = !_ecoMode);
    _controller.performance =
        _ecoMode ? BlobPerformance.battery : BlobPerformance.balanced;
  }

  void _toggleRainbow() {
    setState(() => _isRainbow = !_isRainbow);
    _controller.colors = _isRainbow
        ? const BlobColors.rainbow()
        : BlobColors.linear(_palettes[_selectedPalette]);
  }

  void _selectNoise(BlobNoise noise) {
    setState(() => _selectedNoise = noise);
    _controller.shape = _controller.shape.copyWith(noise: noise);
  }

  void _updateSpeed(double value) {
    setState(() => _speed = value);
    _controller.motion = _controller.motion.copyWith(speed: value);
  }

  void _updateIntensity(double value) {
    setState(() => _intensity = value);
    _controller.motion = _controller.motion.copyWith(intensity: value);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [



          // ── 3D Particle Blob Canvas (Complete Declarative API Showcase) ────
          Positioned.fill(
            child: BlobFlutter(
              key: const ValueKey('blob_flutter_complete_showcase'),
            // controller: _controller,

              // // ── 1. Complete Visual & Behavioral Style Configuration ─────────
              style: const BlobStyle(
              //   // Shape & 3D Geometry
                shape: BlobShape(
                  size: BlobSize.fit(factor: 0.85), // or BlobSize.fixed(150.0)
                  particleCount: 5000,
                  particleSize: 2.0,
                  noise: BlobNoise.harmonic, // or .simplex, .vortex, .cellular, .fractal, .spiky, .wave, .sphericalHarmonics, .custom(...)
                  noiseFrequency: 1.0,
                  depthCueing: 0.4,
                  cameraDistance: 2.0,
                  alignment: Alignment.center,
                  offset: Offset.zero,
                  initialRotation: BlobRotation(x: 0.0, y: 0.0),
                ),

                // Dynamics & Movement Physics
                motion: BlobMotion(
                  speed: 1.0,
                  intensity: 1.0,
                  spin: 0.5,
                  inertia: 0.92,
                ),

                // Shader Coloration & Blend Modes
                colors: BlobColors(
                  gradient: LinearGradient(
                    stops:[1.1,1.1] ,
                    tileMode:TileMode.clamp ,
                    transform: GradientRotation(0.1) ,
                    colors: [Color(0xFF00F5D4), Color(0xFFFF00E5)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  flow: 1.0,
                  shimmer: 1.0,
                  blendMode: BlendMode.srcOver, // or BlendMode.plus, BlendMode.screen
                ),

                // Touch, Gesture & Cursor Interactions
                interaction: BlobInteraction(
                  gestures: {
                    BlobGesture.rotate,
                    BlobGesture.zoom,
                    BlobGesture.hover,
                    BlobGesture.tilt,
                  },
                  sensitivity: 0.4,
                  hoverRadius: 0.3,
                  minScale: 0.1,
                  maxScale: 10.0,
                  hitTestBehavior: HitTestBehavior.translucent,
                ),

                // Performance & Platform Overrides
                performance: BlobPerformance(
                  maxFrameRate: 60,
                  temporalInterleaving: false,
                  allowDepthCueing: true,
                  adaptive: true,
                  web: BlobPerformanceOverride(
                    maxFrameRate: 60,
                    temporalInterleaving: true,
                    allowDepthCueing: true,
                    adaptive: true,
                  ),
                ),
              ),

              // ── 2. Playback Lifecycle & Automatic Pause Triggers ────────────
              playback: BlobPlayback(
                autoPlay: true,
                pauseWhen: const {
                  BlobPauseReason.offscreen,
                  BlobPauseReason.appInBackground,
                  BlobPauseReason.routeCovered,
                  BlobPauseReason.idle,
                },
                respectReducedMotion: true,
                routeObserver: blobRouteObserver,
              ),

              // ── 3. Accessibility & Semantics ────────────────────────────────
              semanticLabel: 'Interactive 3D particle blob',

              // ── 4. Telemetry & Performance Statistics ───────────────────────
              onStats: (BlobStats stats) {
                // Real-time telemetry: stats.fps, stats.averageComputeTime, stats.particleCount
              },

              // ── 5. Error Telemetry & Custom Fallback View ────────────────────
              onError: (BlobFlutterException error, StackTrace stackTrace) {
                debugPrint('Blob error telemetry: $error');
              },
              errorBuilder: (BuildContext context, BlobFlutterException error) {
                return BlobErrorView(error: error);
              },
            ),
          ),

          // ── Top Header ───────────────────────────────────────────────────────
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Blob Flutter 3D',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Drag to rotate • Tap to disperse particles',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.white.withValues(alpha: 0.6),
                      ),
                    ),
                    const SizedBox(height: 4),
                    ValueListenableBuilder<BlobStats>(
                      valueListenable: _controller.stats,
                      builder: (context, stats, _) => Text(
                        stats.particleCount == 0
                            ? ' '
                            : '${stats.fps.toStringAsFixed(0)} fps • '
                                '${(stats.averageComputeTime.inMicroseconds / 1000).toStringAsFixed(1)} ms • '
                                '${stats.particleCount} particles',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.white.withValues(alpha: 0.45),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // ── Bottom Controls Panel ────────────────────────────────────────────
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: _buildControlsPanel(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlsPanel() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF141923).withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.14),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 1. Noise Algorithm Selector
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: BlobNoise.values.map((noise) {
                final isSelected = noise == _selectedNoise;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(noise.type.name),
                    selected: isSelected,
                    onSelected: (_) => _selectNoise(noise),
                    selectedColor: const Color(0xFF00F5D4),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.normal,
                      color: isSelected ? Colors.black : Colors.white70,
                    ),
                    backgroundColor: const Color(0xFF1F2633),
                    side: BorderSide(
                      color: isSelected
                          ? const Color(0xFF00F5D4)
                          : Colors.white.withValues(alpha: 0.1),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),

          // 2. Color Palettes, Rainbow Mode, and Tune Toggle
          // Wrap keeps the chips on screen on narrow phones.
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 6,
            children: [
              ...List.generate(_palettes.length, (i) {
                final isSelected = !_isRainbow && _selectedPalette == i;
                return GestureDetector(
                  onTap: () => _selectPalette(i),
                  child: Container(
                    margin: const EdgeInsets.only(right: 8),
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(colors: _palettes[i]),
                      border: Border.all(
                        color: isSelected ? Colors.white : Colors.transparent,
                        width: 2.5,
                      ),
                    ),
                  ),
                );
              }),
              GestureDetector(
                onTap: _toggleRainbow,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: _isRainbow
                        ? Colors.purpleAccent
                        : const Color(0xFF1F2633),
                    border: Border.all(
                      color: _isRainbow ? Colors.white : Colors.white24,
                    ),
                  ),
                  child: const Text(
                    'Rainbow',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              GestureDetector(
                onTap: _toggleEco,
                child: Container(
                  margin: const EdgeInsets.only(left: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: _ecoMode
                        ? const Color(0xFF06D6A0)
                        : const Color(0xFF1F2633),
                    border: Border.all(
                      color: _ecoMode ? Colors.white : Colors.white24,
                    ),
                  ),
                  child: Text(
                    'Eco',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: _ecoMode ? Colors.black : Colors.white,
                    ),
                  ),
                ),
              ),
              IconButton(
                icon: Icon(
                  _showSliders ? Icons.tune : Icons.tune_outlined,
                  color:
                      _showSliders ? const Color(0xFF00F5D4) : Colors.white60,
                  size: 20,
                ),
                onPressed: () => setState(() => _showSliders = !_showSliders),
                tooltip: 'Adjust parameters',
              ),
            ],
          ),

          // 3. Expandable Sliders (Speed & Noise)
          if (_showSliders) ...[
            const SizedBox(height: 8),
            _buildSlider(
              label: 'Speed',
              value: _speed,
              min: 0.0,
              max: 3.0,
              display: '${_speed.toStringAsFixed(1)}x',
              onChanged: _updateSpeed,
            ),
            _buildSlider(
              label: 'Noise',
              value: _intensity,
              min: 0.0,
              max: 3.0,
              display: '${_intensity.toStringAsFixed(1)}x',
              onChanged: _updateIntensity,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSlider({
    required String label,
    required double value,
    required double min,
    required double max,
    required String display,
    required ValueChanged<double> onChanged,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 50,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.white70,
            ),
          ),
        ),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: const Color(0xFF00F5D4),
              inactiveTrackColor: Colors.white12,
              thumbColor: const Color(0xFF00F5D4),
              overlayColor: const Color(0x2900F5D4),
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              trackHeight: 3,
            ),
            child: Slider(
              value: value,
              min: min,
              max: max,
              onChanged: onChanged,
            ),
          ),
        ),
        SizedBox(
          width: 40,
          child: Text(
            display,
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 11, color: Colors.white60),
          ),
        ),
      ],
    );
  }
}
