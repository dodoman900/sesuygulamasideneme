import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'ffi/audio_engine.dart';

void main() => runApp(const MyApp());

const Color _bg = Color(0xFFf7f4ef); // soft beige
const Color _accent = Color(0xFFcfeefc); // ice blue

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: _bg,
      primaryColor: _accent,
      cardColor: Colors.white,
      appBarTheme: const AppBarTheme(backgroundColor: _accent, foregroundColor: Colors.black, elevation: 0),
    );

    return MaterialApp(
      title: 'Audio Studio',
      theme: theme,
      home: const HomePage(),
    );
  }
}

// retained typedefs (not used after switching to per-band controls)

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final AudioEngineBase engine;
  bool running = false;
  double stereoWidth = 0.5;
  bool nrEnabled = false;
  double nrStrength = 0.3;
  int oversample = 1;
  bool dither = false;
  bool noiseShaping = false;
  int powerMode = 0; // 0 = Class AB, 1 = Class H
  int selectedDevice = 0;
  List<String> devices = [];

  final List<double> bandFreqs = [32,64,125,250,500,1000,2000,4000,8000,16000];
  final List<double> bandGains = List.filled(10, 0.0);
  final List<double> bandQs = List.filled(10, 1.0);

  late final List<TextEditingController> _qControllers;

  int? activeBand;
  late final TextEditingController _freqController;
  late final TextEditingController _gainController;
  late final TextEditingController _qController;

  @override
  void initState(){
    super.initState();
    engine = createAudioEngine();
    try { devices = engine.listOutputDevices(); } catch(_) { devices = ['Default']; }
    _freqController = TextEditingController();
    _gainController = TextEditingController();
    _qController = TextEditingController();
  _qControllers = List.generate(bandQs.length, (i) => TextEditingController(text: bandQs[i].toStringAsFixed(2)));
  }

  @override
  void dispose(){
    _freqController.dispose();
    _gainController.dispose();
  _qController.dispose();
  for(final c in _qControllers) { c.dispose(); }
    super.dispose();
  }

  // Frequency and gain are read-only in this UI mode (Moondrop-like). Q is editable below.

  void _updateBandQ(int i, double q){
    final v = q.clamp(0.3, 6.0);
    bandQs[i] = v;
    _qController.text = bandQs[i].toStringAsFixed(2);
    try { engine.setEqBand(i, freq: bandFreqs[i], gainDb: bandGains[i], q: bandQs[i]); } catch(_){}
  }

  void _toggleStart(){
    setState((){
      if(!running){
        final r = engine.start(sampleRate:48000, blockSize:256);
        running = r==0;
      } else {
        engine.stop();
        running = false;
      }
    });
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Audio Studio')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    elevation: 6,
                    child: Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(children:[
                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children:[
                          ElevatedButton.icon(onPressed: _toggleStart, style: ElevatedButton.styleFrom(backgroundColor: _accent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), icon: Icon(running?Icons.stop:Icons.play_arrow, color: Colors.black), label: Text(running? 'Stop':'Start', style: const TextStyle(color: Colors.black))),
                          Row(children:[
                            const Text('Output:'), const SizedBox(width:8),
                            DropdownButton<int>(value: selectedDevice, items: List.generate(devices.length, (i) => DropdownMenuItem(value:i, child: Text(devices[i]))), onChanged: (v){ if(v!=null){ setState(()=>selectedDevice=v); try{ engine.setDeviceIndex(v);}catch(_){ } } }),
                          ])
                        ]),

                        const SizedBox(height:12),
                        Text('Moondrop-style: graph is read-only; edit per-band Q values below. Build and run as a local app for Windows for native DSP.', style: TextStyle(color: Colors.grey[700])),
                        const SizedBox(height:12),

                        EQGraph(freqs: bandFreqs, gains: bandGains),

                        const SizedBox(height:12),
                        // Per-band Q editors
                        GridView.count(
                          crossAxisCount: 3,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          childAspectRatio: 2.2,
                          children: List.generate(bandFreqs.length, (i) {
                            final freq = bandFreqs[i];
                            final gain = bandGains[i];
                            return Card(
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              child: Padding(
                                padding: const EdgeInsets.all(8.0),
                                child: Row(children:[
                                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children:[Text('${freq.toStringAsFixed(0)} Hz', style: const TextStyle(fontSize:12)), Text('${gain.toStringAsFixed(1)} dB', style: const TextStyle(fontSize:12, color: Colors.black54))])),
                                  const SizedBox(width:8),
                                  SizedBox(width:64, child: TextField(controller: _qControllers[i], keyboardType: TextInputType.numberWithOptions(decimal: true), onSubmitted: (t){ final v = double.tryParse(t); if(v!=null){ setState(()=>_updateBandQ(i, v)); _qControllers[i].text = bandQs[i].toStringAsFixed(2); } }, decoration: const InputDecoration(labelText: 'Q', isDense: true)))
                                ]),
                              ),
                            );
                          }),
                        ),

                        const SizedBox(height:12),
                        Wrap(spacing:12, runSpacing:12, children:[
                          Card(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), child: Padding(padding: const EdgeInsets.all(10), child: Column(children:[ const Text('Stereo Width'), Slider(value: stereoWidth, min:0, max:1, onChanged:(v){ setState(()=>stereoWidth=v); try{ engine.setStereoWidth(v); } catch(_){ } }) ]))),

                          Card(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), child: Padding(padding: const EdgeInsets.all(10), child: Column(children:[ Row(children:[ const Text('Noise Reduction'), Switch(value: nrEnabled, onChanged:(v){ setState(()=>nrEnabled=v); try{ engine.setNoiseReduction(enabled:v, strength:nrStrength); } catch(_){ } }) ]), if(nrEnabled) Slider(value: nrStrength, min:0, max:1, onChanged:(v){ setState(()=>nrStrength=v); try{ engine.setNoiseReduction(enabled:nrEnabled, strength:v); } catch(_){ } }) ]))),

                          Card(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), child: Padding(padding: const EdgeInsets.all(10), child: Column(children:[ Row(children:[ const Text('Oversample'), SizedBox(width:8), DropdownButton<int>(value: oversample, items: [1,2,4].map((e)=>DropdownMenuItem(value:e, child: Text('x$e'))).toList(), onChanged:(v){ if(v!=null){ setState(()=>oversample=v); try{ engine.setOversample(v); } catch(_){ } } }) ]), Row(children:[ Checkbox(value: dither, onChanged:(v){ setState(()=>dither=v!); try{ engine.setDither(dither:dither, noiseShaping:noiseShaping); } catch(_){ } }), const Text('Dither'), const SizedBox(width:8), Checkbox(value: noiseShaping, onChanged:(v){ setState(()=>noiseShaping=v!); try{ engine.setDither(dither:dither, noiseShaping:noiseShaping); } catch(_){ } }), const Text('Noise-shaping') ]) ]))),

                          Card(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), child: Padding(padding: const EdgeInsets.all(10), child: Column(children:[ const Text('Power Mode'), Row(children:[ Expanded(child: DropdownButton<int>(value: powerMode, items: const [DropdownMenuItem(value:0, child: Text('Class AB')), DropdownMenuItem(value:1, child: Text('Class H'))], onChanged: (v){ if(v!=null){ setState(()=>powerMode=v); try{ engine.setPowerMode(v); } catch(_){ } } })), ]) ]))),
                        ])

                      ])
                    ),
                  ),
                  const SizedBox(height:20),
                  Text('Moondrop-style: edit per-band Q below the read-only graph.', style: TextStyle(color: Colors.grey[700])),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class EQGraph extends StatelessWidget {
  final List<double> freqs;
  final List<double> gains;

  const EQGraph({super.key, required this.freqs, required this.gains});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (ctx, constraints) {
      final w = constraints.maxWidth;
      final h = 220.0;
      return SizedBox(
        width: w,
        height: h,
        child: CustomPaint(
          size: Size(w, h),
          painter: _EQPainter(freqs: freqs, gains: gains),
        ),
      );
    });
  }
}

class _EQPainter extends CustomPainter {
  final List<double> freqs; final List<double> gains;
  _EQPainter({required this.freqs, required this.gains});

  double _freqToX(double freq, double width){
    final fmin = 20.0, fmax = 20000.0;
    final lf = math.log(freq);
    final lmin = math.log(fmin);
    final lmax = math.log(fmax);
    return ((lf - lmin)/(lmax - lmin)) * width;
  }

  double _dbToY(double db, double height){
    return (1 - ((db + 12)/24)) * height;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paintBg = Paint()..color = Colors.white..style = PaintingStyle.fill;
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12));
    canvas.drawRRect(r, paintBg);

    final gridPaint = Paint()..color = Colors.grey.withOpacity(0.2)..strokeWidth = 1;
    for(int i=0;i<5;i++){
      final y = i*(size.height/4);
      canvas.drawLine(Offset(0,y), Offset(size.width,y), gridPaint);
    }

    final path = Path();
    for(int i=0;i<freqs.length;i++){
      final x = _freqToX(freqs[i], size.width);
      final y = _dbToY(gains[i], size.height);
      if(i==0) path.moveTo(x,y); else path.lineTo(x,y);
    }
    final curvePaint = Paint()..shader = LinearGradient(colors:[_accent.withOpacity(0.9), Colors.blueAccent.withOpacity(0.6)]).createShader(Rect.fromLTWH(0,0,size.width,size.height))..style = PaintingStyle.stroke..strokeWidth = 3..strokeCap = StrokeCap.round;
    canvas.drawPath(path, curvePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}