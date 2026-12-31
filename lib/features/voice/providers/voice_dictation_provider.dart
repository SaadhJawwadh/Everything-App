import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../settings/providers/settings_provider.dart';
import '../data/voice_model_catalog.dart';
import '../data/voice_model_storage.dart';
import '../services/tinyasr_ffi_bridge.dart';
import '../services/tinyasr_worker.dart';
import '../services/voice_audio_source.dart';
import '../services/voice_system_bridge.dart';
import '../services/voice_transcript_polish.dart';

enum VoiceDictationStatus {
  idle,
  loadingModel,
  listening,
  finalizing,
  error,
}

/// Global provider managing optional on-demand TinyASR language packs and live
/// offline voice dictation state.
class VoiceDictationProvider extends ChangeNotifier {
  final VoiceModelStorage _storage;
  final VoiceAudioSource _audioSource;
  final TinyAsrWorker? _customWorker;

  SettingsProvider? _settings;
  TinyAsrWorker? _worker;
  StreamSubscription<TinyAsrWorkerEvent>? _workerSub;
  StreamSubscription<VoiceAudioFrame>? _audioSub;

  Set<String> _installedPackIds = {};
  int _diskUsageBytes = 0;
  bool _storageInitialized = false;

  bool _isDownloading = false;
  double _downloadProgress = 0.0;
  String? _downloadingLabel;
  String? _downloadError;
  bool _cancelDownloadRequested = false;

  VoiceDictationStatus _status = VoiceDictationStatus.idle;
  String _committedText = '';
  String _partialText = '';
  String _fullText = '';
  double _audioLevel = 0.0;
  String? _detectedLanguage;
  String? _errorMessage;
  Completer<String>? _finishCompleter;

  VoiceDictationProvider({
    VoiceModelStorage? storage,
    VoiceAudioSource? audioSource,
    TinyAsrWorker? worker,
  })  : _storage = storage ?? VoiceModelStorage(),
        _audioSource = audioSource ?? AndroidVoiceAudioSource(),
        _customWorker = worker;

  Set<String> get installedPackIds => Set.unmodifiable(_installedPackIds);
  int get diskUsageBytes => _diskUsageBytes;
  bool get storageInitialized => _storageInitialized;
  bool get hasRequiredPacks =>
      _installedPackIds.contains(kSileroVadPackId) &&
      VoiceModelCatalog.packs.any(
        (p) => p.kind == VoicePackKind.asr && _installedPackIds.contains(p.id),
      );

  bool get isDownloading => _isDownloading;
  double get downloadProgress => _downloadProgress;
  String? get downloadingLabel => _downloadingLabel;
  String? get downloadError => _downloadError;

  VoiceDictationStatus get status => _status;
  bool get isDictating =>
      _status == VoiceDictationStatus.loadingModel ||
      _status == VoiceDictationStatus.listening ||
      _status == VoiceDictationStatus.finalizing;
  String get committedText => _committedText;
  String get partialText => _partialText;
  String get fullText => _fullText;
  double get audioLevel => _audioLevel;
  String? get detectedLanguage => _detectedLanguage;
  String? get errorMessage => _errorMessage;

  List<VoiceLanguageOption> installedLanguages(SettingsProvider settings) {
    return VoiceModelCatalog.installedLanguagesForPacks(
      _installedPackIds,
      preferredSelection: settings.selectedVoiceLanguages,
    );
  }

  Future<void> init(SettingsProvider settings) async {
    _settings = settings;
    settings.setVoiceEngineSupported(TinyAsrFfiBridge.isSupported);
    await refreshStorageState(settings: settings);
  }

  void attachSettings(SettingsProvider settings) {
    _settings = settings;
  }

  Future<void> refreshStorageState({SettingsProvider? settings}) async {
    final targetSettings = settings ?? _settings;
    try {
      _installedPackIds = await _storage.listInstalledPackIds();
      _diskUsageBytes = await _storage.totalDiskUsageBytes();
      _storageInitialized = true;
      await targetSettings?.setHasInstalledVoicePacks(hasRequiredPacks);
      if (targetSettings != null) {
        await VoiceSystemBridge.syncConfig(targetSettings, _installedPackIds);
      }
      notifyListeners();
    } catch (e) {
      debugPrint('Voice storage refresh failed: $e');
    }
  }

  /// Downloads only missing deduplicated packs for [languages], verifies SHA-256,
  /// saves selected language codes, and enables Offline Voice Input on success.
  Future<bool> downloadForLanguages({
    required Set<String> languages,
    bool includeParagrapher = true,
    bool includeAutoDetect = false,
    SettingsProvider? settings,
  }) async {
    if (_isDownloading || languages.isEmpty) return false;
    final targetSettings = settings ?? _settings;

    final plan = VoiceModelCatalog.resolveDownloadPlan(
      selectedLanguages: languages,
      installedPackIds: _installedPackIds,
      includeParagrapher: includeParagrapher,
      includeAutoDetect: includeAutoDetect,
    );

    _cancelDownloadRequested = false;
    _downloadError = null;

    if (!plan.needsDownload) {
      await _persistSelectionAndEnable(
        targetSettings,
        languages,
        includeParagrapher: includeParagrapher,
        includeAutoDetect: includeAutoDetect,
      );
      await refreshStorageState(settings: targetSettings);
      return true;
    }

    _isDownloading = true;
    _downloadProgress = 0.0;
    _downloadingLabel = 'Preparing download...';
    notifyListeners();

    final totalPlanBytes = plan.totalDownloadBytes > 0 ? plan.totalDownloadBytes : 1;
    var completedBytes = 0;

    try {
      for (final pack in plan.packsToDownload) {
        if (_cancelDownloadRequested) {
          throw const VoiceDownloadCancelledException();
        }
        _downloadingLabel = switch (pack.kind) {
          VoicePackKind.asr => 'Downloading ${pack.id} voice pack...',
          VoicePackKind.vad => 'Downloading voice detector...',
          VoicePackKind.paragrapher => 'Downloading punctuation formatter...',
          VoicePackKind.lid => 'Downloading language detector...',
        };
        notifyListeners();

        await _storage.downloadPack(
          pack,
          isCancelled: () => _cancelDownloadRequested,
          onProgress: (received, _) {
            final overall = (completedBytes + received) / totalPlanBytes;
            _downloadProgress = overall.clamp(0.0, 1.0);
            notifyListeners();
          },
        );
        completedBytes += pack.compressedBytes;
        _installedPackIds = {..._installedPackIds, pack.id};
        _downloadProgress = (completedBytes / totalPlanBytes).clamp(0.0, 1.0);
        notifyListeners();
      }

      await _persistSelectionAndEnable(
        targetSettings,
        languages,
        includeParagrapher: includeParagrapher,
        includeAutoDetect: includeAutoDetect,
      );
      await refreshStorageState(settings: targetSettings);
      return true;
    } on VoiceDownloadCancelledException {
      _downloadError = null;
      await refreshStorageState(settings: targetSettings);
      return false;
    } on VoiceModelIntegrityException catch (e) {
      _downloadError = e.toString();
      await refreshStorageState(settings: targetSettings);
      return false;
    } catch (e) {
      _downloadError = 'Download failed. Check your connection and try again.';
      debugPrint('Voice model download error: $e');
      await refreshStorageState(settings: targetSettings);
      return false;
    } finally {
      _isDownloading = false;
      _downloadingLabel = null;
      notifyListeners();
    }
  }

  Future<void> _persistSelectionAndEnable(
    SettingsProvider? targetSettings,
    Set<String> languages, {
    required bool includeParagrapher,
    required bool includeAutoDetect,
  }) async {
    if (targetSettings == null) return;
    final sorted = languages.toList()..sort();
    await targetSettings.setSelectedVoiceLanguages(sorted);
    await targetSettings.setVoiceAutoParagraph(includeParagrapher);
    await targetSettings.setVoiceAutoDetectLanguage(includeAutoDetect);
    if (sorted.length == 1) {
      await targetSettings.setActiveVoiceLanguage(sorted.first);
    } else if (!includeAutoDetect && !sorted.contains(targetSettings.activeVoiceLanguage)) {
      await targetSettings.setActiveVoiceLanguage(sorted.first);
    } else if (includeAutoDetect) {
      await targetSettings.setActiveVoiceLanguage('auto');
    }
    await targetSettings.setHasInstalledVoicePacks(true);
    await targetSettings.setVoiceInputEnabled(true);
    await VoiceSystemBridge.syncConfig(targetSettings, _installedPackIds);
  }

  void cancelDownload() {
    if (_isDownloading) {
      _cancelDownloadRequested = true;
      _downloadingLabel = 'Cancelling...';
      notifyListeners();
    }
  }

  Future<void> removePack(String packId, {SettingsProvider? settings}) async {
    final targetSettings = settings ?? _settings;
    await cancelDictation();
    _worker?.evictCachedModels();
    await _storage.deletePack(packId);
    await refreshStorageState(settings: targetSettings);
    if (!hasRequiredPacks && targetSettings != null && targetSettings.voiceInputEnabled) {
      await targetSettings.setVoiceInputEnabled(false);
    }
  }

  Future<void> removeAllPacks({SettingsProvider? settings}) async {
    final targetSettings = settings ?? _settings;
    await cancelDictation();
    _worker?.evictCachedModels();
    await _storage.deleteAllPacks();
    await refreshStorageState(settings: targetSettings);
    if (targetSettings != null) {
      await targetSettings.setSelectedVoiceLanguages(const []);
      await targetSettings.setActiveVoiceLanguage('auto');
      await targetSettings.setVoiceInputEnabled(false);
    }
  }

  Future<bool> startDictation({
    SettingsProvider? settings,
    String? language,
    String? contextTitle,
    String? contextDescription,
  }) async {
    final targetSettings = settings ?? _settings;
    if (isDictating) return false;
    if (!hasRequiredPacks) {
      _status = VoiceDictationStatus.error;
      _errorMessage = 'Download a voice language pack in Settings first.';
      notifyListeners();
      return false;
    }

    var granted = await _audioSource.hasPermission();
    if (!granted) {
      granted = await _audioSource.requestPermission();
    }
    if (!granted) {
      _status = VoiceDictationStatus.error;
      _errorMessage = 'Microphone permission is required for offline dictation.';
      notifyListeners();
      return false;
    }

    _committedText = '';
    _partialText = '';
    _fullText = '';
    _audioLevel = 0.0;
    _errorMessage = null;
    _detectedLanguage = null;
    _status = VoiceDictationStatus.loadingModel;
    notifyListeners();

    try {
      final packPathsById = <String, String>{};
      for (final pack in VoiceModelCatalog.packs) {
        if (pack.kind == VoicePackKind.asr && _installedPackIds.contains(pack.id)) {
          final path = await _storage.getPackFilePath(pack.id);
          if (path != null) packPathsById[pack.id] = path;
        }
      }
      final vadPath = await _storage.getPackFilePath(kSileroVadPackId);
      if (vadPath == null || packPathsById.isEmpty) {
        throw StateError('Voice model files are missing. Re-download your language pack.');
      }

      final paraPath = (targetSettings?.voiceAutoParagraph ?? true)
          ? await _storage.getPackFilePath(kTinyParPackId)
          : null;
      final lidPath = (targetSettings?.voiceAutoDetectLanguage ?? true)
          ? await _storage.getPackFilePath(kTinyLidPackId)
          : null;

      final availableLangs = targetSettings != null
          ? installedLanguages(targetSettings)
          : VoiceModelCatalog.installedLanguagesForPacks(_installedPackIds);
      final candidateCodes = availableLangs.map((l) => l.code).toList();
      final requestedLang = language ?? targetSettings?.activeVoiceLanguage ?? 'auto';

      _ensureWorker();
      await _worker!.startSession(
        packPathsById: packPathsById,
        vadPath: vadPath,
        paraPath: paraPath,
        lidPath: lidPath,
        requestedLanguage: requestedLang,
        candidateLanguages: candidateCodes,
        contextTitle: contextTitle,
        contextDescription: contextDescription,
      );

      await _audioSub?.cancel();
      _audioSub = _audioSource.start().listen(
        (frame) {
          _audioLevel = frame.level;
          _worker?.pushAudio(frame.float32PcmBytes);
          notifyListeners();
        },
        onError: (Object err) {
          _status = VoiceDictationStatus.error;
          _errorMessage = err.toString();
          notifyListeners();
          unawaited(_audioSource.stop());
        },
      );
      return true;
    } catch (e) {
      await _audioSub?.cancel();
      _audioSub = null;
      await _audioSource.stop();
      _status = VoiceDictationStatus.error;
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<String> stopAndFinalize() async {
    if (!isDictating) return _fullText;
    _status = VoiceDictationStatus.finalizing;
    _audioLevel = 0.0;
    notifyListeners();

    await _audioSub?.cancel();
    _audioSub = null;
    await _audioSource.stop();

    final completer = Completer<String>();
    _finishCompleter = completer;
    _worker?.finishSession();

    try {
      final result = await completer.future.timeout(
        const Duration(seconds: 6),
        onTimeout: () => _fullText,
      );
      final removeFillers = _settings?.voiceFillerCleanup ?? true;
      return VoiceTranscriptPolish.polish(result, removeFillers: removeFillers);
    } finally {
      _finishCompleter = null;
      if (_status == VoiceDictationStatus.finalizing) {
        _status = VoiceDictationStatus.idle;
        notifyListeners();
      }
    }
  }

  Future<void> cancelDictation() async {
    await _audioSub?.cancel();
    _audioSub = null;
    await _audioSource.stop();
    _worker?.cancelSession();
    _finishCompleter?.complete('');
    _finishCompleter = null;
    _status = VoiceDictationStatus.idle;
    _audioLevel = 0.0;
    _committedText = '';
    _partialText = '';
    _fullText = '';
    _errorMessage = null;
    notifyListeners();
  }

  void _ensureWorker() {
    if (_worker != null) return;
    _worker = _customWorker ?? TinyAsrWorker();
    _workerSub = _worker!.events.listen((event) {
      switch (event.type) {
        case 'listening':
          _status = VoiceDictationStatus.listening;
          _detectedLanguage = event.language ?? _detectedLanguage;
          notifyListeners();
          break;
        case 'languageDetected':
          _detectedLanguage = event.language;
          notifyListeners();
          break;
        case 'transcript':
          _committedText = event.committedText ?? _committedText;
          _partialText = event.partialText ?? '';
          _fullText = event.fullText ?? _committedText;
          notifyListeners();
          break;
        case 'finished':
          _committedText = event.committedText ?? _committedText;
          _partialText = '';
          _fullText = event.fullText ?? _committedText;
          _status = VoiceDictationStatus.idle;
          _audioLevel = 0.0;
          if (_finishCompleter != null && !_finishCompleter!.isCompleted) {
            _finishCompleter!.complete(_fullText);
          }
          notifyListeners();
          break;
        case 'error':
          _status = VoiceDictationStatus.error;
          _errorMessage = event.error ?? 'Voice recognition failed.';
          _audioLevel = 0.0;
          if (_finishCompleter != null && !_finishCompleter!.isCompleted) {
            _finishCompleter!.complete(_fullText);
          }
          notifyListeners();
          break;
      }
    });
  }

  Future<void> syncNativeConfig({SettingsProvider? settings}) async {
    final targetSettings = settings ?? _settings;
    if (targetSettings != null) {
      await VoiceSystemBridge.syncConfig(targetSettings, _installedPackIds);
    }
  }

  @override
  void dispose() {
    unawaited(_audioSub?.cancel());
    unawaited(_workerSub?.cancel());
    unawaited(_audioSource.stop());
    if (_customWorker == null && _worker != null) {
      unawaited(_worker!.dispose());
    }
    super.dispose();
  }
}
