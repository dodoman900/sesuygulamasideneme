import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const MyApp());
}

/// Basit placeholder engine; daha sonra FFI sürümünü buraya koyacağız.
class Engine {
  bool running = false;
  Future<int> start({int sampleRate = 48000, int blockSize = 256}) async {
    running = true;
    debugPrint('Engine.start called: sr=$sampleRate bs=$blockSize');
    return 0;
  }

  void stop() {
    running = false;
    debugPrint('Engine.stop called');
  }

  void setEqBand(int i, {required double freq, required double gainDb, required double q}) {
    debugPrint('Set EQ $i f=$freq g=$gainDb q=$q');
  }

  void setStereoWidth(double w) => debugPrint('Stereo width: $w');
  void setReverb({required double mix, required double preDelay, required double decay, required double damping}) =>
      debugPrint('Reverb mix:$mix decay:$decay');
  void setNoiseReduction({required bool enabled, required double strength}) =>
      debugPrint('NR enabled:$enabled str:$strength');
  void setExciter({required bool enabled, required double amount}) =>
      debugPrint('Exciter enabled:$enabled amt:$amount');
  void setOversample(int f) => debugPrint('Oversample: x$f');
  void setDither({required bool dither, required bool noiseShaping}) =>
      debugPrint('Dither:$dither ns:$noiseShaping');
  void setPowerMode(int mode) => debugPrint('PowerMode: ${mode == 0 ? "AB" : "H"}');
  List<String> listOutputDevices() => <String>['Default Output']; // placeholder
  void setDeviceIndex(int idx) => debugPrint('Set device idx $idx');
}

final Engine engine = Engine();

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final colorPrimary = const Color(0xFF8B7355); // dokulu bej
    final bg = const Color(0xFFF8F8F8); // hafif buz beyazı

    return MaterialApp(
      title: 'AudioEngine Pro',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: bg,
        colorScheme: ColorScheme.fromSeed(seedColor: colorPrimary, background: bg),
        textTheme: const TextTheme(
          headlineSmall: TextStyle(color: Color(0xFF2D2D2D), fontWeight: FontWeight.w300),
          bodyLarge: TextStyle(color: Color(0xFF2D2D2D)),
        ),
      ),
      home: const AudioPanel(),
    );
  }
}

class AudioPanel extends StatefulWidget {
  const AudioPanel({super.key});
  @override
  State<AudioPanel> createState() => _AudioPanelState();
}

class _AudioPanelState extends State<AudioPanel> {
  bool running = false;
  int oversample = 2; // 1,2,4
  bool dither = true;
  bool noiseShaping = true;
  int powerMode = 0; // 0 = AB, 1 = H
  double stereoWidth = 0.2;
  bool exciter = true;
  double exciterAmt = 0.2;
  bool nr = true;
  double nrStrength = 0.3;

  // EQ: gains and Qs as double
  final List<double> gains = List<double>.filled(10, 0.0);
  final List<double> qs = List<double>.filled(10, 1.0);
  final List<double> freqs = <double>[32, 64, 125, 250, 500, 1000, 2000, 4000, 8000, 16000];

  List<String> devices = <String>[];
  int selectedDevice = -1;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
    devices = engine.listOutputDevices();
  }

  Future<void> _loadPrefs() async {
    final sp = await SharedPreferences.getInstance();
    setState(() {
      powerMode = sp.getInt('powerMode') ?? 0;
      oversample = sp.getInt('oversample') ?? 2;
      dither = sp.getBool('dither') ?? true;
      noiseShaping = sp.getBool('noiseShaping') ?? true;
      stereoWidth = sp.getDouble('stereoWidth') ?? 0.2;
      exciter = sp.getBool('exciter') ?? true;
      exciterAmt = sp.getDouble('exciterAmt') ?? 0.2;
      nr = sp.getBool('nr') ?? true;
      nrStrength = sp.getDouble('nrStrength') ?? 0.3;
      for (int i = 0; i < 10; i++) {
        gains[i] = sp.getDouble('gain_$i') ?? 0.0;
        qs[i] = sp.getDouble('q_$i') ?? 1.0;
      }
    });
  }

  Future<void> _savePrefs() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setInt('powerMode', powerMode);
    await sp.setInt('oversample', oversample);
    await sp.setBool('dither', dither);
    await sp.setBool('noiseShaping', noiseShaping);
    await sp.setDouble('stereoWidth', stereoWidth);
    await sp.setBool('exciter', exciter);
    await sp.setDouble('exciterAmt', exciterAmt);
    await sp.setBool('nr', nr);
    await sp.setDouble('nrStrength', nrStrength);
    for (int i = 0; i < 10; i++) {
      await sp.setDouble('gain_$i', gains[i]);
      await sp.setDouble('q_$i', qs[i]);
    }
  }

  Future<void> _toggleEngine() async {
    setState(() => running = !running);
    if (running) {
      if (selectedDevice >= 0) engine.setDeviceIndex(selectedDevice);
      engine.setPowerMode(powerMode);
      engine.setOversample(oversample);
      engine.setDither(dither: dither, noiseShaping: noiseShaping);
      engine.setStereoWidth(stereoWidth);
      engine.setNoiseReduction(enabled: nr, strength: nrStrength);
      engine.setExciter(enabled: exciter, amount: exciterAmt);
      for (int i = 0; i < 10; i++) {
        engine.setEqBand(i, freq: freqs[i], gainDb: gains[i], q: qs[i]);
      }
      await engine.start(sampleRate: 48000, blockSize: 256);
      await _savePrefs();
    } else {
      engine.stop();
    }
  }

  Widget _sectionCard(String title, Widget child) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Colors.white, Color(0xFFF5F5F5)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 14, offset: const Offset(0, 4))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF2D2D2D))),
        const SizedBox(height: 10),
        child,
      ]),
    );
  }

  Widget _sliderRow(String label, double value, void Function(double) onChanged, {double min = 0, double max = 1}) {
    return Column(children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(label), Text(value.toStringAsFixed(2), style: const TextStyle(color: Color(0xFF8B7355)))]),
      Slider(value: value, min: min, max: max, onChanged: (v) {
        onChanged(v);
        _savePrefs();
      })
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('AudioEngine Pro'),
        backgroundColor: const Color(0xFF8B7355),
        elevation: 0,
      ),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: ListView(children: [
          _sectionCard(
            'Çıkış & Başlat',
            Row(children: [
              Expanded(
                child: DropdownButton<int>(
                  value: selectedDevice >= 0 ? selectedDevice : null,
                  hint: const Text('Cihaz seç'),
                  items: [for (int i = 0; i < devices.length; i++) DropdownMenuItem(value: i, child: Text(devices[i]))],
                  onChanged: running ? null : (v) => setState(() => selectedDevice = v ?? -1),
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton(onPressed: _toggleEngine, child: Text(running ? 'Durdur' : 'Başlat'))
            ]),
          ),

          _sectionCard(
            'Güç & Örnekleme',
            Column(children: [
              Row(children: [
                const Text('Power Mode: '),
                const SizedBox(width: 8),
                ToggleButtons(
                  isSelected: [powerMode == 0, powerMode == 1],
                  onPressed: (i) {
                    setState(() => powerMode = i);
                    if (running) engine.setPowerMode(powerMode);
                    _savePrefs();
                  },
                  children: const [Padding(padding: EdgeInsets.all(8), child: Text('Class AB')), Padding(padding: EdgeInsets.all(8), child: Text('Class H'))],
                ),
                const Spacer(),
                const Text('Oversampling:'),
                const SizedBox(width: 8),
                DropdownButton<int>(
                  value: oversample,
                  items: const [DropdownMenuItem(value: 1, child: Text('x1')), DropdownMenuItem(value: 2, child: Text('x2')), DropdownMenuItem(value: 4, child: Text('x4'))],
                  onChanged: (v) {
                    setState(() => oversample = v ?? 1);
                    if (running) engine.setOversample(oversample);
                    _savePrefs();
                  },
                )
              ]),
              Row(children: [
                const Text('Dither'),
                Switch(value: dither, onChanged: (v) {
                  setState(() => dither = v);
                  if (running) engine.setDither(dither: dither, noiseShaping: noiseShaping);
                  _savePrefs();
                }),
                const SizedBox(width: 12),
                const Text('Noise shaping'),
                Switch(value: noiseShaping, onChanged: (v) {
                  setState(() => noiseShaping = v);
                  if (running) engine.setDither(dither: dither, noiseShaping: noiseShaping);
                  _savePrefs();
                })
              ])
            ]),
          ),

          _sectionCard(
            'Stereo Genişletme',
            _sliderRow('Width', stereoWidth, (v) {
              setState(() => stereoWidth = v);
              if (running) engine.setStereoWidth(v);
            }, min: 0, max: 1),
          ),

          _sectionCard(
            'Reverb',
            _sliderRow('Mix', 0.12, (v) {
              if (running) engine.setReverb(mix: v, preDelay: 0, decay: 1.3, damping: 0.2);
            }, min: 0, max: 1),
          ),

          _sectionCard(
            'Noise Reduction & Exciter',
            Column(children: [
              Row(children: [
                const Text('NR'),
                Switch(value: nr, onChanged: (v) {
                  setState(() => nr = v);
                  if (running) engine.setNoiseReduction(enabled: nr, strength: nrStrength);
                }),
                Expanded(child: _sliderRow('NR Strength', nrStrength, (val) {
                  setState(() => nrStrength = val);
                  if (running) engine.setNoiseReduction(enabled: nr, strength: nrStrength);
                }, min: 0, max: 1))
              ]),
              Row(children: [
                const Text('Exciter'),
                Switch(value: exciter, onChanged: (v) {
                  setState(() => exciter = v);
                  if (running) engine.setExciter(enabled: exciter, amount: exciterAmt);
                }),
                Expanded(child: _sliderRow('Exciter Amount', exciterAmt, (val) {
                  setState(() => exciterAmt = val);
                  if (running) engine.setExciter(enabled: exciter, amount: exciterAmt);
                }, min: 0, max: 1))
              ])
            ]),
          ),

          _sectionCard(
            '10-Band EQ (Gain & Q)',
            Column(children: [
              for (int i = 0; i < 10; i++)
                Row(children: [
                  SizedBox(width: 64, child: Text('${freqs[i].toInt()} Hz')),
                  Expanded(
                      child: Column(children: [
                    _sliderRow('Gain', gains[i], (v) {
                      setState(() => gains[i] = v);
                      if (running) engine.setEqBand(i, freq: freqs[i], gainDb: gains[i], q: qs[i]);
                    }, min: -12, max: 12),
                    _sliderRow('Q', qs[i], (v) {
                      setState(() => qs[i] = v);
                      if (running) engine.setEqBand(i, freq: freqs[i], gainDb: gains[i], q: qs[i]);
                    }, min: 0.3, max: 5)
                  ]))
                ])
            ]),
          ),
          const SizedBox(height: 20)
        ]),
      ),
    );
  }
}
