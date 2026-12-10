import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/main.dart';
import 'package:nightwatch/providers/storage_provider.dart';
import 'package:nightwatch/storage/local_storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory tempDir;
  late Box<dynamic> settingsBox;
  late Box<dynamic> sessionBox;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('nightwatch_test_');
    Hive.init(tempDir.path);
    settingsBox = await Hive.openBox<dynamic>(AppConstants.settingsBoxName);
    sessionBox = await Hive.openBox<dynamic>(AppConstants.sessionBoxName);
  });

  tearDownAll(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  testWidgets(
    'NightWatch supports splash, onboarding, login, and role-based dashboards',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.runAsync(() async {
        await settingsBox.clear();
        await sessionBox.clear();
      });
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = LocalStorageService(
        preferences: prefs,
        settingsBox: settingsBox,
        sessionBox: sessionBox,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [localStorageServiceProvider.overrideWithValue(storage)],
          child: const NightWatchApp(),
        ),
      );
      await tester.pump();

      // Splash screen
      expect(find.text('NightWatch'), findsOneWidget);
      expect(
        find.text('A little more peace of mind, every day.'),
        findsOneWidget,
      );

      // Transitions to Onboarding
      await tester.pump(const Duration(milliseconds: 1500));
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.text('Safety should never depend on being alone.'),
        findsOneWidget,
      );

      // Skip onboarding -> Login
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome back'), findsOneWidget);

      // Fill login form -> Role selection
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), '5552345678');
      await tester.enterText(fields.at(1), 'secret123');
      await tester.runAsync(() async {
        await tester.tap(find.text('Log In'));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(find.text('How will you use NightWatch?'), findsOneWidget);

      // Select Elderly role -> Elderly dashboard
      await tester.runAsync(() async {
        await tester.tap(find.text('I want to stay safe.'));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(find.text("You're all set!"), findsOneWidget);

      // Navigate to Elderly Settings via bottom bar -> Switch Role -> Family Dashboard
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Pause Monitoring'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('Switch Role'), 200);
      await tester.ensureVisible(find.text('Switch Role'));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.text('Switch Role'));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(find.text('How will you use NightWatch?'), findsOneWidget);

      await tester.runAsync(() async {
        await tester.tap(find.text('I want to monitor a loved one.'));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(find.text('Your Loved Ones'), findsOneWidget);
    },
  );
}
