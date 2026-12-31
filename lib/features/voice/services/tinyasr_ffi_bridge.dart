import 'dart:ffi' as ffi;
import 'dart:io' show File, Platform;
import 'dart:typed_data';
import 'package:ffi/ffi.dart';
import 'package:path/path.dart' as p;

typedef _PinBigCoresNative = ffi.Int32 Function();
typedef _PinBigCoresDart = int Function();

typedef _VersionNative = ffi.Uint32 Function();
typedef _VersionDart = int Function();

typedef _LoadFileNative = ffi.Pointer<ffi.Void> Function(
  ffi.Pointer<Utf8> asrPath,
  ffi.Pointer<Utf8> vadPath,
  ffi.Pointer<Utf8> err,
  ffi.Size errLen,
);
typedef _LoadFileDart = ffi.Pointer<ffi.Void> Function(
  ffi.Pointer<Utf8> asrPath,
  ffi.Pointer<Utf8> vadPath,
  ffi.Pointer<Utf8> err,
  int errLen,
);

typedef _SetParaFileNative = ffi.Int32 Function(
  ffi.Pointer<ffi.Void> model,
  ffi.Pointer<Utf8> paraPath,
  ffi.Pointer<Utf8> err,
  ffi.Size errLen,
);
typedef _SetParaFileDart = int Function(
  ffi.Pointer<ffi.Void> model,
  ffi.Pointer<Utf8> paraPath,
  ffi.Pointer<Utf8> err,
  int errLen,
);

typedef _FreePtrNative = ffi.Void Function(ffi.Pointer<ffi.Void> ptr);
typedef _FreePtrDart = void Function(ffi.Pointer<ffi.Void> ptr);

typedef _SetThreadsNative = ffi.Void Function(
  ffi.Pointer<ffi.Void> ptr,
  ffi.Uint32 threads,
);
typedef _SetThreadsDart = void Function(
  ffi.Pointer<ffi.Void> ptr,
  int threads,
);

typedef _ChunkMsNative = ffi.Uint32 Function(ffi.Pointer<ffi.Void> model);
typedef _ChunkMsDart = int Function(ffi.Pointer<ffi.Void> model);

typedef _LangCountNative = ffi.Uint32 Function(ffi.Pointer<ffi.Void> model);
typedef _LangCountDart = int Function(ffi.Pointer<ffi.Void> model);

typedef _LangAtNative = ffi.Pointer<Utf8> Function(
  ffi.Pointer<ffi.Void> model,
  ffi.Uint32 index,
);
typedef _LangAtDart = ffi.Pointer<Utf8> Function(
  ffi.Pointer<ffi.Void> model,
  int index,
);

typedef _SessionNewNative = ffi.Pointer<ffi.Void> Function(
  ffi.Pointer<ffi.Void> model,
  ffi.Pointer<Utf8> lang,
  ffi.Pointer<ffi.Void> clock,
  ffi.Uint32 beam,
  ffi.Int32 lowCpu,
  ffi.Pointer<Utf8> err,
  ffi.Size errLen,
);
typedef _SessionNewDart = ffi.Pointer<ffi.Void> Function(
  ffi.Pointer<ffi.Void> model,
  ffi.Pointer<Utf8> lang,
  ffi.Pointer<ffi.Void> clock,
  int beam,
  int lowCpu,
  ffi.Pointer<Utf8> err,
  int errLen,
);

typedef _SessionPushNative = ffi.Pointer<Utf8> Function(
  ffi.Pointer<ffi.Void> session,
  ffi.Pointer<ffi.Float> pcm,
  ffi.Size sampleCount,
);
typedef _SessionPushDart = ffi.Pointer<Utf8> Function(
  ffi.Pointer<ffi.Void> session,
  ffi.Pointer<ffi.Float> pcm,
  int sampleCount,
);

typedef _SessionFinishNative = ffi.Pointer<Utf8> Function(
  ffi.Pointer<ffi.Void> session,
);
typedef _SessionFinishDart = ffi.Pointer<Utf8> Function(
  ffi.Pointer<ffi.Void> session,
);

typedef _SessionSetContextNative = ffi.Void Function(
  ffi.Pointer<ffi.Void> session,
  ffi.Pointer<Utf8> title,
  ffi.Pointer<Utf8> description,
  ffi.Pointer<Utf8> caption,
  ffi.Float score,
);
typedef _SessionSetContextDart = void Function(
  ffi.Pointer<ffi.Void> session,
  ffi.Pointer<Utf8> title,
  ffi.Pointer<Utf8> description,
  ffi.Pointer<Utf8> caption,
  double score,
);

typedef _LidLoadFileNative = ffi.Pointer<ffi.Void> Function(
  ffi.Pointer<Utf8> path,
);
typedef _LidLoadFileDart = ffi.Pointer<ffi.Void> Function(
  ffi.Pointer<Utf8> path,
);

typedef _LidSetVadFileNative = ffi.Int32 Function(
  ffi.Pointer<ffi.Void> handle,
  ffi.Pointer<Utf8> vadPath,
);
typedef _LidSetVadFileDart = int Function(
  ffi.Pointer<ffi.Void> handle,
  ffi.Pointer<Utf8> vadPath,
);

typedef _LidDetectNative = ffi.Int32 Function(
  ffi.Pointer<ffi.Void> handle,
  ffi.Pointer<ffi.Float> audio,
  ffi.Size sampleCount,
  ffi.Pointer<Utf8> candidates,
  ffi.Pointer<Utf8> langOut,
  ffi.Size langLen,
  ffi.Pointer<ffi.Float> pOut,
);
typedef _LidDetectDart = int Function(
  ffi.Pointer<ffi.Void> handle,
  ffi.Pointer<ffi.Float> audio,
  int sampleCount,
  ffi.Pointer<Utf8> candidates,
  ffi.Pointer<Utf8> langOut,
  int langLen,
  ffi.Pointer<ffi.Float> pOut,
);

class TinyAsrLoadException implements Exception {
  final String message;
  const TinyAsrLoadException(this.message);

  @override
  String toString() => message;
}

class TinyLidDetectionResult {
  final String language;
  final double probability;

  const TinyLidDetectionResult({
    required this.language,
    required this.probability,
  });
}

/// Lazy FFI bindings to `libtinyasr_ffi` (`native/tinyasr_ffi`).
///
/// The dynamic library is NEVER opened until a voice feature actually loads it,
/// keeping startup overhead and RAM usage at zero when the module is disabled.
class TinyAsrFfiBridge {
  static bool? _cachedSupport;
  static String? _libraryPathOverride;

  final ffi.DynamicLibrary _lib;

  late final _PinBigCoresDart _pinBigCores =
      _lib.lookupFunction<_PinBigCoresNative, _PinBigCoresDart>('ea_tinyasr_pin_big_cores');
  late final _VersionDart _version =
      _lib.lookupFunction<_VersionNative, _VersionDart>('ea_tinyasr_version');
  late final _LoadFileDart _loadFile =
      _lib.lookupFunction<_LoadFileNative, _LoadFileDart>('ea_tinyasr_load_file');
  late final _SetParaFileDart _setParaFile =
      _lib.lookupFunction<_SetParaFileNative, _SetParaFileDart>('ea_tinyasr_set_para_file');
  late final _FreePtrDart _freeModel =
      _lib.lookupFunction<_FreePtrNative, _FreePtrDart>('ea_tinyasr_free');
  late final _SetThreadsDart _setThreads =
      _lib.lookupFunction<_SetThreadsNative, _SetThreadsDart>('ea_tinyasr_set_threads');
  late final _ChunkMsDart _chunkMs =
      _lib.lookupFunction<_ChunkMsNative, _ChunkMsDart>('ea_tinyasr_chunk_ms');
  late final _LangCountDart _langCount =
      _lib.lookupFunction<_LangCountNative, _LangCountDart>('ea_tinyasr_lang_count');
  late final _LangAtDart _langAt =
      _lib.lookupFunction<_LangAtNative, _LangAtDart>('ea_tinyasr_lang');
  late final _SessionNewDart _sessionNew =
      _lib.lookupFunction<_SessionNewNative, _SessionNewDart>('ea_tinyasr_session_new');
  late final _SessionPushDart _sessionPush =
      _lib.lookupFunction<_SessionPushNative, _SessionPushDart>('ea_tinyasr_session_push');
  late final _SessionFinishDart _sessionFinish =
      _lib.lookupFunction<_SessionFinishNative, _SessionFinishDart>('ea_tinyasr_session_finish');
  late final _SessionSetContextDart _sessionSetContext =
      _lib.lookupFunction<_SessionSetContextNative, _SessionSetContextDart>(
    'ea_tinyasr_session_set_context',
  );
  late final _FreePtrDart _freeSession =
      _lib.lookupFunction<_FreePtrNative, _FreePtrDart>('ea_tinyasr_session_free');

  late final _LidLoadFileDart _lidLoadFile =
      _lib.lookupFunction<_LidLoadFileNative, _LidLoadFileDart>('ea_tinylid_load_file');
  late final _FreePtrDart _lidFree =
      _lib.lookupFunction<_FreePtrNative, _FreePtrDart>('ea_tinylid_free');
  late final _SetThreadsDart _lidSetThreads =
      _lib.lookupFunction<_SetThreadsNative, _SetThreadsDart>('ea_tinylid_set_threads');
  late final _LidSetVadFileDart _lidSetVadFile =
      _lib.lookupFunction<_LidSetVadFileNative, _LidSetVadFileDart>('ea_tinylid_set_vad_file');
  late final _LidDetectDart _lidDetect =
      _lib.lookupFunction<_LidDetectNative, _LidDetectDart>('ea_tinylid_detect');

  TinyAsrFfiBridge._(this._lib);

  static TinyAsrFfiBridge open({String? libraryPath}) {
    final override = libraryPath ?? _libraryPathOverride;
    if (override != null && override.isNotEmpty) {
      return TinyAsrFfiBridge._(ffi.DynamicLibrary.open(override));
    }
    if (Platform.isAndroid) {
      return TinyAsrFfiBridge._(ffi.DynamicLibrary.open('libtinyasr_ffi.so'));
    }
    if (Platform.isIOS) {
      return TinyAsrFfiBridge._(ffi.DynamicLibrary.process());
    }
    if (Platform.isMacOS) {
      final candidate = p.join('build', 'native', 'libtinyasr_ffi.dylib');
      if (File(candidate).existsSync()) {
        return TinyAsrFfiBridge._(ffi.DynamicLibrary.open(candidate));
      }
      return TinyAsrFfiBridge._(ffi.DynamicLibrary.open('libtinyasr_ffi.dylib'));
    }
    if (Platform.isLinux) {
      final candidate = p.join('build', 'native', 'libtinyasr_ffi.so');
      if (File(candidate).existsSync()) {
        return TinyAsrFfiBridge._(ffi.DynamicLibrary.open(candidate));
      }
      return TinyAsrFfiBridge._(ffi.DynamicLibrary.open('libtinyasr_ffi.so'));
    }
    throw UnsupportedError('TinyASR native library is not available on this platform.');
  }

  /// Checks whether the native TinyASR library is available on this device.
  /// On Android, returns `true` if `libtinyasr_ffi.so` is loadable; never throws.
  static bool get isSupported {
    if (_cachedSupport != null) return _cachedSupport!;
    try {
      if (!Platform.isAndroid && !Platform.isMacOS && !Platform.isLinux) {
        _cachedSupport = false;
        return false;
      }
      final bridge = open();
      final ok = bridge.version() >= 10;
      _cachedSupport = ok;
      return ok;
    } catch (_) {
      _cachedSupport = false;
      return false;
    }
  }

  static void setLibraryPathForTesting(String? path) {
    _libraryPathOverride = path;
    _cachedSupport = null;
  }

  int pinBigCores() => _pinBigCores();
  int version() => _version();

  ffi.Pointer<ffi.Void> loadModelFile(String asrPath, String vadPath) {
    final asrPtr = asrPath.toNativeUtf8();
    final vadPtr = vadPath.toNativeUtf8();
    final errBuf = calloc<ffi.Uint8>(512);
    try {
      final model = _loadFile(asrPtr, vadPtr, errBuf.cast<Utf8>(), 512);
      if (model == ffi.nullptr) {
        final msg = _readCString(errBuf.cast<Utf8>(), 512);
        throw TinyAsrLoadException(
          msg.isNotEmpty ? msg : 'Could not load offline voice model.',
        );
      }
      return model;
    } finally {
      calloc.free(asrPtr);
      calloc.free(vadPtr);
      calloc.free(errBuf);
    }
  }

  bool setParagraphModelFile(ffi.Pointer<ffi.Void> model, String? paraPath) {
    final pathPtr = (paraPath != null && paraPath.isNotEmpty)
        ? paraPath.toNativeUtf8()
        : ffi.nullptr;
    final errBuf = calloc<ffi.Uint8>(256);
    try {
      return _setParaFile(model, pathPtr, errBuf.cast<Utf8>(), 256) == 1;
    } finally {
      if (pathPtr != ffi.nullptr) calloc.free(pathPtr);
      calloc.free(errBuf);
    }
  }

  void setModelThreads(ffi.Pointer<ffi.Void> model, int threads) {
    _setThreads(model, threads.clamp(1, 4));
  }

  void freeModel(ffi.Pointer<ffi.Void> model) {
    if (model != ffi.nullptr) {
      _freeModel(model);
    }
  }

  int chunkMs(ffi.Pointer<ffi.Void> model) => _chunkMs(model);

  List<String> modelLanguages(ffi.Pointer<ffi.Void> model) {
    if (model == ffi.nullptr) return const [];
    final count = _langCount(model);
    final out = <String>[];
    for (var i = 0; i < count; i++) {
      final ptr = _langAt(model, i);
      if (ptr != ffi.nullptr) {
        out.add(ptr.toDartString());
      }
    }
    return out;
  }

  ffi.Pointer<ffi.Void> startSession(
    ffi.Pointer<ffi.Void> model,
    String language, {
    int beam = 4,
    bool lowCpu = false,
  }) {
    final langPtr = language.toNativeUtf8();
    final errBuf = calloc<ffi.Uint8>(512);
    try {
      final session = _sessionNew(
        model,
        langPtr,
        ffi.nullptr,
        beam,
        lowCpu ? 1 : 0,
        errBuf.cast<Utf8>(),
        512,
      );
      if (session == ffi.nullptr) {
        final msg = _readCString(errBuf.cast<Utf8>(), 512);
        throw TinyAsrLoadException(
          msg.isNotEmpty ? msg : 'Could not start voice session for "$language".',
        );
      }
      return session;
    } finally {
      calloc.free(langPtr);
      calloc.free(errBuf);
    }
  }

  void setSessionContext(
    ffi.Pointer<ffi.Void> session, {
    String? title,
    String? description,
    String? caption,
    double score = 1.5,
  }) {
    if (session == ffi.nullptr) return;
    final tPtr = (title != null && title.isNotEmpty) ? title.toNativeUtf8() : ffi.nullptr;
    final dPtr = (description != null && description.isNotEmpty)
        ? description.toNativeUtf8()
        : ffi.nullptr;
    final cPtr = (caption != null && caption.isNotEmpty) ? caption.toNativeUtf8() : ffi.nullptr;
    try {
      _sessionSetContext(session, tPtr, dPtr, cPtr, score);
    } finally {
      if (tPtr != ffi.nullptr) calloc.free(tPtr);
      if (dPtr != ffi.nullptr) calloc.free(dPtr);
      if (cPtr != ffi.nullptr) calloc.free(cPtr);
    }
  }

  String? pushAudio(ffi.Pointer<ffi.Void> session, Float32List samples) {
    if (session == ffi.nullptr || samples.isEmpty) return null;
    final ptr = calloc<ffi.Float>(samples.length);
    try {
      ptr.asTypedList(samples.length).setAll(0, samples);
      final outPtr = _sessionPush(session, ptr, samples.length);
      if (outPtr == ffi.nullptr) return null;
      return outPtr.toDartString();
    } finally {
      calloc.free(ptr);
    }
  }

  String? finishSession(ffi.Pointer<ffi.Void> session) {
    if (session == ffi.nullptr) return null;
    final outPtr = _sessionFinish(session);
    if (outPtr == ffi.nullptr) return null;
    return outPtr.toDartString();
  }

  void freeSession(ffi.Pointer<ffi.Void> session) {
    if (session != ffi.nullptr) {
      _freeSession(session);
    }
  }

  ffi.Pointer<ffi.Void> loadLidFile(String lidPath) {
    final ptr = lidPath.toNativeUtf8();
    try {
      return _lidLoadFile(ptr);
    } finally {
      calloc.free(ptr);
    }
  }

  void setLidThreads(ffi.Pointer<ffi.Void> lid, int threads) {
    if (lid != ffi.nullptr) {
      _lidSetThreads(lid, threads.clamp(1, 4));
    }
  }

  bool setLidVadFile(ffi.Pointer<ffi.Void> lid, String vadPath) {
    if (lid == ffi.nullptr) return false;
    final ptr = vadPath.toNativeUtf8();
    try {
      return _lidSetVadFile(lid, ptr) == 0;
    } finally {
      calloc.free(ptr);
    }
  }

  TinyLidDetectionResult? detectLanguage(
    ffi.Pointer<ffi.Void> lid,
    Float32List samples,
    List<String> candidates,
  ) {
    if (lid == ffi.nullptr || samples.isEmpty || candidates.isEmpty) return null;
    final pcmPtr = calloc<ffi.Float>(samples.length);
    final candPtr = candidates.join(',').toNativeUtf8();
    final langBuf = calloc<ffi.Uint8>(64);
    final probPtr = calloc<ffi.Float>(1);
    try {
      pcmPtr.asTypedList(samples.length).setAll(0, samples);
      final status = _lidDetect(
        lid,
        pcmPtr,
        samples.length,
        candPtr,
        langBuf.cast<Utf8>(),
        64,
        probPtr,
      );
      if (status != 1) return null;
      final lang = _readCString(langBuf.cast<Utf8>(), 64);
      if (lang.isEmpty) return null;
      return TinyLidDetectionResult(
        language: lang,
        probability: probPtr.value,
      );
    } finally {
      calloc.free(pcmPtr);
      calloc.free(candPtr);
      calloc.free(langBuf);
      calloc.free(probPtr);
    }
  }

  void freeLid(ffi.Pointer<ffi.Void> lid) {
    if (lid != ffi.nullptr) {
      _lidFree(lid);
    }
  }

  String _readCString(ffi.Pointer<Utf8> buf, int maxLen) {
    final bytes = buf.cast<ffi.Uint8>().asTypedList(maxLen);
    final zeroIndex = bytes.indexOf(0);
    if (zeroIndex == 0) return '';
    return buf.toDartString();
  }
}
