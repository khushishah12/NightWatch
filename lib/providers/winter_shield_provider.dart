import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/safety_event_model.dart';
import 'package:nightwatch/models/winter_shield_models.dart';
import 'package:nightwatch/providers/activity_provider.dart';
import 'package:nightwatch/providers/auth_provider.dart';
import 'package:nightwatch/providers/caregiver_provider.dart';
import 'package:nightwatch/providers/data_providers.dart';
import 'package:nightwatch/providers/safety_provider.dart';
import 'package:nightwatch/providers/ui_state_provider.dart';
import 'package:nightwatch/providers/voice_provider.dart';
import 'package:nightwatch/services/weather_service.dart';
import 'package:nightwatch/services/winter_shield_service.dart';

final winterShieldServiceProvider = Provider<WinterShieldService>((ref) {
  return const WinterShieldService();
});

final weatherServiceProvider = Provider<WeatherService>((ref) {
  return const WeatherService();
});

class WinterShieldUiState {
  const WinterShieldUiState({
    required this.coldRecord,
    required this.weather,
    required this.assessment,
    required this.fallChecklist,
    required this.readinessChecklist,
    required this.checkIns,
    this.caregiverAlerts = const [],
    this.isFetchingLiveWeather = false,
    this.liveWeatherMessage,
  });

  final WinterColdSafetyRecord coldRecord;
  final WinterWeatherAdvisory weather;
  final WinterColdSafetyAssessment assessment;
  final List<WinterChecklistItem> fallChecklist;
  final List<WinterChecklistItem> readinessChecklist;
  final List<WinterWellnessCheckInModel> checkIns;
  final List<WinterCaregiverAlertSummary> caregiverAlerts;
  final bool isFetchingLiveWeather;
  final String? liveWeatherMessage;

  WinterWellnessCheckInModel? get latestCheckIn =>
      checkIns.isNotEmpty ? checkIns.first : null;

  int get readinessCompletedCount =>
      readinessChecklist.where((item) => item.completed).length;

  int get readinessPercentage => readinessChecklist.isEmpty
      ? 0
      : ((readinessCompletedCount * 100) / readinessChecklist.length).round();

  int get fallChecklistCompletedCount =>
      fallChecklist.where((item) => item.completed).length;

  List<WinterCaregiverAlertSummary> get urgentAlerts => caregiverAlerts
      .where((a) => a.priority == WinterAlertPriority.urgent)
      .toList(growable: false);

  List<WinterCaregiverAlertSummary> get informationalReminders => caregiverAlerts
      .where((a) => a.priority == WinterAlertPriority.informational)
      .toList(growable: false);
}

class WinterShieldNotifier extends Notifier<WinterShieldUiState> {
  WinterWeatherAdvisory? _liveWeather;
  bool _isFetchingWeather = false;
  String? _liveWeatherMessage;

  @override
  WinterShieldUiState build() {
    ref.watch(currentUserProvider);
    ref.watch(elderlyRoutineEvaluationProvider);
    return _computeState();
  }

  String get _userId => ref.read(currentUserProvider)?.id ?? 'elderly_001';

  WinterShieldUiState _computeState() {
    final repo = ref.read(winterShieldRepositoryProvider);
    final service = ref.read(winterShieldServiceProvider);
    final routineEval = ref.read(elderlyRoutineEvaluationProvider);
    final userId = _userId;

    final cold = repo.loadColdSafety(userId);
    final weather =
        _liveWeather ?? service.advisoryForScenario(cold.weatherScenarioId);
    final allChecklists = repo.loadChecklists(
      userId,
      defaultFactory: WinterShieldService.defaultChecklists,
    );
    final fallChecklist = allChecklists
        .where((i) => i.category == 'fall_prevention')
        .toList(growable: false);
    final readinessChecklist = allChecklists
        .where((i) => i.category == 'emergency_readiness')
        .toList(growable: false);
    final checkIns = repo.getWinterCheckIns(userId: userId, limit: 20);
    final latestCheckIn = checkIns.isNotEmpty ? checkIns.first : null;

    final assessment = service.evaluateColdSafety(
      record: cold,
      weather: weather,
      routineEvaluation: routineEval,
      latestCheckIn: latestCheckIn,
    );

    final alerts = _buildCaregiverAlertSummaries(
      cold: cold,
      weather: weather,
      assessment: assessment,
      latestCheckIn: latestCheckIn,
      readinessChecklist: readinessChecklist,
    );

    return WinterShieldUiState(
      coldRecord: cold,
      weather: weather,
      assessment: assessment,
      fallChecklist: fallChecklist,
      readinessChecklist: readinessChecklist,
      checkIns: checkIns,
      caregiverAlerts: alerts,
      isFetchingLiveWeather: _isFetchingWeather,
      liveWeatherMessage: _liveWeatherMessage,
    );
  }

  List<WinterCaregiverAlertSummary> _buildCaregiverAlertSummaries({
    required WinterColdSafetyRecord cold,
    required WinterWeatherAdvisory weather,
    required WinterColdSafetyAssessment assessment,
    required WinterWellnessCheckInModel? latestCheckIn,
    required List<WinterChecklistItem> readinessChecklist,
  }) {
    final items = <WinterCaregiverAlertSummary>[];
    final nowLabel = DateTimeUtils.formatTime12Hour(DateTime.now());

    if (latestCheckIn != null && latestCheckIn.needsAssistance) {
      items.add(
        WinterCaregiverAlertSummary(
          id: 'winter-urgent-assist',
          title: 'Urgent: Winter assistance requested',
          detail:
              'Elderly user requested assistance in Winter Wellness Check-in.',
          priority: WinterAlertPriority.urgent,
          timestampLabel: DateTimeUtils.formatTime12Hour(
            latestCheckIn.timestamp.toLocal(),
          ),
        ),
      );
    }

    if (assessment.riskLevel == WinterColdRiskLevel.high ||
        cold.thermalFeeling == ThermalComfortFeeling.tooCold) {
      items.add(
        WinterCaregiverAlertSummary(
          id: 'winter-urgent-cold',
          title: 'Urgent: High cold-safety risk',
          detail:
              'Thermal comfort or indoor reading indicates cold discomfort (${cold.thermalFeeling.label}).',
          priority: WinterAlertPriority.urgent,
          timestampLabel: nowLabel,
        ),
      );
    }

    if (assessment.prolongedInactivityDetected) {
      items.add(
        WinterCaregiverAlertSummary(
          id: 'winter-info-inactivity',
          title: 'Informational: Prolonged cold-hour inactivity',
          detail: assessment.inactivitySummary,
          priority: WinterAlertPriority.informational,
          timestampLabel: nowLabel,
        ),
      );
    }

    if (weather.isHazardousOutdoor) {
      items.add(
        WinterCaregiverAlertSummary(
          id: 'winter-info-fog',
          title: 'Informational: ${weather.fogLevel} (${weather.conditionLabel})',
          detail: weather.advisoryDetail,
          priority: WinterAlertPriority.informational,
          timestampLabel: nowLabel,
        ),
      );
    }

    final completed = readinessChecklist.where((e) => e.completed).length;
    if (completed < readinessChecklist.length) {
      items.add(
        WinterCaregiverAlertSummary(
          id: 'winter-info-readiness',
          title: 'Informational: Winter preparedness $completed/${readinessChecklist.length}',
          detail:
              '${readinessChecklist.length - completed} winter readiness item(s) still unchecked.',
          priority: WinterAlertPriority.informational,
          timestampLabel: nowLabel,
        ),
      );
    }

    return items;
  }

  Future<void> setWeatherScenario(String scenarioId) async {
    _liveWeather = null;
    _liveWeatherMessage = null;
    final repo = ref.read(winterShieldRepositoryProvider);
    final updated = state.coldRecord.copyWith(
      weatherScenarioId: scenarioId,
      updatedAt: DateTime.now().toUtc(),
    );
    await repo.saveColdSafety(updated);
    if (ref.mounted) state = _computeState();
  }

  Future<bool> fetchLiveWeatherWithLocation({
    bool requestPermission = true,
  }) async {
    if (_isFetchingWeather) return false;
    _isFetchingWeather = true;
    _liveWeatherMessage = 'Checking device location and live weather...';
    if (ref.mounted) state = _computeState();

    try {
      final device = ref.read(deviceActionGatewayProvider);
      if (requestPermission) {
        final granted = await device.requestLocationPermission();
        if (ref.mounted) {
          ref.read(permissionsUiProvider.notifier).setLocation(granted);
        }
        if (!granted) {
          _liveWeatherMessage =
              'Location permission needed to fetch live outdoor weather. Showing prototype weather.';
          return false;
        }
      }

      final loc = await device.getCurrentLocation();
      if (!loc.granted || loc.latitude == null || loc.longitude == null) {
        _liveWeatherMessage =
            'GPS fix unavailable right now. Ensure device Location is turned on.';
        return false;
      }

      final live = await ref.read(weatherServiceProvider).fetchLiveWeather(
            latitude: loc.latitude!,
            longitude: loc.longitude!,
          );
      if (live == null) {
        _liveWeatherMessage =
            'Unable to reach Open-Meteo weather service. Check internet connectivity.';
        return false;
      }

      _liveWeather = live;
      _liveWeatherMessage =
          'Updated live weather for your location via Open-Meteo.';
      return true;
    } finally {
      _isFetchingWeather = false;
      if (ref.mounted) state = _computeState();
    }
  }

  Future<void> setManualIndoorTemp(double tempCelsius) async {
    final repo = ref.read(winterShieldRepositoryProvider);
    final updated = state.coldRecord.copyWith(
      indoorTempCelsius: tempCelsius,
      indoorTempSource: IndoorTempSource.manualEntry,
      externalSensorEnabled: false,
      updatedAt: DateTime.now().toUtc(),
    );
    await repo.saveColdSafety(updated);
    if (ref.mounted) state = _computeState();
  }

  Future<void> toggleExternalSensor(bool enabled, {double sampleTempC = 19.5}) async {
    final repo = ref.read(winterShieldRepositoryProvider);
    final updated = enabled
        ? state.coldRecord.copyWith(
            externalSensorEnabled: true,
            indoorTempCelsius: sampleTempC,
            indoorTempSource: IndoorTempSource.externalSensor,
            updatedAt: DateTime.now().toUtc(),
          )
        : state.coldRecord.copyWith(
            externalSensorEnabled: false,
            clearIndoorTemp: true,
            indoorTempSource: IndoorTempSource.unavailable,
            updatedAt: DateTime.now().toUtc(),
          );
    await repo.saveColdSafety(updated);
    if (ref.mounted) state = _computeState();
  }

  Future<void> setThermalComfort(ThermalComfortFeeling feeling) async {
    final repo = ref.read(winterShieldRepositoryProvider);
    final updated = state.coldRecord.copyWith(
      thermalFeeling: feeling,
      updatedAt: DateTime.now().toUtc(),
    );
    await repo.saveColdSafety(updated);

    if (feeling == ThermalComfortFeeling.tooCold) {
      final user = ref.read(currentUserProvider);
      final elderlyName = user != null && user.fullName.trim().isNotEmpty
          ? user.fullName
          : ref.read(elderlyUiProvider).profileName;
      final event = SafetyEventModel.create(
        userId: _userId,
        eventType: SafetyEventType.routineDeviation,
        severity: SafetyEventSeverity.high,
        description:
            'WinterShield Alert: $elderlyName reported feeling too cold indoors.',
        detectionSource: 'winter_cold_safety_monitor',
        requiresCaregiverAttention: true,
        dataSource: DataSource.userAction,
      );
      await ref.read(safetyEventRepositoryProvider).saveEvent(event);
      await ref.read(dataSyncRepositoryProvider).enqueueRecords(
        recordType: SyncRecordType.safetyEvent,
        recordIds: [event.eventId],
      );
      await ref.read(caregiverNotificationQueueServiceProvider).queueAlert(
        event: event,
        caregiverUserId: 'caregiver_001',
        elderlyDisplayName: elderlyName,
        titleOverride: 'WinterShield: $elderlyName feels too cold',
        bodyOverride:
            'Elderly user reported needing extra warmth via Cold-Safety Monitor.',
      );
      ref.read(safetyEngineProvider.notifier).reload();
      ref.read(notificationInboxProvider.notifier).refresh();
    }

    if (ref.mounted) state = _computeState();
  }

  Future<void> toggleChecklistItem(String itemId) async {
    final repo = ref.read(winterShieldRepositoryProvider);
    final merged = [...state.fallChecklist, ...state.readinessChecklist]
        .map(
          (item) => item.id == itemId
              ? item.copyWith(
                  completed: !item.completed,
                  updatedAt: DateTime.now().toUtc(),
                )
              : item,
        )
        .toList(growable: false);
    await repo.saveChecklists(_userId, merged);
    if (ref.mounted) state = _computeState();
  }

  Future<WinterWellnessCheckInModel> submitWinterCheckIn({
    required bool feelingWarmEnough,
    required bool hadWarmDrink,
    required bool eatenProperlyToday,
    required bool feelingOkay,
    required bool needsAssistance,
  }) async {
    final user = ref.read(currentUserProvider);
    final elderlyName = user != null && user.fullName.trim().isNotEmpty
        ? user.fullName
        : ref.read(elderlyUiProvider).profileName;

    final result = await ref
        .read(winterShieldServiceProvider)
        .submitWinterWellnessCheckIn(
          userId: _userId,
          elderlyName: elderlyName,
          caregiverUserId: 'caregiver_001',
          feelingWarmEnough: feelingWarmEnough,
          hadWarmDrink: hadWarmDrink,
          eatenProperlyToday: eatenProperlyToday,
          feelingOkay: feelingOkay,
          needsAssistance: needsAssistance,
          winterRepo: ref.read(winterShieldRepositoryProvider),
          checkInRepo: ref.read(checkInRepositoryProvider),
          eventRepo: ref.read(safetyEventRepositoryProvider),
          syncRepo: ref.read(dataSyncRepositoryProvider),
          notificationQueue: ref.read(caregiverNotificationQueueServiceProvider),
        );

    ref.read(elderlyUiProvider.notifier).recordCheckIn(
          responseLabel: result.isConcerning ? 'Winter Help/Check' : 'I\'m Okay',
        );
    ref.read(activityRefreshTickProvider.notifier).bump();
    if (result.isConcerning) {
      ref.read(safetyEngineProvider.notifier).reload();
      ref.read(notificationInboxProvider.notifier).refresh();
    }
    if (ref.mounted) state = _computeState();
    return result;
  }
}

final winterShieldProvider =
    NotifierProvider<WinterShieldNotifier, WinterShieldUiState>(
      WinterShieldNotifier.new,
    );
