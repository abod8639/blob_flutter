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
      theme: ThemeData.dark(useMaterial3: true)
          .copyWith(scaffoldBackgroundColor: const Color(0xFF0A0E17)),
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
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Center(
            child: BlobFlutter(
              style: BlobStyle(
                shape: BlobShape(
                  size: const BlobSize.fixed(150.0),
                  particleCount: 1000,
                  particleSize: 1.5,
                  topology: BlobTopology.sphere,
                  noise: BlobNoise.harmonic,
                  noiseFrequency: 1.0,
                ),

                motion: BlobMotion(
                  speed: 1.0,
                  intensity: 1.0,
                  spin: 0.5,
                  inertia: 0.92,
                ),
                colors: BlobColors(
                  flow: 1.0,
                  shimmer: 1.0,
                  blendMode: BlendMode.srcOver,
                  glow: false,
                  opacity: 1.0,
                  rimLight: 0.0,
                ),

                interaction: BlobInteraction.full,
                performance: BlobPerformance.quality,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
