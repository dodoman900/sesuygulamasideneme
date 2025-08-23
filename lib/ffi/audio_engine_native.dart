// Native implementation using dart:ffi
import 'dart:ffi' as ffi;
import 'dart:io';
import 'package:ffi/ffi.dart';
import 'audio_engine_stub.dart';
export 'audio_engine_stub.dart';

class AudioEngineFFI implements AudioEngineBase {
  late final ffi.DynamicLibrary _lib;

  late final int Function(int, int) _start;
  late final void Function() _stop;

  // Dart-side call signatures
  late final void Function(int, double, double, double) _setEq;
  late final void Function(double) _setStereoWidth;
  late final void Function(double, double, double, double) _setReverb;
  late final void Function(int, double) _setNr;
  late final void Function(int, double) _setExc;
  late final void Function(int) _setOversample;
  late final void Function(int, int) _setDither;
  late final void Function(int) _setPower;
  late final int Function() _getDeviceCount;
  late final int Function(int, ffi.Pointer<ffi.Uint8>, int) _getDeviceName;
  late final void Function(int) _setDeviceIndex;

  AudioEngineFFI._();

  factory AudioEngineFFI.tryLoad(){
    final name = Platform.isWindows
        ? 'audioengine.dll'
        : Platform.isAndroid
            ? 'libaudioengine.so'
            : 'libaudioengine.so';
    final inst = AudioEngineFFI._();
    inst._lib = ffi.DynamicLibrary.open(name);
    inst._start = inst._lib.lookupFunction<ffi.Int32 Function(ffi.Int32, ffi.Int32), int Function(int,int)>('ae_start');
    inst._stop = inst._lib.lookupFunction<ffi.Void Function(), void Function()>('ae_stop');

  inst._setEq = inst._lib.lookupFunction<ffi.Void Function(ffi.Int32, ffi.Float, ffi.Float, ffi.Float), void Function(int, double, double, double)>('ae_set_eq');
  inst._setStereoWidth = inst._lib.lookupFunction<ffi.Void Function(ffi.Float), void Function(double)>('ae_set_stereo_width');
  inst._setReverb = inst._lib.lookupFunction<ffi.Void Function(ffi.Float, ffi.Float, ffi.Float, ffi.Float), void Function(double,double,double,double)>('ae_set_reverb');
  inst._setNr = inst._lib.lookupFunction<ffi.Void Function(ffi.Uint8, ffi.Float), void Function(int,double)>('ae_set_nr');
  inst._setExc = inst._lib.lookupFunction<ffi.Void Function(ffi.Uint8, ffi.Float), void Function(int,double)>('ae_set_exciter');
  inst._setOversample = inst._lib.lookupFunction<ffi.Void Function(ffi.Int32), void Function(int)>('ae_set_oversample');
  inst._setDither = inst._lib.lookupFunction<ffi.Void Function(ffi.Uint8, ffi.Uint8), void Function(int,int)>('ae_set_dither');
  inst._setPower = inst._lib.lookupFunction<ffi.Void Function(ffi.Int32), void Function(int)>('ae_set_power');

  inst._getDeviceCount = inst._lib.lookupFunction<ffi.Int32 Function(), int Function()>('ae_get_device_count');
  inst._getDeviceName = inst._lib.lookupFunction<ffi.Int32 Function(ffi.Int32, ffi.Pointer<ffi.Uint8>, ffi.Int32), int Function(int, ffi.Pointer<ffi.Uint8>, int)>('ae_get_device_name');
  inst._setDeviceIndex = inst._lib.lookupFunction<ffi.Void Function(ffi.Int32), void Function(int)>('ae_set_device_index');

    return inst;
  }

  @override
  int start({int sampleRate = 48000, int blockSize = 256}) => _start(sampleRate, blockSize);

  @override
  void stop() => _stop();

  @override
  void setEqBand(int index, {required double freq, required double gainDb, required double q}) {
    try { _setEq(index, freq.toDouble(), gainDb.toDouble(), q.toDouble()); } catch(_) {}
  }

  @override
  void setStereoWidth(double width) { try { _setStereoWidth(width.toDouble()); } catch(_) {} }

  @override
  void setReverb({required double mix, required double preDelay, required double decay, required double damping}) { try { _setReverb(mix, preDelay, decay, damping); } catch(_) {} }

  @override
  void setNoiseReduction({required bool enabled, required double strength}) { try { _setNr(enabled?1:0, strength); } catch(_) {} }

  @override
  void setExciter({required bool enabled, required double amount}) { try { _setExc(enabled?1:0, amount); } catch(_) {} }

  @override
  void setOversample(int factor) { try { _setOversample(factor); } catch(_) {} }

  @override
  void setDither({required bool dither, required bool noiseShaping}) { try { _setDither(dither?1:0, noiseShaping?1:0); } catch(_) {} }

  @override
  void setPowerMode(int mode) { try { _setPower(mode); } catch(_) {} }

  @override
  List<String> listOutputDevices(){
    try {
      final n = _getDeviceCount();
      final out = <String>[];
      final buf = calloc<ffi.Uint8>(512);
      for(int i=0;i<n;i++){
        final r = _getDeviceName(i, buf, 512);
        if(r>0){
          final bytes = buf.asTypedList(r);
          final str = String.fromCharCodes(bytes);
          out.add(str);
        } else {
          out.add('Device $i');
        }
      }
      calloc.free(buf);
      return out;
    } catch (_) {
      return [];
    }
  }

  @override
  void setDeviceIndex(int i){ try{ _setDeviceIndex(i); } catch(_) {} }
}

AudioEngineBase createAudioEngine(){
  try { return AudioEngineFFI.tryLoad(); } catch (e) { return MockAudioEngine(); }
}
