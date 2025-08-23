import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../ffi/audio_engine.dart';

class AudioPanel extends StatefulWidget {
  const AudioPanel({super.key});
  @override State<AudioPanel> createState()=>_AudioPanelState();
}

class _AudioPanelState extends State<AudioPanel>{
  final engine = AudioEngineFFI();
  bool running=false;
  int oversample=2;
  bool dither=true, noiseShape=true;
  int powerMode=0; // 0 AB, 1 H
  double stereo=0.2, exciterAmt=0.2, nrStrength=0.3;
  bool exciter=true, nr=true;
  List<double> gains = List.filled(10,0);
  List<double> qs = List.filled(10,1.0);
  final freqs=[32.0,64,125,250,500,1000,2000,4000,8000,16000];

  List<String> devices=[];
  int selDev=-1;

  @override
  void initState(){
    super.initState();
    _loadPrefs();
    devices = engine.listOutputDevices();
  }

  Future<void> _loadPrefs() async{
    final sp = await SharedPreferences.getInstance();
    powerMode = sp.getInt('power')??0;
    oversample = sp.getInt('over')??2;
    dither = sp.getBool('dither')??true;
    noiseShape = sp.getBool('nshape')??true;
    stereo = sp.getDouble('stereo')??0.2;
    exciter = sp.getBool('exc')??true; exciterAmt=sp.getDouble('excAmt')??0.2;
    nr = sp.getBool('nr')??true; nrStrength=sp.getDouble('nrStr')??0.3;
    gains = List<double>.from(sp.getStringList('gains')?.map(double.parse)??List.filled(10,0));
    qs    = List<double>.from(sp.getStringList('qs')?.map(double.parse)??List.filled(10,1.0));
    setState((){});
  }

  Future<void> _savePrefs() async{
    final sp = await SharedPreferences.getInstance();
    await sp.setInt('power', powerMode);
    await sp.setInt('over', oversample);
    await sp.setBool('dither', dither);
    await sp.setBool('nshape', noiseShape);
    await sp.setDouble('stereo', stereo);
    await sp.setBool('exc', exciter); await sp.setDouble('excAmt', exciterAmt);
    await sp.setBool('nr', nr); await sp.setDouble('nrStr', nrStrength);
    await sp.setStringList('gains', gains.map((e)=>e.toString()).toList());
    await sp.setStringList('qs', qs.map((e)=>e.toString()).toList());
  }

  Future<void> _toggle() async{
    setState(()=>running=!running);
    if(running){
      if(selDev>=0) engine.setDeviceIndex(selDev);
      engine.setPowerMode(powerMode);
      engine.setOversample(oversample);
      engine.setDither(dither: dither, noiseShaping: noiseShape);
      engine.setStereoWidth(stereo);
      engine.setNoiseReduction(enabled: nr, strength: nrStrength);
      engine.setExciter(enabled: exciter, amount: exciterAmt);
      for(int i=0;i<10;i++){
        engine.setEqBand(i, freq: freqs[i], gainDb: gains[i], q: qs[i]);
      }
      engine.start(sampleRate: 48000, blockSize: 256);
      _savePrefs();
    } else {
      engine.stop();
    }
  }

  @override
  Widget build(BuildContext context){
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _card(
          title: "Çıkış Cihazı",
          child: Row(children: [
            Expanded(child: DropdownButton<int>(
              value: selDev>=0?selDev:null,
              hint: const Text("Cihaz seç"),
              items: [for(int i=0;i<devices.length;i++) DropdownMenuItem(value:i, child: Text(devices[i]))],
              onChanged: running?null:(v){ setState(()=>selDev=v??-1); },
            )),
            const SizedBox(width:12),
            FilledButton(
              onPressed: _toggle,
              child: Text(running ? "Durdur" : "Başlat"),
            )
          ]),
        ),
        _card(
          title: "Güç Modu & Örnekleme",
          child: Column(children: [
            Row(children:[
              const Text("Power Mode: "),
              const SizedBox(width:8),
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value:0,label:Text("Class AB")),
                  ButtonSegment(value:1,label:Text("Class H")),
                ],
                selected: {powerMode},
                onSelectionChanged: (s){ setState(()=>powerMode=s.first); if(running) engine.setPowerMode(powerMode); _savePrefs(); },
              ),
            ]),
            const SizedBox(height:8),
            Row(children:[
              const Text("Oversampling"),
              const SizedBox(width:8),
              DropdownButton<int>(
                value: oversample,
                items: const [
                  DropdownMenuItem(value:1, child: Text("x1")),
                  DropdownMenuItem(value:2, child: Text("x2")),
                  DropdownMenuItem(value:4, child: Text("x4")),
                ],
                onChanged: (v){ setState(()=>oversample=v??1); if(running) engine.setOversample(oversample); _savePrefs(); },
              ),
              const Spacer(),
              const Text("Dither"), Switch(value:dither,onChanged:(v){ setState(()=>dither=v); if(running) engine.setDither(dither:dither, noiseShaping: noiseShape); _savePrefs(); }),
              const SizedBox(width:8),
              const Text("Noise shaping"), Switch(value:noiseShape,onChanged:(v){ setState(()=>noiseShape=v); if(running) engine.setDither(dither:dither, noiseShaping: noiseShape); _savePrefs(); }),
            ])
          ]),
        ),
        _card(
          title: "Stereo Genişletme",
          child: _slider("Width", stereo, (v){ setState(()=>stereo=v); if(running) engine.setStereoWidth(v); _savePrefs();}),
        ),
        _card(
          title: "Reverb",
          child: Column(children:[
            _slider("Mix", 0.12, (v)=>engine.setReverb(mix:v, preDelay:0, decay:1.3, damping:0.2), valueOverride: null),
          ]),
        ),
        _card(
          title: "Noise Reduction & DSEE Exciter",
          child: Column(children:[
            Row(children:[
              const Text("NR"), Switch(value:nr,onChanged:(v){ setState(()=>nr=v); if(running) engine.setNoiseReduction(enabled:nr,strength:nrStrength); _savePrefs(); }),
              Expanded(child:_slider("Strength", nrStrength, (v){ setState(()=>nrStrength=v); if(running) engine.setNoiseReduction(enabled:nr,strength:v); _savePrefs(); })),
            ]),
            Row(children:[
              const Text("Exciter"), Switch(value:exciter,onChanged:(v){ setState(()=>exciter=v); if(running) engine.setExciter(enabled:exciter,amount:exciterAmt); _savePrefs(); }),
              Expanded(child:_slider("Amount", exciterAmt, (v){ setState(()=>exciterAmt=v); if(running) engine.setExciter(enabled:exciter,amount:v); _savePrefs(); })),
            ]),
          ]),
        ),
        _card(
          title: "10-Bant EQ (Gain & Q)",
          child: Column(
            children: List.generate(10, (i)=>Row(children:[
              SizedBox(width:64, child: Text("${freqs[i].toInt()} Hz")),
              Expanded(child:_slider("Gain", gains[i], (v){ setState(()=>gains[i]=v); if(running) engine.setEqBand(i, freq: freqs[i], gainDb: v, q: qs[i]); _savePrefs(); }, min:-12,max:12)),
              const SizedBox(width:8),
              Expanded(child:_slider("Q", qs[i], (v){ setState(()=>qs[i]=v); if(running) engine.setEqBand(i, freq: freqs[i], gainDb: gains[i], q: v); _savePrefs(); }, min:0.3,max:5)),
            ])),
          ),
        ),
      ],
    );
  }

  Widget _card({required String title, required Widget child}){
    return Container(
      margin: const EdgeInsets.only(bottom:16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[Colors.white, Color(0xFFF5F5F5)]),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black12, blurRadius:18, offset: Offset(0,4))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children:[
        Text(title, style: const TextStyle(fontSize:16,fontWeight:FontWeight.w600,color: Color(0xFF2D2D2D))),
        const SizedBox(height:12),
        child
      ]),
    );
  }

  Widget _slider(String label, double value, void Function(double) onChanged,
      {double min=0, double max=1, double? valueOverride}){
    final v = valueOverride ?? value;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children:[
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children:[
        Text(label),
        Text(v.toStringAsFixed(2), style: const TextStyle(color: Color(0xFF8B7355))),
      ]),
      Slider(
        value: v, min: min, max: max,
        onChanged: (x){ onChanged(x); },
      ),
    ]);
  }
}
