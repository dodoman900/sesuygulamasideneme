import 'dart:ffi' as ffi;
import 'dart:io';
import 'package:ffi/ffi.dart';

class _S {
  static const start='ae_start', stop='ae_stop';
  static const setEq='ae_set_eq', setStereo='ae_set_stereo_width';
  static const setReverb='ae_set_reverb', setNR='ae_set_nr';
  static const setExciter='ae_set_exciter', setOver='ae_set_oversample';
  static const setDither='ae_set_dither', setPower='ae_set_power';
  static const devCount='ae_get_device_count', devName='ae_get_device_name', setDev='ae_set_device_index';
}

typedef _I = ffi.Int32; typedef _F = ffi.Float; typedef _B = ffi.Uint8; typedef _V = ffi.Void;

class AudioEngineFFI {
  late ffi.DynamicLibrary _lib;
  late final int Function(int,int) _start;
  late final void Function() _stop;
  late final void Function(int,double,double,double) _setEq;
  late final void Function(double) _setStereo;
  late final void Function(double,double,double,double) _setReverb;
  late final void Function(int,double) _setNR;
  late final void Function(int,double) _setExciter;
  late final void Function(int) _setOver;
  late final void Function(int,int) _setDither;
  late final void Function(int) _setPower;

  late final int Function() _devCount;
  late final int Function(int,ffi.Pointer<ffi.Uint8>,int) _devName;
  late final void Function(int) _setDevice;

  AudioEngineFFI(){
    final name = Platform.isWindows ? 'audioengine.dll'
              : Platform.isAndroid ? 'libaudioengine.so'
              : 'audioengine';
    _lib = ffi.DynamicLibrary.open(name);

    _start = _lib.lookupFunction<_I Function(_I,_I), int Function(int,int)>(_S.start);
    _stop  = _lib.lookupFunction<_V Function(), void Function()>(_S.stop);
    _setEq = _lib.lookupFunction<_V Function(_I,_F,_F,_F),
        void Function(int,double,double,double)>(_S.setEq);
    _setStereo = _lib.lookupFunction<_V Function(_F), void Function(double)>(_S.setStereo);
    _setReverb = _lib.lookupFunction<_V Function(_F,_F,_F,_F),
        void Function(double,double,double,double)>(_S.setReverb);
    _setNR = _lib.lookupFunction<_V Function(_B,_F), void Function(int,double)>(_S.setNR);
    _setExciter = _lib.lookupFunction<_V Function(_B,_F), void Function(int,double)>(_S.setExciter);
    _setOver = _lib.lookupFunction<_V Function(_I), void Function(int)>(_S.setOver);
    _setDither = _lib.lookupFunction<_V Function(_B,_B), void Function(int,int)>(_S.setDither);
    _setPower = _lib.lookupFunction<_V Function(_I), void Function(int)>(_S.setPower);

    _devCount = _lib.lookupFunction<_I Function(), int Function()>(_S.devCount);
    _devName = _lib.lookupFunction<_I Function(_I,ffi.Pointer<ffi.Uint8>,_I),
        int Function(int,ffi.Pointer<ffi.Uint8>,int)>(_S.devName);
    _setDevice = _lib.lookupFunction<_V Function(_I), void Function(int)>(_S.setDev);
  }

  int start({int sampleRate=48000, int blockSize=256}) => _start(sampleRate, blockSize);
  void stop() => _stop();

  // devices
  List<String> listOutputDevices(){
    final n = _devCount(); final buf = calloc<ffi.Uint8>(256);
    final out=<String>[];
    for (var i=0;i<n;i++){
      final len = _devName(i, buf, 256);
      out.add(String.fromCharCodes(buf.asTypedList(len)));
    }
    calloc.free(buf); return out;
  }
  void setDeviceIndex(int i)=>_setDevice(i);

  // params
  void setEqBand(int i,{required double freq,required double gainDb,required double q})
    => _setEq(i,freq,gainDb,q);
  void setStereoWidth(double w)=>_setStereo(w);
  void setReverb({required double mix,required double preDelay,required double decay,required double damping})
    => _setReverb(mix,preDelay,decay,damping);
  void setNoiseReduction({required bool enabled,required double strength})
    => _setNR(enabled?1:0,strength);
  void setExciter({required bool enabled,required double amount})
    => _setExciter(enabled?1:0,amount);
  void setOversample(int f)=>_setOver(f);
  void setDither({required bool dither,required bool noiseShaping})
    => _setDither(dither?1:0, noiseShaping?1:0);
  void setPowerMode(int mode)=>_setPower(mode); // 0 AB, 1 H
}
