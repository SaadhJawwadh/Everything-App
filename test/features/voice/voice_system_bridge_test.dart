import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:note_taking_app/features/voice/data/voice_model_catalog.dart';
import 'package:note_taking_app/features/voice/services/voice_system_bridge.dart';

void main() {
  group('VoiceSystemBridge', () {
    test('encodes installed languages matching downloaded packs', () {
      final jsonStr = VoiceSystemBridge.encodeInstalledLanguagesJson(
        {kSileroVadPackId, 'en-ru-uk', 'ta-te-kn-ml'},
        ['en', 'ta'],
      );
      final decoded = jsonDecode(jsonStr) as List<dynamic>;
      expect(decoded.length, 2);
      expect(decoded[0]['code'], 'en');
      expect(decoded[0]['packFile'], 'en-ru-uk.tzf');
      expect(decoded[1]['code'], 'ta');
      expect(decoded[1]['packFile'], 'ta-te-kn-ml.tzf');
    });

    test('returns empty array when VAD pack is missing', () {
      final jsonStr = VoiceSystemBridge.encodeInstalledLanguagesJson(
        {'en-ru-uk'},
        ['en'],
      );
      expect(jsonDecode(jsonStr), isEmpty);
    });

    test('SystemVoiceStatus parses maps safely with defaults', () {
      final status = SystemVoiceStatus.fromMap({
        'isImeEnabled': true,
        'isImeSelected': false,
        'canDrawOverlays': true,
        'isBubbleRunning': false,
        'hasMicPermission': true,
      });
      expect(status.isImeEnabled, isTrue);
      expect(status.isImeSelected, isFalse);
      expect(status.canDrawOverlays, isTrue);
      expect(status.isBubbleRunning, isFalse);
      expect(status.hasMicPermission, isTrue);
      expect(SystemVoiceStatus.fromMap(null).isImeEnabled, isFalse);
    });
  });
}
