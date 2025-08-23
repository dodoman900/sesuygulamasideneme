import 'dart:ffi' as ffi;
import 'dart:io';
import 'package:ffi/ffi.dart';

class _Symbols {
  static const start = 'ae_start';
  static const stop = 'ae_stop';
  static const setEq = 'ae_set_eq';
  static const setStereo = 'ae_set_stereo_width';
  static const setReverb = 'ae_set_reverb';
  static const setNR = 'ae_set_nr';
  static const setExciter = 'ae_set_exciter';
  static const setOver = 'ae_set_oversample';
  static const setDither = 'ae_set_dither';
  static const setPower = 'ae_set_power';
  static const devCount = 'ae_get_device_count';
  static const devName = 'ae_get_device_name';
  static const setDevice = 'ae_set_device_index';
}

class AudioEngineFFI {
  late final ffi.DynamicLibrary _lib;

  // Native bindings (private)
  late final int Function() _getDeviceCount;
  late final int Function(int, ffi.Pointer<ffi.Uint8>, int) _getDeviceName;
  late final void Function(int) _setDeviceIndex;

  late final int Function(int, int) _start;
  late final void Function() _stop;

  late final void Function(int, double, double, double) _setEq;
  late final void Function(double) _setStereoWidth;
  late final void Function(double, double, double, double) _setReverb;
  late final void Function(int, double) _setNR;
  late final void Function(int, double) _setExciter;
  late final void Function(int) _setOversample;
  late final void Function(int, int) _setDither;
  late final void Function(int) _setPower;

  AudioEngineFFI() {
    final name = Platform.isWindows
        ? 'audioengine.dll'
        : Platform.isAndroid
            ? 'libaudioengine.so'
            : Platform.isMacOS
                ? 'libaudioengine.dylib'
                : 'libaudioengine.so';
    try {
      _lib = ffi.DynamicLibrary.open(name);
    } catch (e) {
      throw Exception('Failed to open native library "$name": $e');
    }

    // --- Bindings ---
    _getDeviceCount = _lib.lookupFunction<ffi.Int32 Function(), int Function()>(_Symbols.devCount);

    _getDeviceName = _lib.lookupFunction<
        ffi.Int32 Function(ffi.Int32, ffi.Pointer<ffi.Uint8>, ffi.Int32),
        int Function(int, ffi.Pointer<ffi.Uint8>, int)>(_Symbols.devName);

    _setDeviceIndex = _lib.lookupFunction<ffi.Void Function(ffi.Int32), void Function(int)>(_Symbols.setDevice);

    _start = _lib.lookupFunction<ffi.Int32 Function(ffi.Int32, ffi.Int32), int Function(int, int)>(_Symbols.start);
    _stop = _lib.lookupFunction<ffi.Void Function(), void Function()>(_Symbols.stop);

    _setEq = _lib.lookupFunction<
        ffi.Void Function(ffi.Int32, ffi.Float, ffi.Float, ffi.Float),
        void Function(int, double, double, double)>(_Symbols.setEq);

    _setStereoWidth = _lib.lookupFunction<ffi.Void Function(ffi.Float), void Function(double)>(_Symbols.setStereo);

    _setReverb = _lib.lookupFunction<
        ffi.Void Function(ffi.Float, ffi.Float, ffi.Float, ffi.Float),
        void Function(double, double, double, double)>(_Symbols.setReverb);

    _setNR = _lib.lookupFunction<ffi.Void Function(ffi.Uint8, ffi.Float), void Function(int, double)>(_Symbols.setNR);

    _setExciter = _lib.lookupFunction<ffi.Void Function(ffi.Uint8, ffi.Float), void Function(int, double)>(_Symbols.setExciter);

    _setOversample = _lib.lookupFunction<ffi.Void Function(ffi.Int32), void Function(int)>(_Symbols.setOver);

    _setDither = _lib.lookupFunction<ffi.Void Function(ffi.Uint8, ffi.Uint8), void Function(int, int)>(_Symbols.setDither);

    _setPower = _lib.lookupFunction<ffi.Void Function(ffi.Int32), void Function(int)>(_Symbols.setPower);
  }

  // ---- Public API ----
  int start({int sampleRate = 48000, int blockSize = 256}) => _start(sampleRate, blockSize);

  void stop() => _stop();

  void setEqBand(int index, {required double freq, required double gainDb, required double q}) =>
      _setEq(index, freq, gainDb, q);

  void setStereoWidth(double width) => _setStereoWidth(width);

  void setReverb({required double mix, required double preDelay, required double decay, required double damping}) =>
      _setReverb(mix, preDelay, decay, damping);

  void setNoiseReduction({required bool enabled, required double strength}) => _setNR(enabled ? 1 : 0, strength);

  void setExciter({required bool enabled, required double amount}) => _setExciter(enabled ? 1 : 0, amount);

  void setOversample(int factor) => _setOversample(factor);

  void setDither({required bool dither, required bool noiseShaping}) =>
      _setDither(dither ? 1 : 0, noiseShaping ? 1 : 0);

  /// 0 = Class AB (quality), 1 = Class H (power saving)
  void setPowerMode(int mode) => _setPower(mode);

  List<String> listOutputDevices() {
    final n = _getDeviceCount();
    final out = <String>[];
    if (n <= 0) return out;
    final buf = calloc<ffi.Uint8>(1024);
    try {
      for (var i = 0; i < n; i++) {
        final len = _getDeviceName(i, buf, 1024);
        if (len > 0) {
          out.add(String.fromCharCodes(buf.asTypedList(len)));
        }
      }
    } finally {
      calloc.free(buf);
    }
    return out;
  }

  void setDeviceIndex(int i) => _setDeviceIndex(i);
}
