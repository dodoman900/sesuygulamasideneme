import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:math' as math;
import 'dart:async';
import 'dart:typed_data';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

// Testler veya bazı paketler MyApp bekleyebilir, alias olarak ekliyoruz
class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) => const RealAudioEngineApp();
}

class RealAudioEngineApp extends StatelessWidget {
  const RealAudioEngineApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Real Audio Processing Engine',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF00D4FF),
          secondary: Color(0xFF0099CC),
          surface: Color(0xFF1A1A1A),
          onSurface: Color(0xFFFFFFFF),
          onPrimary: Colors.black,
        ),
        scaffoldBackgroundColor: const Color(0xFF0F0F0F),
        // CardTheme was causing a type error on some Flutter SDKs; use CardThemeData
        cardTheme: const CardThemeData(
          // keep visual defaults minimal to avoid SDK-specific field mismatch
        ),
      ),
      home: const RealAudioControlPanel(),
      debugShowCheckedModeBanner: false,
    );
  }
}

// MethodChannel / EventChannel wrapper (platform tarafı ayrı olacak)
class AudioEngine {
  static const MethodChannel _channel = MethodChannel('audio_engine');
  static const EventChannel _audioStream = EventChannel('audio_stream');
  static const EventChannel _spectrumStream = EventChannel('spectrum_stream');

  static Future<bool> initializeEngine() async {
    try {
      return await _channel.invokeMethod<bool>('initializeEngine') ?? false;
    } catch (e) {
      debugPrint('Audio Engine init error: $e');
      return false;
    }
  }

  static Future<bool> startProcessing() async {
    try {
      return await _channel.invokeMethod<bool>('startProcessing') ?? false;
    } catch (e) {
      debugPrint('Start processing error: $e');
      return false;
    }
  }

  static Future<bool> stopProcessing() async {
    try {
      return await _channel.invokeMethod<bool>('stopProcessing') ?? false;
    } catch (e) {
      debugPrint('Stop processing error: $e');
      return false;
    }
  }

  static Future<bool> setEQBand(int band, double gain) async {
    try {
      return await _channel.invokeMethod<bool>('setEQBand', {'band': band, 'gain': gain}) ?? false;
    } catch (e) {
      debugPrint('EQ set error: $e');
      return false;
    }
  }

  static Future<bool> setEffect(String effect, double value) async {
    try {
      return await _channel.invokeMethod<bool>('setEffect', {'effect': effect, 'value': value}) ?? false;
    } catch (e) {
      debugPrint('Effect set error: $e');
      return false;
    }
  }

  static Future<bool> setMasterVolume(double volume) async {
    try {
      return await _channel.invokeMethod<bool>('setMasterVolume', {'volume': volume}) ?? false;
    } catch (e) {
      debugPrint('Volume set error: $e');
      return false;
    }
  }

  static Future<bool> enableGPUAcceleration(bool enable) async {
    try {
      return await _channel.invokeMethod<bool>('enableGPUAcceleration', {'enable': enable}) ?? false;
    } catch (e) {
      debugPrint('GPU acceleration error: $e');
      return false;
    }
  }

  static Future<Map<String, double>> getPerformanceMetrics() async {
    try {
      final result = await _channel.invokeMethod('getPerformanceMetrics');
      if (result is Map) {
        return Map<String, double>.from(result.map((k, v) => MapEntry(k as String, (v as num).toDouble())));
      }
      return {'cpu': 0.0, 'gpu': 0.0, 'latency': 0.0};
    } catch (e) {
      debugPrint('Performance metrics error: $e');
      return {'cpu': 0.0, 'gpu': 0.0, 'latency': 0.0};
    }
  }

  static Stream<List<double>> get spectrumStream {
    return _spectrumStream.receiveBroadcastStream().map((data) {
      if (data is List) return data.cast<double>();
      return <double>[];
    });
  }

  static Stream<Float32List> get audioStream {
    return _audioStream.receiveBroadcastStream().map((data) {
      if (data is List) return Float32List.fromList(data.cast<double>());
      return Float32List(0);
    });
  }
}

// DSP helpers (kept simple)
class DSPProcessor {
  static List<double> performFFT(Float32List audioData, int sampleRate) {
    final int N = audioData.length;
    final int bins = 64;
    List<double> spectrum = List.filled(bins, 0.0);
    if (N == 0) return spectrum;

    for (int k = 0; k < bins; k++) {
      double real = 0.0;
      double imag = 0.0;
      for (int n = 0; n < N; n++) {
        double angle = -2.0 * math.pi * k * n / N;
        real += audioData[n] * math.cos(angle);
        imag += audioData[n] * math.sin(angle);
      }
      spectrum[k] = math.sqrt(real * real + imag * imag) / N;
    }
    return spectrum;
  }

  static Float32List applyEQ(Float32List audioData, List<double> eqGains, int sampleRate) {
    // Simple passthrough for now (daha gelişmiş filtre burada uygulanır)
    return audioData;
  }

  static Float32List applyCompressor(Float32List data, double threshold, double ratio, double attack, double release) {
    // Basit compressor (örnek)
    return data;
  }
}

class RealAudioControlPanel extends StatefulWidget {
  const RealAudioControlPanel({super.key});

  @override
  RealAudioControlPanelState createState() => RealAudioControlPanelState();
}

class RealAudioControlPanelState extends State<RealAudioControlPanel> with TickerProviderStateMixin {
  // Engine status
  bool isEngineInitialized = false;
  bool isProcessing = false;
  bool gpuAcceleration = true;
  
  // Audio parameters
  double masterVolume = 0.7;
  int sampleRate = 48000;
  int bufferSize = 512;
  double latency = 0.0;
  
  // EQ parameters (10-band parametric EQ)
  List<double> eqGains = List.filled(10, 0.0);
  List<String> eqLabels = ['32Hz','64Hz','125Hz','250Hz','500Hz','1kHz','2kHz','4kHz','8kHz','16kHz'];
  
  // Effects parameters
  double bassBoost = 0.0;
  double trebleEnhance = 0.0;
  double spatialWidth = 0.0;
  double warmth = 0.0;
  double clarity = 0.0;
  double presence = 0.0;
  double compressorThreshold = 0.8;
  double compressorRatio = 4.0;
  bool limiterEnabled = false;
  bool stereoWidening = false;
  bool roomCorrection = false;
  
  // Real-time data
  List<double> spectrumData = List.filled(64, 0.0);
  Float32List audioBuffer = Float32List(0);
  double cpuUsage = 0.0;
  double gpuUsage = 0.0;
  
  // Animation controllers
  late AnimationController _pulseController;
  
  // Streams
  StreamSubscription? _spectrumSubscription;
  StreamSubscription? _audioSubscription;
  Timer? _performanceTimer;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(vsync: this, duration: const Duration(seconds: 2));
    _initializeAudioEngine();
  }

  Future<void> _initializeAudioEngine() async {
    final ok = await AudioEngine.initializeEngine();
    setState(() => isEngineInitialized = ok);
    if (ok) {
      await AudioEngine.enableGPUAcceleration(gpuAcceleration);
      _performanceTimer = Timer.periodic(const Duration(milliseconds: 250), (_) async {
        final m = await AudioEngine.getPerformanceMetrics();
        setState(() {
          cpuUsage = m['cpu'] ?? 0.0;
          gpuUsage = m['gpu'] ?? 0.0;
          latency = m['latency'] ?? 0.0;
        });
      });
    }
  }

  Future<void> _toggleProcessing() async {
    if (!isEngineInitialized) return;
    if (isProcessing) {
      await AudioEngine.stopProcessing();
      await _spectrumSubscription?.cancel();
      await _audioSubscription?.cancel();
      _pulseController.stop();
    } else {
      final ok = await AudioEngine.startProcessing();
      if (ok) {
        _pulseController.repeat(reverse: true);
        _spectrumSubscription = AudioEngine.spectrumStream.listen((s) {
          if (mounted) setState(() => spectrumData = s);
        });
        _audioSubscription = AudioEngine.audioStream.listen((buf) {
          // process buffer if needed
        });
      }
    }
    setState(() => isProcessing = !isProcessing);
  }

  Future<void> _updateEQ(int band, double gain) async {
    setState(() => eqGains[band] = gain);
    if (isEngineInitialized) await AudioEngine.setEQBand(band, gain);
    HapticFeedback.selectionClick();
  }

  Future<void> _updateMasterVolume(double v) async {
    setState(() => masterVolume = v);
    if (isEngineInitialized) await AudioEngine.setMasterVolume(v);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _spectrumSubscription?.cancel();
    _audioSubscription?.cancel();
    _performanceTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Simplified layout to ensure compilable file. Replace with your full UI if desired.
    return Scaffold(
      appBar: AppBar(title: const Text('Real Audio Engine')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  ElevatedButton(
                    onPressed: isEngineInitialized ? _toggleProcessing : null,
                    child: Text(isProcessing ? 'Stop' : 'Start'),
                  ),
                  const SizedBox(height: 12),
                  Text('Master Volume: ${(masterVolume*100).round()}%'),
                  Slider(value: masterVolume, onChanged: isEngineInitialized ? _updateMasterVolume : null),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                Text('CPU: ${(cpuUsage*100).round()}%  GPU: ${(gpuUsage*100).round()}%  Latency: ${latency.toStringAsFixed(1)}ms'),
                const SizedBox(height: 12),
                SizedBox(height: 120, child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: spectrumData.map((v) => Expanded(child: Container(margin: const EdgeInsets.symmetric(horizontal:1), height: (v*120).clamp(2.0,120.0), color: Colors.blue))).toList(),
                )),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: eqGains.asMap().entries.map((e) {
                  return Row(
                    children: [
                      SizedBox(width: 48, child: Text(eqLabels[e.key], style: const TextStyle(fontSize: 12))),
                      Expanded(
                        child: Slider(
                          value: e.value,
                          min: -12,
                          max: 12,
                          onChanged: isEngineInitialized ? (g) => _updateEQ(e.key, g) : null,
                        ),
                      ),
                      SizedBox(width: 40, child: Text('${e.value.toStringAsFixed(1)} dB', textAlign: TextAlign.right)),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _buildParametricEQ(),
        ],
      ),
    );
  }

  Widget _buildParametricEQ() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: const [
                Icon(Icons.tune, color: Color(0xFF00D4FF), size: 24),
                SizedBox(width: 12),
                Text('10-Band Parametric EQ', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 220,
              child: Row(
                children: eqGains.asMap().entries.map((entry) {
                  final index = entry.key;
                  final gain = entry.value;
                  return Expanded(
                    child: Column(
                      children: [
                        Text('+12', style: TextStyle(fontSize: 9, color: Colors.grey[400])),
                        Expanded(
                          child: RotatedBox(
                            quarterTurns: -1,
                            child: Slider(
                              value: gain,
                              min: -12,
                              max: 12,
                              onChanged: isEngineInitialized ? (v) => _updateEQ(index, v) : null,
                              activeColor: const Color(0xFF00D4FF),
                              inactiveColor: const Color(0xFF333333),
                            ),
                          ),
                        ),
                        Text('-12', style: TextStyle(fontSize: 9, color: Colors.grey[400])),
                        const SizedBox(height: 8),
                        Text(eqLabels[index], style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
                        Text('${gain.toStringAsFixed(1)} dB',
                          style: TextStyle(
                            fontSize: 9,
                            color: gain > 0 ? const Color(0xFF4CAF50) : gain < 0 ? const Color(0xFFFF5722) : Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}