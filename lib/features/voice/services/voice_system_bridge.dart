import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../../settings/providers/settings_provider.dart';
import '../data/voice_model_catalog.dart';

class SystemVoiceStatus {
  final bool isImeEnabled;
  final bool isImeSelected;
  final bool canDrawOverlays;
  final bool isBubbleRunning;
  final bool hasMicPermission;

  const SystemVoiceStatus({
    this.isImeEnabled = false,
    this.isImeSelected = false,
    this.canDrawOverlays = false,
    this.isBubbleRunning = false,
    this.hasMicPermission = false,
  });

  factory SystemVoiceStatus.fromMap(Map<Object?, Object?>? map) {
    if (map == null) return const SystemVoiceStatus();
    return SystemVoiceStatus(
      isImeEnabled: map['isImeEnabled'] == true,
      isImeSelected: map['isImeSelected'] == true,
      canDrawOverlays: map['canDrawOverlays'] == true,
      isBubbleRunning: map['isBubbleRunning'] == true,
      hasMicPermission: map['hasMicPermission'] == true,
    );
  }
}

/// Bridges Flutter voice preferences & installed TinyASR packs to Android's
/// native [EverythingVoiceImeService] and [FloatingVoiceBubbleService].
class VoiceSystemBridge {
  VoiceSystemBridge._();

  static const MethodChannel _channel =
      MethodChannel('com.saadhjawwadh.notebook/voice_system');

  static bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  static String encodeInstalledLanguagesJson(
    Set<String> installedPackIds,
    List<String> preferredSelection,
  ) {
    final langs = VoiceModelCatalog.installedLanguagesForPacks(
      installedPackIds,
      preferredSelection: preferredSelection,
    );
    final payload = langs.map((l) {
      final pack = VoiceModelCatalog.packById(l.packId);
      return {
        'code': l.code,
        'name': l.name,
        'shortCode': l.shortCode,
        'packFile': pack?.localFileName ?? '',
      };
    }).where((m) => (m['packFile'] as String).isNotEmpty).toList();
    return jsonEncode(payload);
  }

  static Future<void> syncConfig(
    SettingsProvider settings,
    Set<String> installedPackIds,
  ) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('syncVoiceConfig', {
        'enabled': settings.voiceInputEnabled,
        'languagesJson': encodeInstalledLanguagesJson(
          installedPackIds,
          settings.selectedVoiceLanguages,
        ),
        'activeLanguage': settings.activeVoiceLanguage,
        'autoParagraph': settings.voiceAutoParagraph,
        'autoDetect': settings.voiceAutoDetectLanguage,
        'fillerCleanup': settings.voiceFillerCleanup,
        'floatingBubbleEnabled': settings.voiceFloatingBubbleEnabled,
      });
    } on MissingPluginException {
      // Safe no-op in headless unit tests.
    } catch (_) {
      // Ignore non-fatal sync failures.
    }
  }

  static Future<SystemVoiceStatus> getStatus() async {
    if (!_isAndroid) return const SystemVoiceStatus();
    try {
      final raw = await _channel.invokeMapMethod<Object?, Object?>('getSystemVoiceStatus');
      return SystemVoiceStatus.fromMap(raw);
    } on MissingPluginException {
      return const SystemVoiceStatus();
    } catch (_) {
      return const SystemVoiceStatus();
    }
  }

  static Future<bool> openImeSettings() async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('openImeSettings') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> showImePicker() async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('showImePicker') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> requestOverlayPermission() async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('requestOverlayPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> startFloatingBubble() async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('startFloatingBubble') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> stopFloatingBubble() async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('stopFloatingBubble') ?? false;
    } catch (_) {
      return false;
    }
  }
}
