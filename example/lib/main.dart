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
  BlobStyle _currentStyle = BlobStyle.neon;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Blob Flutter 3D'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Stack(
        children: [
          // ── 3D Particle Blob ──────────────────────────────────────────────
          Positioned.fill(
            child: BlobFlutter(
              style: _currentStyle.copyWith(
                interaction: BlobInteraction.full,
              ),
            ),
          ),

          // ── Bottom Preset Switcher ────────────────────────────────────────
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Drag to rotate • Pinch to scale • Tap to disperse',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.6),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<BlobStyle>(
                      segments: const [
                        ButtonSegment(
                          value: BlobStyle.neon,
                          label: Text('Neon'),
                          icon: Icon(Icons.flash_on),
                        ),
                        ButtonSegment(
                          value: BlobStyle.ocean,
                          label: Text('Ocean'),
                          icon: Icon(Icons.waves),
                        ),
                        ButtonSegment(
                          value: BlobStyle.calm,
                          label: Text('Calm'),
                          icon: Icon(Icons.nightlight_round),
                        ),
                      ],
                      selected: {_currentStyle},
                      onSelectionChanged: (selected) {
                        setState(() => _currentStyle = selected.first);
                      },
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
