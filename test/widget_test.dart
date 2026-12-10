import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/core/constants/route_constants.dart';
import 'package:nightwatch/core/router/app_router.dart';
import 'package:nightwatch/core/theme/app_icons.dart';
import 'package:nightwatch/main.dart';
import 'package:nightwatch/providers/sensor_provider.dart';
import 'package:nightwatch/providers/storage_provider.dart';
import 'package:nightwatch/services/background_monitoring_service.dart';
import 'package:nightwatch/services/sensor_platform_bridge.dart';
import 'package:nightwatch/storage/local_storage_service.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestSensorStreamSource implements SensorStreamSource {
  final accelController = StreamController<AccelerometerEvent>.broadcast();
  final gyroController = StreamController<GyroscopeEvent>.broadcast();

  @override
  Stream<AccelerometerEvent> accelerometerStream(Duration samplingPeriod) =>
      accelController.stream;

  @override
  Stream<GyroscopeEvent> gyroscopeStream(Duration samplingPeriod) =>
      gyroController.stream;
}

class _TestPlatformGateway implements SensorPlatformGateway {
  @override
  Future<SensorPermissionBundle> checkPermissions() async =>
      const SensorPermissionBundle(
        activityRecognition: SensorPermissionState.granted,
        notification: SensorPermissionState.granted,
        ignoringBatteryOptimizations: true,
      );

  @override
  Future<bool> consumePendingBootRecovery() async => false;

  @override
  Future<bool> openAppNotificationOrPermissionSettings() async => true;

  @override
  Future<NativeSensorCapabilities> queryCapabilities() async =>
      const NativeSensorCapabilities(
        accelerometerAvailable: true,
        gyroscopeAvailable: true,
        ignoringBatteryOptimizations: true,
      );

  @override
  Future<bool> requestIgnoreBatteryOptimizations() async => true;

  @override
  Future<SensorPermissionBundle> requestPermissions() => checkPermissions();
}

class _TestBackgroundGateway implements BackgroundMonitoringGateway {
  @override
  Future<BackgroundMonitoringResult> startForegroundMonitoring({
    required bool activityRecognitionGranted,
    required String statusSubtitle,
  }) async => const BackgroundMonitoringResult(active: true);

  @override
  Future<void> stopForegroundMonitoring() async {}
}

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

  Future<LocalStorageService> createFreshStorage() async {
    await settingsBox.clear();
    await sessionBox.clear();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    return LocalStorageService(
      preferences: prefs,
      settingsBox: settingsBox,
      sessionBox: sessionBox,
    );
  }

  testWidgets(
    'NightWatch Phase 2 login, elderly dashboard, role isolation, and caregiver alert flows work',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final storage = await tester.runAsync(createFreshStorage);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localStorageServiceProvider.overrideWithValue(storage!),
            sensorStreamSourceProvider.overrideWithValue(
              _TestSensorStreamSource(),
            ),
            sensorPlatformGatewayProvider.overrideWithValue(
              _TestPlatformGateway(),
            ),
            backgroundMonitoringGatewayProvider.overrideWithValue(
              _TestBackgroundGateway(),
            ),
          ],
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

      // Forgot password screen & back
      await tester.tap(find.text('Forgot password?'));
      await tester.pumpAndSettle();
      expect(find.text('Forgot your password?'), findsOneWidget);
      await tester.tap(find.byIcon(AppIcons.back).hitTestable());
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

      // Tap "I'm Okay" button on Elderly dashboard
      await tester.tap(find.text("I'm Okay"));
      await tester.pumpAndSettle();
      expect(find.text("Checked In — I'm Okay"), findsOneWidget);

      // Verify Elderly user cannot enter caregiver routes via GoRouter redirect
      final element = tester.element(find.byType(Scaffold).first);
      final container = ProviderScope.containerOf(element);
      container.read(appRouterProvider).go(RoutePaths.caregiverDashboard);
      await tester.pumpAndSettle();
      expect(find.text("Checked In — I'm Okay"), findsOneWidget);

      // Navigate to Elderly Family tab via bottom bar
      await tester.tap(find.text('Family'));
      await tester.pumpAndSettle();
      expect(find.text('Your Family'), findsOneWidget);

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

      // Verify Caregiver user cannot enter elderly-only routes via GoRouter redirect
      container.read(appRouterProvider).go(RoutePaths.elderlySos);
      await tester.pumpAndSettle();
      expect(find.text('Your Loved Ones'), findsOneWidget);

      // View Details -> Loved One Details (Arthur is first card)
      await tester.scrollUntilVisible(find.text('View Details'), 200);
      await tester.ensureVisible(find.text('View Details'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View Details'));
      await tester.pumpAndSettle();
      expect(find.text('Updated 2 mins ago'), findsOneWidget);
      await tester.tap(find.byIcon(AppIcons.back).hitTestable());
      await tester.pumpAndSettle();

      // Review Alert -> Incident Details (Eleanor is second card)
      await tester.scrollUntilVisible(find.text('Review Alert'), 200);
      await tester.ensureVisible(find.text('Review Alert'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Review Alert'));
      await tester.pumpAndSettle();
      expect(find.text('Incident Details'), findsOneWidget);
      await tester.tap(find.byIcon(AppIcons.back).hitTestable());
      await tester.pumpAndSettle();

      // Alerts tab -> Notifications Settings
      await tester.tap(find.text('Alerts'));
      await tester.pumpAndSettle();
      expect(find.text('Alerts & Notifications'), findsOneWidget);
    },
  );

  testWidgets(
    'Registration, permissions consent, elderly SOS dialog, and connectivity status states work',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final storage = await tester.runAsync(createFreshStorage);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localStorageServiceProvider.overrideWithValue(storage!),
            sensorStreamSourceProvider.overrideWithValue(
              _TestSensorStreamSource(),
            ),
            sensorPlatformGatewayProvider.overrideWithValue(
              _TestPlatformGateway(),
            ),
            backgroundMonitoringGatewayProvider.overrideWithValue(
              _TestBackgroundGateway(),
            ),
          ],
          child: const NightWatchApp(),
        ),
      );
      await tester.pump();

      final element = tester.element(find.byType(Scaffold).first);
      final container = ProviderScope.containerOf(element);
      container.read(appRouterProvider).go(RoutePaths.register);
      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Eleanor Vance');
      await tester.enterText(fields.at(1), '5551234567');
      await tester.enterText(fields.at(2), 'eleanor@example.com');
      await tester.enterText(fields.at(3), 'secret123');
      await tester.enterText(fields.at(4), 'secret123');

      final scroll = find.byType(SingleChildScrollView);
      final checkbox = find.byType(Checkbox);
      await tester.scrollUntilVisible(
        checkbox,
        200,
        scrollable: find.descendant(of: scroll, matching: find.byType(Scrollable)).first,
      );
      await tester.ensureVisible(checkbox);
      await tester.pumpAndSettle();
      await tester.tap(checkbox);
      await tester.pumpAndSettle();

      final createButton = find.text('Create Account').last;
      await tester.scrollUntilVisible(
        createButton,
        200,
        scrollable: find.descendant(of: scroll, matching: find.byType(Scrollable)).first,
      );
      await tester.ensureVisible(createButton);
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(createButton);
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(find.text('Privacy & Permissions'), findsOneWidget);

      // Uncheck privacy consent to verify validation, then re-check and continue
      final permScroll = find.byType(SingleChildScrollView);
      await tester.scrollUntilVisible(
        find.text('Continue'),
        200,
        scrollable: find.descendant(of: permScroll, matching: find.byType(Scrollable)).first,
      );
      await tester.ensureVisible(find.byType(Checkbox));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Continue'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Please confirm that you understand and consent to these settings.',
        ),
        findsOneWidget,
      );

      await tester.ensureVisible(find.byType(Checkbox));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Continue'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('How will you use NightWatch?'), findsOneWidget);

      await tester.runAsync(() async {
        await tester.tap(find.text('I want to stay safe.'));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();

      // Open Emergency SOS and verify confirmation dialog
      await tester.tap(find.text('Emergency SOS'));
      await tester.pumpAndSettle();
      expect(find.text('Emergency Help'), findsOneWidget);
      await tester.tap(find.text('SOS'));
      await tester.pumpAndSettle();
      expect(find.text('Send Emergency Alert?'), findsOneWidget);
      await tester.tap(find.text('Cancel — Pressed by Mistake'));
      await tester.pumpAndSettle();

      // Open shared Connectivity / Status states screen
      container.read(appRouterProvider).go(RoutePaths.offlineStatus);
      await tester.pumpAndSettle();
      expect(find.text('Offline / Unknown'), findsOneWidget);

      final chipScrollable = find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first;

      for (final label in ['No Internet', 'Monitoring Unavailable', 'Empty', 'Error']) {
        await tester.scrollUntilVisible(
          find.text(label),
          120,
          scrollable: chipScrollable,
        );
        await tester.ensureVisible(find.text(label));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }

      await tester.scrollUntilVisible(
        find.text('Loading'),
        120,
        scrollable: chipScrollable,
      );
      await tester.ensureVisible(find.text('Loading'));
      await tester.pump();
      await tester.tap(find.text('Loading'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    },
  );
}
