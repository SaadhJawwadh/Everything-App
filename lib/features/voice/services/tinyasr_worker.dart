import 'dart:async';
import 'dart:ffi' as ffi;
import 'dart:isolate';
import 'dart:typed_data';
import '../data/voice_model_catalog.dart';
import 'tinyasr_ffi_bridge.dart';
import 'tinyasr_transcript_assembler.dart';

class TinyAsrWorkerEvent {
  final String type; // 'ready' | 'listening' | 'transcript' | 'languageDetected' | 'finished' | 'error'
  final String? committedText;
  final String? partialText;
  final String? fullText;
  final String? language;
  final String? error;

  const TinyAsrWorkerEvent({
    required this.type,
    this.committedText,
    this.partialText,
    this.fullText,
    this.language,
    this.error,
  });
}

/// Manages a long-lived background [Isolate] hosting `TinyAsrFfiBridge` so
/// model loading, VAD, language detection, and streaming inference never block
/// the Flutter UI thread.
class TinyAsrWorker {
  Isolate? _isolate;
  SendPort? _commandPort;
  ReceivePort? _eventPort;
  final StreamController<TinyAsrWorkerEvent> _events =
      StreamController<TinyAsrWorkerEvent>.broadcast();

  Stream<TinyAsrWorkerEvent> get events => _events.stream;
  bool get isRunning => _commandPort != null;

  Future<void> _ensureStarted() async {
    if (_commandPort != null) return;
    final readyCompleter = Completer<SendPort>();
    final port = ReceivePort();
    _eventPort = port;

    port.listen((message) {
      if (message is SendPort) {
        if (!readyCompleter.isCompleted) {
          readyCompleter.complete(message);
        }
        return;
      }
      if (message is Map) {
        _events.add(
          TinyAsrWorkerEvent(
            type: message['type'] as String? ?? 'error',
            committedText: message['committed'] as String?,
            partialText: message['partial'] as String?,
            fullText: message['full'] as String?,
            language: message['language'] as String?,
            error: message['error'] as String?,
          ),
        );
      }
    });

    _isolate = await Isolate.spawn(_workerMain, port.sendPort);
    _commandPort = await readyCompleter.future;
  }

  Future<void> startSession({
    required Map<String, String> packPathsById,
    required String vadPath,
    String? paraPath,
    String? lidPath,
    required String requestedLanguage,
    required List<String> candidateLanguages,
    String? contextTitle,
    String? contextDescription,
  }) async {
    await _ensureStarted();
    _commandPort?.send({
      'cmd': 'start',
      'packPathsById': packPathsById,
      'vadPath': vadPath,
      'paraPath': paraPath,
      'lidPath': lidPath,
      'language': requestedLanguage,
      'candidates': candidateLanguages,
      'contextTitle': contextTitle,
      'contextDescription': contextDescription,
    });
  }

  void pushAudio(Uint8List float32PcmBytes) {
    if (_commandPort == null || float32PcmBytes.isEmpty) return;
    _commandPort!.send({
      'cmd': 'audio',
      'pcm': TransferableTypedData.fromList([float32PcmBytes]),
    });
  }

  void finishSession() {
    _commandPort?.send({'cmd': 'finish'});
  }

  void cancelSession() {
    _commandPort?.send({'cmd': 'cancel'});
  }

  void evictCachedModels() {
    _commandPort?.send({'cmd': 'evict'});
  }

  Future<void> dispose() async {
    final port = _commandPort;
    _commandPort = null;
    port?.send({'cmd': 'dispose'});
    _eventPort?.close();
    _eventPort = null;
    _isolate?.kill(priority: Isolate.beforeNextEvent);
    _isolate = null;
    await _events.close();
  }
}

void _workerMain(SendPort mainPort) {
  final commandPort = ReceivePort();
  mainPort.send(commandPort.sendPort);

  TinyAsrFfiBridge? bridge;
  ffi.Pointer<ffi.Void> loadedModel = ffi.nullptr;
  String? loadedPackPath;
  String? loadedParaPath;
  ffi.Pointer<ffi.Void> loadedLid = ffi.nullptr;
  String? loadedLidPath;
  ffi.Pointer<ffi.Void> activeSession = ffi.nullptr;

  final assembler = TinyAsrTranscriptAssembler();
  int workerThreads = 2;

  // Auto-language detection buffering state
  bool awaitingAutoDetect = false;
  final List<double> autoDetectBuffer = [];
  Map<String, String> activePackPaths = const {};
  String activeVadPath = '';
  String? activeParaPath;
  String? activeLidPath;
  List<String> activeCandidates = const [];
  String? activeContextTitle;
  String? activeContextDesc;
  const int autoDetectTargetSamples = 16000 * 2; // ~2 seconds of speech

  TinyAsrFfiBridge ensureBridge() {
    if (bridge != null) return bridge!;
    final opened = TinyAsrFfiBridge.open();
    workerThreads = opened.pinBigCores();
    bridge = opened;
    return opened;
  }

  void freeActiveSession() {
    if (activeSession != ffi.nullptr && bridge != null) {
      bridge!.freeSession(activeSession);
      activeSession = ffi.nullptr;
    }
  }

  void freeLoadedModel() {
    freeActiveSession();
    if (loadedModel != ffi.nullptr && bridge != null) {
      bridge!.freeModel(loadedModel);
      loadedModel = ffi.nullptr;
      loadedPackPath = null;
      loadedParaPath = null;
    }
  }

  void freeLoadedLid() {
    if (loadedLid != ffi.nullptr && bridge != null) {
      bridge!.freeLid(loadedLid);
      loadedLid = ffi.nullptr;
      loadedLidPath = null;
    }
  }

  void emitTranscript() {
    final snap = assembler.snapshot();
    mainPort.send({
      'type': 'transcript',
      'committed': snap.committedText,
      'partial': snap.partialText,
      'full': snap.fullText,
    });
  }

  void startRecognitionForLanguage(String langCode) {
    final b = ensureBridge();
    final option = VoiceModelCatalog.languageByCode(langCode);
    final packId = option?.packId;
    final packPath = packId != null ? activePackPaths[packId] : null;
    if (packPath == null || packPath.isEmpty) {
      mainPort.send({
        'type': 'error',
        'error': 'Voice model pack for "$langCode" is not installed.',
      });
      return;
    }

    if (loadedModel == ffi.nullptr ||
        loadedPackPath != packPath ||
        loadedParaPath != activeParaPath) {
      freeLoadedModel();
      loadedModel = b.loadModelFile(packPath, activeVadPath);
      b.setModelThreads(loadedModel, workerThreads);
      if (activeParaPath != null && activeParaPath!.isNotEmpty) {
        b.setParagraphModelFile(loadedModel, activeParaPath);
      }
      loadedPackPath = packPath;
      loadedParaPath = activeParaPath;
    }

    freeActiveSession();
    final canonicalLang = option?.code ?? langCode;
    activeSession = b.startSession(loadedModel, canonicalLang);
    b.setSessionContext(
      activeSession,
      title: activeContextTitle,
      description: activeContextDesc,
    );
    assembler.reset();
    mainPort.send({
      'type': 'languageDetected',
      'language': canonicalLang,
    });
  }

  void runAutoDetectAndReplay() {
    awaitingAutoDetect = false;
    final b = ensureBridge();
    String chosen = activeCandidates.isNotEmpty ? activeCandidates.first : 'en';

    if (activeLidPath != null &&
        activeLidPath!.isNotEmpty &&
        activeCandidates.length >= 2 &&
        autoDetectBuffer.isNotEmpty) {
      if (loadedLid == ffi.nullptr || loadedLidPath != activeLidPath) {
        freeLoadedLid();
        loadedLid = b.loadLidFile(activeLidPath!);
        if (loadedLid != ffi.nullptr) {
          b.setLidThreads(loadedLid, workerThreads);
          b.setLidVadFile(loadedLid, activeVadPath);
          loadedLidPath = activeLidPath;
        }
      }
      if (loadedLid != ffi.nullptr) {
        final floatBuf = Float32List.fromList(autoDetectBuffer);
        final detected = b.detectLanguage(loadedLid, floatBuf, activeCandidates);
        if (detected != null) {
          final matched = VoiceModelCatalog.languageByCode(detected.language);
          if (matched != null && activePackPaths.containsKey(matched.packId)) {
            chosen = matched.code;
          }
        }
      }
    }

    startRecognitionForLanguage(chosen);
    if (activeSession != ffi.nullptr && autoDetectBuffer.isNotEmpty) {
      final replay = Float32List.fromList(autoDetectBuffer);
      autoDetectBuffer.clear();
      final json = b.pushAudio(activeSession, replay);
      if (json != null) {
        assembler.applyEventsJson(json);
        emitTranscript();
      }
    } else {
      autoDetectBuffer.clear();
    }
  }

  commandPort.listen((message) {
    if (message is! Map) return;
    final cmd = message['cmd'] as String?;
    try {
      switch (cmd) {
        case 'start':
          freeActiveSession();
          awaitingAutoDetect = false;
          autoDetectBuffer.clear();
          activePackPaths = Map<String, String>.from(message['packPathsById'] as Map);
          activeVadPath = message['vadPath'] as String? ?? '';
          activeParaPath = message['paraPath'] as String?;
          activeLidPath = message['lidPath'] as String?;
          activeCandidates = List<String>.from(message['candidates'] as List? ?? const []);
          activeContextTitle = message['contextTitle'] as String?;
          activeContextDesc = message['contextDescription'] as String?;
          final requested = message['language'] as String? ?? 'auto';

          ensureBridge();
          if (requested == 'auto' &&
              activeCandidates.length >= 2 &&
              activeLidPath != null &&
              activeLidPath!.isNotEmpty) {
            awaitingAutoDetect = true;
            mainPort.send({'type': 'listening', 'language': 'auto'});
          } else {
            final targetLang = (requested == 'auto' && activeCandidates.isNotEmpty)
                ? activeCandidates.first
                : requested;
            startRecognitionForLanguage(targetLang);
            mainPort.send({'type': 'listening', 'language': targetLang});
          }
          break;

        case 'audio':
          final transferable = message['pcm'] as TransferableTypedData?;
          if (transferable == null) return;
          final rawBytes = transferable.materialize().asUint8List();
          if (rawBytes.isEmpty || rawBytes.length < 4) return;
          final floatCount = rawBytes.length ~/ 4;
          final byteData = ByteData.sublistView(rawBytes);
          final samples = Float32List(floatCount);
          for (var i = 0; i < floatCount; i++) {
            samples[i] = byteData.getFloat32(i * 4, Endian.little);
          }

          if (awaitingAutoDetect) {
            autoDetectBuffer.addAll(samples);
            if (autoDetectBuffer.length >= autoDetectTargetSamples) {
              runAutoDetectAndReplay();
            }
            return;
          }

          if (activeSession != ffi.nullptr && bridge != null) {
            final json = bridge!.pushAudio(activeSession, samples);
            if (json != null) {
              assembler.applyEventsJson(json);
              emitTranscript();
            }
          }
          break;

        case 'finish':
          if (awaitingAutoDetect) {
            runAutoDetectAndReplay();
          }
          if (activeSession != ffi.nullptr && bridge != null) {
            final json = bridge!.finishSession(activeSession);
            if (json != null) {
              assembler.applyEventsJson(json);
            }
            freeActiveSession();
          }
          final finalSnap = assembler.snapshot();
          mainPort.send({
            'type': 'finished',
            'committed': finalSnap.committedText,
            'partial': '',
            'full': finalSnap.fullText,
          });
          break;

        case 'cancel':
          awaitingAutoDetect = false;
          autoDetectBuffer.clear();
          freeActiveSession();
          assembler.reset();
          break;

        case 'evict':
          freeLoadedModel();
          freeLoadedLid();
          break;

        case 'dispose':
          freeLoadedModel();
          freeLoadedLid();
          commandPort.close();
          break;
      }
    } catch (e) {
      awaitingAutoDetect = false;
      autoDetectBuffer.clear();
      freeActiveSession();
      mainPort.send({
        'type': 'error',
        'error': e.toString(),
      });
    }
  });
}
