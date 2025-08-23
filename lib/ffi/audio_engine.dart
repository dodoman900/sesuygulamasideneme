// Conditional export: use native FFI implementation on IO platforms, stub on web.
export 'audio_engine_stub.dart'
  if (dart.library.ffi) 'audio_engine_native.dart';
