import 'package:nightwatch/models/check_in_model.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/safety_event_model.dart';
import 'package:nightwatch/models/winter_shield_models.dart';
import 'package:nightwatch/repositories/check_in_repository.dart';
import 'package:nightwatch/repositories/data_sync_repository.dart';
import 'package:nightwatch/repositories/safety_event_repository.dart';
import 'package:nightwatch/repositories/winter_shield_repository.dart';
import 'package:nightwatch/services/caregiver_notification_queue_service.dart';
import 'package:nightwatch/services/routine_monitoring_service.dart';

/// Rule-based WinterShield risk evaluator, mock weather advisory provider,
/// checklist defaults, and notification bridge (AWS-ready, no live cloud calls).
class WinterShieldService {
  const WinterShieldService();

  /// Clearly-labelled prototype mock Indian winter weather scenarios.
  static List<WinterWeatherAdvisory> mockWeatherScenarios({DateTime? now}) {
    final ts = (now ?? DateTime.now()).toUtc();
    return [
      WinterWeatherAdvisory(
        scenarioId: 'dense_fog_cold_wave',
        locationLabel: 'North India Winter (Mock)',
        outdoorTempCelsius: 7.0,
        conditionLabel: 'Cold Wave & Dense Fog',
        fogLevel: 'Dense Fog',
        visibilityMeters: 80,
        isHazardousOutdoor: true,
        advisoryHeadline: 'Dense morning fog & cold air outside',
        advisoryDetail:
            'Visibility is low (~80 m) and outdoor air feels very cold. Avoid unnecessary outdoor trips until fog lifts.',
        safetyRecommendations: const [
          'Stay indoors during early morning & late evening fog hours.',
          'Wear a warm sweater, thermal layer, cap, and socks inside.',
          'Sip warm water, ginger tea, or soup regularly.',
          'Keep hallways brightly lit and wear non-slip slippers.',
        ],
        dataOrigin: WeatherDataOrigin.mockWeather,
        updatedAt: ts,
      ),
      WinterWeatherAdvisory(
        scenarioId: 'chilly_evening_mist',
        locationLabel: 'Chilly Evening Mist (Mock)',
        outdoorTempCelsius: 12.5,
        conditionLabel: 'Chilly Breeze & Mist',
        fogLevel: 'Moderate Mist',
        visibilityMeters: 350,
        isHazardousOutdoor: true,
        advisoryHeadline: 'Cool evening mist & slippery outdoor paths',
        advisoryDetail:
            'Moisture and mist can make outdoor steps damp. Limit evening outdoor walks and stay warm.',
        safetyRecommendations: const [
          'Close bedroom & balcony windows before sunset.',
          'Keep a shawl or light cardigan handy indoors.',
          'Use indoor walking breaks every 60–90 minutes.',
        ],
        dataOrigin: WeatherDataOrigin.mockWeather,
        updatedAt: ts,
      ),
      WinterWeatherAdvisory(
        scenarioId: 'mild_winter_sun',
        locationLabel: 'Crisp Sunny Winter (Mock)',
        outdoorTempCelsius: 17.5,
        conditionLabel: 'Crisp & Clear',
        fogLevel: 'Clear Visibility',
        visibilityMeters: 2000,
        isHazardousOutdoor: false,
        advisoryHeadline: 'Pleasant afternoon sunlight, cool nights ahead',
        advisoryDetail:
            'Daytime visibility is clear, though evening temperatures still drop quickly after 5 PM.',
        safetyRecommendations: const [
          'Enjoy brief sunny walks safely with non-slip shoes.',
          'Plan any outdoor errands before dusk.',
          'Keep warm layers ready for late evening.',
        ],
        dataOrigin: WeatherDataOrigin.mockWeather,
        updatedAt: ts,
      ),
    ];
  }

  WinterWeatherAdvisory advisoryForScenario(String scenarioId, {DateTime? now}) {
    final scenarios = mockWeatherScenarios(now: now);
    for (final s in scenarios) {
      if (s.scenarioId == scenarioId) return s;
    }
    return scenarios.first;
  }

  static List<WinterChecklistItem> defaultChecklists() {
    return const [
      // Section C: Winter Fall Prevention
      WinterChecklistItem(
        id: 'fall_non_slip_footwear',
        title: 'Non-slip winter footwear',
        description:
            'Wear rubber-soled indoor slippers or shoes; avoid walking in loose socks on smooth tiles.',
        category: 'fall_prevention',
        completed: false,
      ),
      WinterChecklistItem(
        id: 'fall_indoor_lighting',
        title: 'Clear & well-lit indoor pathways',
        description:
            'Keep hall and bathroom lights on at dusk and remove loose rugs or cords.',
        category: 'fall_prevention',
        completed: false,
      ),
      WinterChecklistItem(
        id: 'fall_slow_standing',
        title: 'Stand up slowly in cold weather',
        description:
            'Sit on the bed edge for 30 seconds before walking; cold air can make joints stiff.',
        category: 'fall_prevention',
        completed: false,
      ),
      WinterChecklistItem(
        id: 'fall_fog_travel',
        title: 'Fog & wet-step outdoor precaution',
        description:
            'Wait for daylight/fog to clear before stepping outside and hold handrails on stairs.',
        category: 'fall_prevention',
        completed: false,
      ),

      // Section F: Winter Emergency Readiness (all 7 required items)
      WinterChecklistItem(
        id: 'ready_warm_blankets',
        title: 'Warm blankets',
        description: 'Extra quilt or wool blanket kept within easy reach.',
        category: 'emergency_readiness',
        completed: false,
      ),
      WinterChecklistItem(
        id: 'ready_warm_clothing',
        title: 'Warm clothing',
        description: 'Sweater, woollen cap, shawl, and warm socks ready.',
        category: 'emergency_readiness',
        completed: false,
      ),
      WinterChecklistItem(
        id: 'ready_drinking_water',
        title: 'Drinking water',
        description: 'Thermos of warm water or covered water flask bedside.',
        category: 'emergency_readiness',
        completed: false,
      ),
      WinterChecklistItem(
        id: 'ready_essential_medicines',
        title: 'Essential medicines',
        description: 'At least 7 days of daily prescriptions in one box.',
        category: 'emergency_readiness',
        completed: false,
      ),
      WinterChecklistItem(
        id: 'ready_emergency_numbers',
        title: 'Emergency contact numbers',
        description: 'Family + 112 / 108 / 14567 numbers written clearly.',
        category: 'emergency_readiness',
        completed: false,
      ),
      WinterChecklistItem(
        id: 'ready_flashlight_backup',
        title: 'Flashlight and backup power',
        description: 'Charged torch and power bank ready for winter power cuts.',
        category: 'emergency_readiness',
        completed: false,
      ),
      WinterChecklistItem(
        id: 'ready_caregiver_contact',
        title: 'Caregiver contact availability',
        description: 'Primary family member reachable on phone or NightWatch.',
        category: 'emergency_readiness',
        completed: false,
      ),
    ];
  }

  /// Evaluates transparent rule-based Cold-Safety risk without medical claims.
  WinterColdSafetyAssessment evaluateColdSafety({
    required WinterColdSafetyRecord record,
    required WinterWeatherAdvisory weather,
    required RoutineEvaluationResult routineEvaluation,
    WinterWellnessCheckInModel? latestCheckIn,
  }) {
    var score = 0;

    if (weather.outdoorTempCelsius <= 8.0) {
      score += 2;
    } else if (weather.outdoorTempCelsius <= 14.0) {
      score += 1;
    }

    final indoor = record.indoorTempCelsius;
    if (indoor != null) {
      if (indoor < 16.0) {
        score += 3;
      } else if (indoor < 19.0) {
        score += 1;
      }
    }

    switch (record.thermalFeeling) {
      case ThermalComfortFeeling.tooCold:
        score += 3;
      case ThermalComfortFeeling.slightlyChilly:
        score += 1;
      case ThermalComfortFeeling.sufficientlyWarm:
        break;
    }

    if (latestCheckIn != null && latestCheckIn.isConcerning) {
      score += 2;
    }

    final prolongedInactivity =
        routineEvaluation.status == RoutineAlignmentStatus.watchCandidate ||
        (routineEvaluation.hasAnyActivityData &&
            routineEvaluation.todayActiveSeconds < 120 &&
            routineEvaluation.todayStationarySeconds >= 1800);
    if (prolongedInactivity) {
      score += 1;
    }

    final level = score >= 4
        ? WinterColdRiskLevel.high
        : (score >= 2
              ? WinterColdRiskLevel.moderate
              : WinterColdRiskLevel.low);

    final recommendations = <String>[
      if (record.thermalFeeling == ThermalComfortFeeling.tooCold ||
          (indoor != null && indoor < 16.0))
        'Add an extra woollen layer, wrap with a warm blanket, and sip a warm drink.',
      if (indoor == null)
        'Phones cannot read room temperature directly—enter your indoor thermometer reading or pair an external sensor.',
      'Wear socks, a warm cap, and comfortable layered clothing indoors.',
      if (prolongedInactivity)
        'Gentle reminder: stand and walk safely indoors for 2–3 minutes to stay warm and mobile.',
      if (weather.isHazardousOutdoor)
        'Avoid outdoor trips in ${weather.fogLevel.toLowerCase()}; wait for clear daylight visibility.',
    ];

    return WinterColdSafetyAssessment(
      riskLevel: level,
      prolongedInactivityDetected: prolongedInactivity,
      inactivitySummary: prolongedInactivity
          ? 'Low movement / prolonged rest observed during cold hours — gentle movement recommended.'
          : (routineEvaluation.hasAnyActivityData
                ? 'Active ${routineEvaluation.todayActiveSeconds ~/ 60}m • Rest ${routineEvaluation.todayStationarySeconds ~/ 60}m today'
                : 'Awaiting smartphone motion samples; complete a Winter Check-in anytime.'),
      recommendations: recommendations,
    );
  }

  /// Submits the 5-question Winter Wellness Check-in locally and notifies
  /// caregivers via the existing [CaregiverNotificationQueueService] if
  /// assistance is requested or thermal/wellbeing comfort is concerning.
  Future<WinterWellnessCheckInModel> submitWinterWellnessCheckIn({
    required String userId,
    required String elderlyName,
    required String caregiverUserId,
    required bool feelingWarmEnough,
    required bool hadWarmDrink,
    required bool eatenProperlyToday,
    required bool feelingOkay,
    required bool needsAssistance,
    required WinterShieldRepository winterRepo,
    required CheckInRepository checkInRepo,
    required SafetyEventRepository eventRepo,
    required DataSyncRepository syncRepo,
    required CaregiverNotificationQueueService notificationQueue,
  }) async {
    final record = WinterWellnessCheckInModel.create(
      userId: userId,
      feelingWarmEnough: feelingWarmEnough,
      hadWarmDrink: hadWarmDrink,
      eatenProperlyToday: eatenProperlyToday,
      feelingOkay: feelingOkay,
      needsAssistance: needsAssistance,
    );

    await winterRepo.saveWinterCheckIn(record);

    // Also record in shared CheckInRepository so existing timelines/caregiver views stay unified.
    final checkIn = CheckInModel.create(
      userId: userId,
      status: needsAssistance
          ? 'needs_assistance'
          : (!feelingWarmEnough || !feelingOkay ? 'cold_discomfort' : 'okay'),
      promptType: 'winter_wellness',
      responseNote: 'WinterShield: ${record.summaryLabel}',
      dataSource: DataSource.userAction,
    );
    await checkInRepo.saveCheckIn(checkIn);
    await syncRepo.enqueueRecords(
      recordType: SyncRecordType.checkIn,
      recordIds: [checkIn.checkInId],
    );

    if (record.isConcerning) {
      final isUrgent = needsAssistance || !feelingOkay;
      final event = SafetyEventModel.create(
        userId: userId,
        eventType: SafetyEventType.routineDeviation,
        severity: isUrgent
            ? SafetyEventSeverity.high
            : SafetyEventSeverity.medium,
        description: isUrgent
            ? 'WinterShield Urgent Alert: $elderlyName reported needing winter assistance or not feeling okay.'
            : 'WinterShield Comfort Alert: $elderlyName reported not feeling warm enough.',
        detectionSource: 'winter_wellness_checkin',
        requiresCaregiverAttention: true,
        dataSource: DataSource.userAction,
      );
      await eventRepo.saveEvent(event);
      await syncRepo.enqueueRecords(
        recordType: SyncRecordType.safetyEvent,
        recordIds: [event.eventId],
      );
      await notificationQueue.queueAlert(
        event: event,
        caregiverUserId: caregiverUserId,
        elderlyDisplayName: elderlyName,
        titleOverride: isUrgent
            ? 'WinterShield Urgent: $elderlyName needs assistance'
            : 'WinterShield Reminder: $elderlyName feels cold',
        bodyOverride: record.summaryLabel,
      );
    }

    return record;
  }
}

class WinterColdSafetyAssessment {
  const WinterColdSafetyAssessment({
    required this.riskLevel,
    required this.prolongedInactivityDetected,
    required this.inactivitySummary,
    required this.recommendations,
  });

  final WinterColdRiskLevel riskLevel;
  final bool prolongedInactivityDetected;
  final String inactivitySummary;
  final List<String> recommendations;
}
