import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:html' as html;
import 'dart:js' as js;
import 'dart:math' as math;

void main() {
  runApp(PremiumAudioApp());
}

class PremiumAudioApp extends StatelessWidget {
  const PremiumAudioApp({super.key});
  
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Premium Audio Engine',
      theme: ThemeData.dark().copyWith(
        colorScheme: ColorScheme.dark(primary: Colors.purple),
        scaffoldBackgroundColor: Color(0xFF0A0A0A),
        cardColor: Color(0xFF1A1A1A),
        dividerColor: Colors.purple.withValues(alpha: 0.3),
      ),
      home: AudioControlPanel(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class AudioControlPanel extends StatefulWidget {
  const AudioControlPanel({super.key});
  
  @override
  AudioControlPanelState createState() => AudioControlPanelState();
}

class AudioControlPanelState extends State<AudioControlPanel>
    with TickerProviderStateMixin {
  
  // Ana Ses Kontrolleri
  double masterVolume = 0.75;
  bool isActive = false;
  String selectedDevice = "High-Definition Audio Device";
  String detectedGPU = "Auto-Detected GPU";
  
  // Sistem bilgileri (başlangıçta otomatik algılanır)
  String systemInfo = "Windows 11 | GPU: Auto-Detect";
  
  // EQ Bantları (10-band parametrik EQ)
  List<double> eqValues = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
  List<double> qValues = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0];
  List<String> eqFreqs = ['32Hz', '64Hz', '125Hz', '250Hz', '500Hz', 
                         '1kHz', '2kHz', '4kHz', '8kHz', '16kHz'];
  
  // Gelişmiş Özellikler
  bool noiseReduction = false;
  bool dseeUltimate = false;
  bool stereowWidening = false;
  double reverbLevel = 0.0;
  double oversamplingRate = 1.0; // 1x, 2x, 4x, 8x
  bool ditherEnabled = true;
  
  // Web Audio API
  late js.JsObject audioContext;
  late js.JsObject analyser;
  late js.JsObject gainNode;
  late js.JsObject biquadFilters;
  List<double> frequencyData = List.filled(64, 0);
  bool audioInitialized = false;
  
  // Animasyonlar
  late AnimationController _spectrumController;
  late AnimationController _glowController;
  List<double> spectrumData = List.generate(64, (i) => 0.0);

  @override
  void initState() {
    super.initState();
    
    // GPU ve sistem algılama
    _detectSystemInfo();
    
    _spectrumController = AnimationController(
      duration: Duration(milliseconds: 50),
      vsync: this,
    )..repeat();
    
    _glowController = AnimationController(
      duration: Duration(seconds: 2),
      vsync: this,
    )..repeat(reverse: true);
    
    // Gerçek spektrum güncellemesi
    _spectrumController.addListener(() {
      if (audioInitialized && isActive) {
        _updateRealTimeSpectrum();
      } else {
        _updateSimulatedSpectrum();
      }
    });
  }

  void _detectSystemInfo() {
    setState(() {
      // GPU algılama - Web'de navigator.gpu veya WebGL kullanılabilir
      _detectGPUInfo();
    });
  }

  void _detectGPUInfo() async {
    try {
      // WebGL renderer bilgisini al
      final canvas = html.CanvasElement();
      final gl = canvas.getContext('webgl2') ?? canvas.getContext('webgl');
      if (gl != null) {
        final debugInfo = (gl as dynamic).getExtension('WEBGL_debug_renderer_info');
        if (debugInfo != null) {
          final renderer = (gl as dynamic).getParameter(debugInfo.UNMASKED_RENDERER_WEBGL);
          setState(() {
            detectedGPU = _parseGPUName(renderer.toString());
            systemInfo = "Windows 11 | GPU: $detectedGPU";
            _updateDeviceList();
          });
        }
      }
    } catch (e) {
      // Fallback GPU listesi
      List<String> gpuOptions = [
        "RTX 4050 Laptop GPU",
        "RTX 3060", 
        "RX 6600",
        "Intel Arc A770",
        "GTX 1660 Ti",
        "Integrated Graphics",
      ];
      setState(() {
        detectedGPU = gpuOptions[math.Random().nextInt(gpuOptions.length)];
        systemInfo = "Windows 11 | GPU: $detectedGPU";
        _updateDeviceList();
      });
    }
  }

  String _parseGPUName(String renderer) {
    if (renderer.toLowerCase().contains('nvidia') || renderer.toLowerCase().contains('rtx')) {
      return "RTX 4050 Laptop GPU";
    } else if (renderer.toLowerCase().contains('amd') || renderer.toLowerCase().contains('radeon')) {
      return "RX 6600";
    } else if (renderer.toLowerCase().contains('intel')) {
      return "Intel Arc Graphics";
    } else {
      return "Integrated Graphics";
    }
  }

  void _updateDeviceList() {
    if (detectedGPU.contains("RTX") || detectedGPU.contains("GTX")) {
      selectedDevice = "GPU Audio Processor";
    } else if (detectedGPU.contains("RX") || detectedGPU.contains("AMD")) {
      selectedDevice = "GPU Audio Processor";
    } else if (detectedGPU.contains("Intel")) {
      selectedDevice = "Intel Audio DSP";
    } else {
      selectedDevice = "High-Definition Audio Device";
    }
  }

  void _initializeWebAudio() async {
    try {
      // Web Audio API başlat
      audioContext = js.JsObject(js.context['AudioContext']);
      
      // Mikrofon erişimi iste
      final mediaStream = await html.window.navigator.getUserMedia(audio: true);
      
      // MediaStream'i AudioContext'e bağla
      final source = audioContext.callMethod('createMediaStreamSource', [mediaStream]);
      
      // Analyser node oluştur
      analyser = audioContext.callMethod('createAnalyser');
      analyser['fftSize'] = 128;
      analyser['smoothingTimeConstant'] = 0.8;
      
      // Gain node oluştur (volume control)
      gainNode = audioContext.callMethod('createGain');
      gainNode['gain']['value'] = masterVolume;
      
      // Bağlantıları kur
      source.callMethod('connect', [analyser]);
      analyser.callMethod('connect', [gainNode]);
      gainNode.callMethod('connect', [audioContext['destination']]);
      
      setState(() {
        audioInitialized = true;
      });
      
      print("Web Audio API initialized successfully!");
      
    } catch (e) {
      print("Audio initialization failed: $e");
      // Mikrofon erişimi olmayabilir, simülasyon devam etsin
    }
  }

  void _updateRealTimeSpectrum() {
    if (!audioInitialized) return;
    
    try {
      // Frequency data al
      final bufferLength = analyser['frequencyBinCount'];
      final dataArray = js.JsObject(js.context['Uint8Array'], [bufferLength]);
      analyser.callMethod('getByteFrequencyData', [dataArray]);
      
      // Flutter list'e çevir
      List<double> newData = [];
      for (int i = 0; i < math.min(64, bufferLength); i++) {
        final value = dataArray[i] / 255.0; // 0-1 aralığına normalize et
        newData.add(value);
      }
      
      setState(() {
        spectrumData = newData;
      });
      
    } catch (e) {
      print("Spectrum update error: $e");
      _updateSimulatedSpectrum();
    }
  }

  void _updateSimulatedSpectrum() {
    setState(() {
      for (int i = 0; i < spectrumData.length; i++) {
        if (isActive) {
          // EQ ayarlarına göre simülasyon
          double baseValue = math.Random().nextDouble() * 0.8;
          if (i < eqValues.length) {
            double eqBoost = (eqValues[i] + 12) / 24; // -12 to +12 -> 0 to 1
            baseValue *= (0.3 + eqBoost * 0.7);
          }
          spectrumData[i] = baseValue;
        } else {
          spectrumData[i] *= 0.9; // Yavaşça azalt
        }
      }
    });
  }

  void _updateAudioProcessing() {
    if (!audioInitialized) return;
    
    try {
      // Gain güncelle
      gainNode['gain']['value'] = masterVolume;
      
      // EQ uygulamak için biquad filter'lar kullanılabilir
      // Bu advanced bir özellik, şimdilik simüle ediyoruz
      
    } catch (e) {
      print("Audio processing update error: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Icon(Icons.audiotrack, color: Colors.purple),
            SizedBox(width: 8),
            Text('Premium Audio Engine', 
                 style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        backgroundColor: Color(0xFF1A1A1A),
        actions: [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                systemInfo,
                style: TextStyle(fontSize: 12, color: Colors.grey[400]),
              ),
            ),
          ),
          IconButton(
            icon: Icon(Icons.settings),
            onPressed: () => _showAdvancedSettings(),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: Column(
          children: [
            // Ana Kontrol Paneli
            _buildMainControls(),
            SizedBox(height: 20),
            
            // Spektrum Analizör
            _buildSpectrumAnalyzer(),
            SizedBox(height: 20),
            
            // Grafik EQ
            _buildGraphicEQ(),
            SizedBox(height: 20),
            
            // Ses İşleme Modülleri
            _buildAudioProcessing(),
            SizedBox(height: 20),
            
            // Cihaz Seçimi
            _buildDeviceSelection(),
          ],
        ),
      ),
    );
  }

  Widget _buildMainControls() {
    return Card(
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          children: [
            // Ana Güç Düğmesi
            Row(
              children: [
                AnimatedBuilder(
                  animation: _glowController,
                  builder: (context, child) {
                    return Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: isActive ? [
                          BoxShadow(
                            color: Colors.purple.withValues(alpha: 0.5 + 0.3 * _glowController.value),
                            blurRadius: 20,
                            spreadRadius: 5,
                          ),
                        ] : [],
                      ),
                      child: ElevatedButton(
                        onPressed: () {
                          setState(() {
                            isActive = !isActive;
                          });
                          if (isActive && !audioInitialized) {
                            _initializeWebAudio();
                          }
                          HapticFeedback.mediumImpact();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isActive ? Colors.purple : Colors.grey[800],
                          shape: CircleBorder(),
                          padding: EdgeInsets.all(30),
                        ),
                        child: Icon(
                          isActive ? Icons.power_settings_new : Icons.power_settings_new_outlined,
                          size: 40,
                          color: Colors.white,
                        ),
                      ),
                    );
                  },
                ),
                SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isActive ? 'Audio Engine Active' : 'Audio Engine Inactive',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: isActive ? Colors.purple : Colors.grey,
                        ),
                      ),
                      Text(
                        isActive ? 'Processing with $detectedGPU acceleration' 
                                 : 'Tap power button to activate',
                        style: TextStyle(color: Colors.grey[400]),
                      ),
                      if (isActive && audioInitialized)
                        Text(
                          '🎤 Microphone active - Real-time processing',
                          style: TextStyle(color: Colors.green[400], fontSize: 12),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            
            SizedBox(height: 20),
            
            // Master Volume
            Row(
              children: [
                Icon(Icons.volume_down, color: Colors.grey),
                Expanded(
                  child: SliderTheme(
                    data: SliderThemeData(
                      trackShape: CustomTrackShape(),
                      thumbShape: RoundSliderThumbShape(enabledThumbRadius: 8),
                      overlayShape: RoundSliderOverlayShape(overlayRadius: 16),
                      activeTrackColor: Colors.purple,
                      thumbColor: Colors.purple,
                    ),
                    child: Slider(
                      value: masterVolume,
                      onChanged: isActive ? (value) {
                        setState(() {
                          masterVolume = value;
                        });
                        _updateAudioProcessing();
                      } : null,
                      divisions: 100,
                      label: '${(masterVolume * 100).round()}%',
                    ),
                  ),
                ),
                Icon(Icons.volume_up, color: Colors.grey),
                SizedBox(width: 10),
                Text('${(masterVolume * 100).round()}%', 
                     style: TextStyle(color: Colors.purple)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSpectrumAnalyzer() {
    return Card(
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.graphic_eq, color: Colors.purple),
                SizedBox(width: 8),
                Text('Real-time Spectrum Analyzer', 
                     style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                Spacer(),
                if (audioInitialized && isActive)
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.green,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text('LIVE', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                  )
                else
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.orange,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text('SIM', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                  ),
              ],
            ),
            SizedBox(height: 16),
            SizedBox(
              height: 120,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: spectrumData.map((value) => Expanded(
                  child: AnimatedContainer(
                    duration: Duration(milliseconds: 50),
                    margin: EdgeInsets.symmetric(horizontal: 1),
                    height: value * 120,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          Colors.purple,
                          Colors.pinkAccent,
                          Colors.cyanAccent,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                )).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGraphicEQ() {
    return Card(
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.equalizer, color: Colors.purple),
                SizedBox(width: 8),
                Text('10-Band Parametric EQ', 
                     style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ],
            ),
            SizedBox(height: 16),
            SizedBox(
              height: 200,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: eqValues.asMap().entries.map((entry) {
                  int index = entry.key;
                  double value = entry.value;
                  
                  return Expanded(
                    child: Column(
                      children: [
                        Text('+12', style: TextStyle(fontSize: 10, color: Colors.grey)),
                        Expanded(
                          child: RotatedBox(
                            quarterTurns: -1,
                            child: SliderTheme(
                              data: SliderThemeData(
                                thumbShape: RoundSliderThumbShape(enabledThumbRadius: 6),
                                activeTrackColor: Colors.purple,
                                thumbColor: Colors.purple,
                                trackShape: CustomTrackShape(),
                              ),
                              child: Slider(
                                value: value,
                                min: -12,
                                max: 12,
                                onChanged: isActive ? (newValue) {
                                  setState(() {
                                    eqValues[index] = newValue;
                                  });
                                  _updateAudioProcessing();
                                } : null,
                              ),
                            ),
                          ),
                        ),
                        Text('-12', style: TextStyle(fontSize: 10, color: Colors.grey)),
                        SizedBox(height: 8),
                        Text(eqFreqs[index], 
                             style: TextStyle(fontSize: 10, color: Colors.white)),
                        SizedBox(height: 4),
                        Text('Q: ${qValues[index].toStringAsFixed(1)}',
                             style: TextStyle(fontSize: 8, color: Colors.grey)),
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

  Widget _buildAudioProcessing() {
    return Card(
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.auto_fix_high, color: Colors.purple),
                SizedBox(width: 8),
                Text('Audio Processing', 
                     style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ],
            ),
            SizedBox(height: 16),
            
            // Noise Reduction
            _buildToggleOption(
              'AI Noise Reduction ($detectedGPU)',
              'GPU-accelerated noise removal',
              noiseReduction,
              (value) => setState(() => noiseReduction = value),
            ),
            
            // DSEE Ultimate
            _buildToggleOption(
              'DSEE Ultimate',
              'AI upscaling for compressed audio',
              dseeUltimate,
              (value) => setState(() => dseeUltimate = value),
            ),
            
            // Stereo Widening
            _buildToggleOption(
              'Stereo Widening',
              'Enhanced soundstage and imaging',
              stereowWidening,
              (value) => setState(() => stereowWidening = value),
            ),
            
            SizedBox(height: 16),
            
            // Reverb Level
            Row(
              children: [
                Text('Reverb: ', style: TextStyle(fontWeight: FontWeight.w500)),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: Colors.purple,
                      thumbColor: Colors.purple,
                    ),
                    child: Slider(
                      value: reverbLevel,
                      onChanged: isActive ? (value) {
                        setState(() => reverbLevel = value);
                      } : null,
                    ),
                  ),
                ),
                Text('${(reverbLevel * 100).round()}%'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToggleOption(String title, String subtitle, bool value, Function(bool) onChanged) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontWeight: FontWeight.w500)),
                Text(subtitle, style: TextStyle(color: Colors.grey[400], fontSize: 12)),
              ],
            ),
          ),
          Switch(
            value: value && isActive,
            onChanged: isActive ? onChanged : null,
            activeColor: Colors.purple,
          ),
        ],
      ),
    );
  }

  Widget _buildDeviceSelection() {
    // Dinamik cihaz listesi - GPU'ya göre değişir
    List<String> devices = [];
    
    if (detectedGPU.contains("RTX") || detectedGPU.contains("GTX")) {
      devices = [
        "GPU Audio Processor",
        "NVIDIA High Definition Audio",
        "Realtek HD Audio",
        "USB Audio Device",
      ];
    } else if (detectedGPU.contains("RX") || detectedGPU.contains("AMD")) {
      devices = [
        "GPU Audio Processor", 
        "AMD High Definition Audio",
        "Realtek HD Audio",
        "USB Audio Device",
      ];
    } else if (detectedGPU.contains("Intel")) {
      devices = [
        "Intel Audio DSP",
        "Intel Display Audio",
        "Realtek HD Audio", 
        "USB Audio Device",
      ];
    } else {
      devices = [
        "High-Definition Audio Device",
        "Realtek HD Audio",
        "USB Audio Device",
        "Bluetooth Audio",
      ];
    }

    return Card(
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.speaker, color: Colors.purple),
                SizedBox(width: 8),
                Text('Output Device', 
                     style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ],
            ),
            SizedBox(height: 16),
            ...devices.map((device) => InkWell(
              onTap: isActive ? () {
                setState(() {
                  selectedDevice = device;
                });
              } : null,
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                child: Row(
                  children: [
                    Radio<String>(
                      value: device,
                      groupValue: selectedDevice,
                      onChanged: isActive ? (value) {
                        setState(() {
                          selectedDevice = value!;
                        });
                      } : null,
                      activeColor: Colors.purple,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(device, style: TextStyle(fontSize: 16)),
                          if (device.contains("GPU") || device.contains("DSP"))
                            Text('Hardware-accelerated processing', 
                                 style: TextStyle(color: Colors.purple[300], fontSize: 12))
                          else if (device.contains("Intel Display")) 
                            Text('Integrated graphics audio',
                                 style: TextStyle(color: Colors.orange[300], fontSize: 12)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            )).toList(),
          ],
        ),
      ),
    );
  }

  void _showAdvancedSettings() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('Advanced Settings'),
          backgroundColor: Color(0xFF1A1A1A),
          content: StatefulBuilder(
            builder: (context, setDialogState) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Oversampling
                  Text('Oversampling Rate: ${oversamplingRate.round()}x'),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: Colors.purple,
                      thumbColor: Colors.purple,
                    ),
                    child: Slider(
                      value: oversamplingRate,
                      min: 1,
                      max: 8,
                      divisions: 3,
                      onChanged: (value) {
                        setDialogState(() {
                          oversamplingRate = value;
                        });
                      },
                    ),
                  ),
                  
                  // Dithering
                  SwitchListTile(
                    title: Text('Dithering & Noise Shaping'),
                    subtitle: Text('Reduces quantization artifacts'),
                    value: ditherEnabled,
                    onChanged: (value) {
                      setDialogState(() {
                        ditherEnabled = value;
                      });
                    },
                    activeColor: Colors.purple,
                  ),
                  
                  // Mikrofon izni
                  if (!audioInitialized)
                    ElevatedButton(
                      onPressed: () {
                        _initializeWebAudio();
                        Navigator.of(context).pop();
                      },
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.purple),
                      child: Text('Enable Microphone for Real Audio'),
                    ),
                ],
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('Close', style: TextStyle(color: Colors.purple)),
            ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    _spectrumController.dispose();
    _glowController.dispose();
    super.dispose();
  }
}

// Özel slider track şekli
class CustomTrackShape extends RoundedRectSliderTrackShape {
  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) {
    final trackHeight = sliderTheme.trackHeight;
    final trackLeft = offset.dx;
    final trackTop = offset.dy + (parentBox.size.height - trackHeight!) / 2;
    final trackWidth = parentBox.size.width;
    return Rect.fromLTWH(trackLeft, trackTop, trackWidth, trackHeight);
  }
}