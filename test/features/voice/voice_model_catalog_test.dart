import 'package:flutter_test/flutter_test.dart';
import 'package:note_taking_app/features/voice/data/voice_model_catalog.dart';

void main() {
  group('VoiceModelCatalog', () {
    test('maps English strictly to en-ru-uk and Spanish/Portuguese to en-es-it-pt', () {
      expect(VoiceModelCatalog.languageByCode('en')?.packId, 'en-ru-uk');
      expect(VoiceModelCatalog.languageByCode('ru')?.packId, 'en-ru-uk');
      expect(VoiceModelCatalog.languageByCode('es')?.packId, 'en-es-it-pt');
      expect(VoiceModelCatalog.languageByCode('pt')?.packId, 'en-es-it-pt');
      expect(VoiceModelCatalog.languageByCode('ta')?.packId, 'ta-te-kn-ml');
      expect(VoiceModelCatalog.languageByCode('si')?.packId, 'gu-bn-pa-si-or-as');
    });

    test('deduplicates shared packs when multiple languages live in one pack', () {
      final plan = VoiceModelCatalog.resolveDownloadPlan(
        selectedLanguages: {'en', 'ru'},
        installedPackIds: const {},
        includeParagrapher: true,
        includeAutoDetect: true,
      );

      final ids = plan.packsToDownload.map((p) => p.id).toSet();
      expect(ids, {'en-ru-uk', kSileroVadPackId, kTinyParPackId, kTinyLidPackId});
      expect(plan.packsToDownload.length, 4);
    });

    test('skips already installed packs and omits tinylid for single language', () {
      final plan = VoiceModelCatalog.resolveDownloadPlan(
        selectedLanguages: {'ta'},
        installedPackIds: {kSileroVadPackId, 'ta-te-kn-ml'},
        includeParagrapher: true,
        includeAutoDetect: true,
      );

      final ids = plan.packsToDownload.map((p) => p.id).toSet();
      expect(ids, {kTinyParPackId});
      expect(plan.alreadyInstalledPacks.map((p) => p.id).toSet(),
          {kSileroVadPackId, 'ta-te-kn-ml'});
    });

    test('all language options reference an existing pack with valid sha256', () {
      final shaRegex = RegExp(r'^[0-9a-f]{64}$');
      for (final pack in VoiceModelCatalog.packs) {
        expect(shaRegex.hasMatch(pack.sha256), isTrue, reason: pack.id);
        expect(pack.compressedBytes, greaterThan(0), reason: pack.id);
      }
      for (final lang in VoiceModelCatalog.languages) {
        expect(VoiceModelCatalog.packById(lang.packId), isNotNull,
            reason: lang.code);
      }
    });

    test('search matches English name, native name, and ISO code', () {
      expect(VoiceModelCatalog.searchLanguages('தமிழ்').first.code, 'ta');
      expect(VoiceModelCatalog.searchLanguages('sinhala').first.code, 'si');
      expect(VoiceModelCatalog.searchLanguages('zh-hans').first.code, 'zh-Hans');
    });
  });
}
