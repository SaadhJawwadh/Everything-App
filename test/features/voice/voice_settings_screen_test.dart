import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import 'package:note_taking_app/features/voice/data/voice_model_storage.dart';
import 'package:note_taking_app/features/voice/presentation/screens/voice_settings_screen.dart';
import 'package:note_taking_app/features/voice/providers/voice_dictation_provider.dart';
import 'package:note_taking_app/l10n/app_localizations.dart';

void main() {
  testWidgets('VoiceSettingsScreen lets users select languages and previews deduplicated size',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final tempDir = Directory.systemTemp.createTempSync('voice_ui_test_');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    final settings = SettingsProvider();
    await tester.runAsync(() => settings.loadSettings());
    settings.setVoiceEngineSupportedForTesting(true);

    final voice = VoiceDictationProvider(
      storage: VoiceModelStorage(overrideDir: tempDir),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsProvider>.value(value: settings),
          ChangeNotifierProvider<VoiceDictationProvider>.value(value: voice),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: VoiceSettingsScreen(),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    final listScrollable = find.descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    ).first;

    // Scroll down to download summary (default English: 1 ASR + VAD + tinypar = 3 packs)
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('voice_download_summary_text')),
      250,
      scrollable: listScrollable,
    );
    final initialSummary =
        tester.widget<Text>(find.byKey(const ValueKey('voice_download_summary_text'))).data!;
    expect(initialSummary, contains('1 language'));
    expect(initialSummary, contains('3 packs to download'));

    // Scroll back up to select Russian (shares en-ru-uk pack with English!)
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('voice_lang_ru')),
      -250,
      scrollable: listScrollable,
    );
    await tester.tap(find.byKey(const ValueKey('voice_lang_ru')));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('voice_download_summary_text')),
      250,
      scrollable: listScrollable,
    );
    final updatedSummary =
        tester.widget<Text>(find.byKey(const ValueKey('voice_download_summary_text'))).data!;
    // 2 languages, still only 1 shared ASR pack + VAD + tinypar + tinylid = 4 packs
    expect(updatedSummary, contains('2 languages'));
    expect(updatedSummary, contains('4 packs to download'));

    // Scroll down to verify Play-Store-safe system-wide voice controls
    await tester.scrollUntilVisible(
      find.text('Voice Keyboard'),
      250,
      scrollable: listScrollable,
    );
    expect(find.text('Use Across Other Apps'), findsOneWidget);
    expect(find.text('Filler-Word Cleanup'), findsOneWidget);
    expect(find.text('Voice Keyboard'), findsOneWidget);
    expect(find.text('Floating Voice Bubble'), findsNothing);
  });
}
