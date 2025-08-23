import 'package:flutter/foundation.dart';

abstract class AudioEngineBase {
  int start({int sampleRate = 48000, int blockSize = 256});
  void stop();
  void setEqBand(int index, {required double freq, required double gainDb, required double q});
  void setStereoWidth(double width);
  void setReverb({required double mix, required double preDelay, required double decay, required double damping});
  void setNoiseReduction({required bool enabled, required double strength});
  void setExciter({required bool enabled, required double amount});
  void setOversample(int factor);
  void setDither({required bool dither, required bool noiseShaping});
  void setPowerMode(int mode);
  List<String> listOutputDevices();
  void setDeviceIndex(int i);
}

class MockAudioEngine implements AudioEngineBase {
  bool running = false;
  final List<double> eqGains = List.filled(10, 0.0);

  @override
  int start({int sampleRate = 48000, int blockSize = 256}) {
    running = true;
    debugPrint('MockAudioEngine started: $sampleRate @ $blockSize');
    return 0;
  }

  @override
  void stop() {
    running = false;
    debugPrint('MockAudioEngine stopped');
  }

  @override
  void setEqBand(int index, {required double freq, required double gainDb, required double q}) {
    if (index >= 0 && index < eqGains.length) eqGains[index] = gainDb;
    debugPrint('Mock setEqBand $index f=$freq g=$gainDb q=$q');
  }

  @override
  void setStereoWidth(double width) => debugPrint('Mock stereo width $width');

  @override
  void setReverb({required double mix, required double preDelay, required double decay, required double damping}) =>
      debugPrint('Mock reverb mix=$mix pre=$preDelay decay=$decay dam=$damping');

  @override
  void setNoiseReduction({required bool enabled, required double strength}) =>
      debugPrint('Mock NR enabled=$enabled strength=$strength');

  @override
  void setExciter({required bool enabled, required double amount}) =>
      debugPrint('Mock exciter enabled=$enabled amt=$amount');

  @override
  void setOversample(int factor) => debugPrint('Mock oversample $factor');

  @override
  void setDither({required bool dither, required bool noiseShaping}) =>
      debugPrint('Mock dither d=$dither ns=$noiseShaping');

  @override
  void setPowerMode(int mode) => debugPrint('Mock power mode $mode');

  @override
  List<String> listOutputDevices() => ['Default Device (mock)', 'HD Audio (mock)'];

  @override
  void setDeviceIndex(int i) => debugPrint('Mock set device $i');
}

AudioEngineBase createAudioEngine() => MockAudioEngine();
