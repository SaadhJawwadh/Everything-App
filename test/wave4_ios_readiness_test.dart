import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:note_taking_app/core/services/app_share_helper.dart';
import 'package:note_taking_app/features/settings/presentation/screens/sections/about_settings_screen.dart';
import 'package:note_taking_app/features/settings/presentation/screens/sections/appearance_settings_screen.dart';
import 'package:note_taking_app/features/settings/presentation/screens/sections/finances_settings_screen.dart';
import 'package:note_taking_app/features/settings/providers/settings_provider.dart';
import 'package:note_taking_app/services/sms_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  test('AppShareHelper.shareOriginFromContext returns non-empty Rect when context is null', () {
    final rect = AppShareHelper.shareOriginFromContext(null);
    expect(rect.width, greaterThan(0));
    expect(rect.height, greaterThan(0));
  });

  test('SmsService.isSupported returns false when target platform is iOS', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(SmsService.isSupported, isFalse);

    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(SmsService.isSupported, isTrue);
  });

  testWidgets(
    'AboutSettingsScreen adapts Play Store copy to App Store on iOS',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: AboutSettingsScreen(),
        ),
      );
      await tester.pump();

      expect(find.text('Love the app? Rate us on the App Store'), findsOneWidget);
      expect(find.text('Love the app? Rate us on the Play Store'), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'AppearanceSettingsScreen hides Dynamic Wallpaper Theme on iOS',
    (tester) async {
      final settings = SettingsProvider();
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: settings,
          child: const MaterialApp(
            home: AppearanceSettingsScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Dynamic Wallpaper Theme'), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'FinancesSettingsScreen replaces SMS Bank Import with Apple Pay & Shortcuts on iOS',
    (tester) async {
      SharedPreferences.setMockInitialValues({'showFinancialManager': true});
      final settings = SettingsProvider();
      await tester.runAsync(() => settings.loadSettings());

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: settings,
          child: const MaterialApp(
            home: FinancesSettingsScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('SMS Bank Import'), findsNothing);
      expect(find.text('Apple Pay & Shortcuts Auto-Log'), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  test('iOS project, privacy manifest, entitlements, and WidgetKit files exist with required keys', () {
    expect(File('ios/Podfile').existsSync(), isTrue);
    expect(File('ios/Runner/Runner.entitlements').existsSync(), isTrue);
    expect(File('ios/Runner/PrivacyInfo.xcprivacy').existsSync(), isTrue);
    expect(File('ios/Shared/WidgetCacheStore.swift').existsSync(), isTrue);
    expect(File('ios/Runner/AppDelegate.swift').existsSync(), isTrue);
    expect(File('ios/EverythingWidgetsExtension/Info.plist').existsSync(), isTrue);
    expect(File('ios/EverythingWidgetsExtension/EverythingWidgetsExtension.entitlements').existsSync(), isTrue);
    expect(File('ios/EverythingWidgetsExtension/EverythingAppIntents.swift').existsSync(), isTrue);
    expect(File('ios/EverythingWidgetsExtension/EverythingWidgetsBundle.swift').existsSync(), isTrue);

    final infoPlist = File('ios/Runner/Info.plist').readAsStringSync();
    expect(infoPlist, contains('NSFaceIDUsageDescription'));
    expect(infoPlist, contains('NSPhotoLibraryUsageDescription'));
    expect(infoPlist, contains('BGTaskSchedulerPermittedIdentifiers'));
    expect(infoPlist, contains('everythingapp'));
    expect(infoPlist.contains('NSMicrophoneUsageDescription'), isFalse);

    final pbxproj = File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
    expect(pbxproj, contains('IPHONEOS_DEPLOYMENT_TARGET = 16.0;'));
    expect(pbxproj, contains('Runner/Runner.entitlements'));
    expect(pbxproj.contains('ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS = AppIcon;'), isFalse);
  });
}
