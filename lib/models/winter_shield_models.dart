import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/models/model_validation.dart';

/// Cold-safety risk tiers evaluated from weather, indoor comfort/reading,
/// thermal feedback, and prolonged inactivity.
enum WinterColdRiskLevel {
  low('low', 'Low Risk', 'Comfortable & protected'),
  moderate('moderate', 'Moderate Risk', 'Stay layered & active'),
  high('high', 'High Risk', 'Extra warmth or help needed');

  const WinterColdRiskLevel(this.id, this.label, this.summary);

  final String id;
  final String label;
  final String summary;

  static WinterColdRiskLevel fromId(String? id) {
    for (final v in values) {
      if (v.id == id) return v;
    }
    return WinterColdRiskLevel.low;
  }
}

/// Self-reported thermal comfort from the elderly user.
enum ThermalComfortFeeling {
  sufficientlyWarm('warm', 'Yes, warm enough'),
  slightlyChilly('chilly', 'A bit chilly'),
  tooCold('cold', 'Too cold — need warmth');

  const ThermalComfortFeeling(this.id, this.label);

  final String id;
  final String label;

  static ThermalComfortFeeling fromId(String? id) {
    for (final v in values) {
      if (v.id == id) return v;
    }
    return ThermalComfortFeeling.sufficientlyWarm;
  }
}

/// Clearly distinguishes real external IoT/BLE readings, manual user entries,
/// and unavailable hardware (since phones cannot measure room ambient temp).
enum IndoorTempSource {
  externalSensor('external_sensor', 'External Ambient Sensor (Simulated BLE)'),
  manualEntry('manual_entry', 'Manually Entered'),
  unavailable('unavailable', 'No External Room Sensor');

  const IndoorTempSource(this.id, this.label);

  final String id;
  final String label;

  static IndoorTempSource fromId(String? id) {
    for (final v in values) {
      if (v.id == id) return v;
    }
    return IndoorTempSource.unavailable;
  }
}

/// Clearly labelled weather data origin (live Open-Meteo API vs mock/placeholder).
enum WeatherDataOrigin {
  mockWeather('mock_weather', 'Mock Weather Data (Prototype Placeholder)'),
  apiPlaceholder('api_placeholder', 'Weather API Not Connected'),
  liveApi('live_api', 'Live Weather via Open-Meteo (GPS)');

  const WeatherDataOrigin(this.id, this.label);

  final String id;
  final String label;

  static WeatherDataOrigin fromId(String? id) {
    for (final v in values) {
      if (v.id == id) return v;
    }
    return WeatherDataOrigin.mockWeather;
  }
}

/// Distinguishes informational winter reminders from urgent alerts for caregivers.
enum WinterAlertPriority {
  informational('informational', 'Informational Reminder'),
  urgent('urgent', 'Urgent Winter Alert');

  const WinterAlertPriority(this.id, this.label);

  final String id;
  final String label;

  static WinterAlertPriority fromId(String? id) {
    for (final v in values) {
      if (v.id == id) return v;
    }
    return WinterAlertPriority.informational;
  }
}

/// Mock winter weather & fog visibility advisory model (AWS-ready JSON schema).
class WinterWeatherAdvisory {
  const WinterWeatherAdvisory({
    required this.scenarioId,
    required this.locationLabel,
    required this.outdoorTempCelsius,
    required this.conditionLabel,
    required this.fogLevel,
    required this.visibilityMeters,
    required this.isHazardousOutdoor,
    required this.advisoryHeadline,
    required this.advisoryDetail,
    required this.safetyRecommendations,
    required this.dataOrigin,
    required this.updatedAt,
  });

  final String scenarioId;
  final String locationLabel;
  final double outdoorTempCelsius;
  final String conditionLabel;
  final String fogLevel;
  final int visibilityMeters;
  final bool isHazardousOutdoor;
  final String advisoryHeadline;
  final String advisoryDetail;
  final List<String> safetyRecommendations;
  final WeatherDataOrigin dataOrigin;
  final DateTime updatedAt;

  Map<String, dynamic> toJson() {
    return {
      'schema_version': AppConstants.monitoringPayloadSchemaVersion,
      'scenario_id': scenarioId,
      'location_label': locationLabel,
      'outdoor_temp_c': outdoorTempCelsius,
      'condition_label': conditionLabel,
      'fog_level': fogLevel,
      'visibility_meters': visibilityMeters,
      'is_hazardous_outdoor': isHazardousOutdoor,
      'advisory_headline': advisoryHeadline,
      'advisory_detail': advisoryDetail,
      'safety_recommendations': safetyRecommendations,
      'data_source': dataOrigin.id,
      'updated_at': DateTimeUtils.toUtcIsoString(updatedAt),
    };
  }

  factory WinterWeatherAdvisory.fromJson(Map<String, dynamic> json) {
    return WinterWeatherAdvisory(
      scenarioId: ModelValidation.requireString(json, 'scenario_id'),
      locationLabel: ModelValidation.requireString(json, 'location_label'),
      outdoorTempCelsius: (json['outdoor_temp_c'] as num?)?.toDouble() ?? 10.0,
      conditionLabel: ModelValidation.requireString(json, 'condition_label'),
      fogLevel: ModelValidation.requireString(json, 'fog_level'),
      visibilityMeters: (json['visibility_meters'] as num?)?.toInt() ?? 500,
      isHazardousOutdoor: json['is_hazardous_outdoor'] as bool? ?? false,
      advisoryHeadline: ModelValidation.requireString(json, 'advisory_headline'),
      advisoryDetail: ModelValidation.requireString(json, 'advisory_detail'),
      safetyRecommendations: ModelValidation.stringList(
        json,
        'safety_recommendations',
      ),
      dataOrigin: WeatherDataOrigin.fromId(
        ModelValidation.optionalString(json, 'data_source'),
      ),
      updatedAt: ModelValidation.requireDateTimeUtc(json, 'updated_at'),
    );
  }
}

/// Interactive checklist item for Winter Fall Prevention & Winter Emergency Readiness.
class WinterChecklistItem {
  const WinterChecklistItem({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.completed,
    this.updatedAt,
  });

  final String id;
  final String title;
  final String description;
  final String category; // 'fall_prevention' | 'emergency_readiness'
  final bool completed;
  final DateTime? updatedAt;

  WinterChecklistItem copyWith({bool? completed, DateTime? updatedAt}) {
    return WinterChecklistItem(
      id: id,
      title: title,
      description: description,
      category: category,
      completed: completed ?? this.completed,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'category': category,
      'completed': completed,
      'updated_at': updatedAt != null
          ? DateTimeUtils.toUtcIsoString(updatedAt!)
          : null,
    };
  }

  factory WinterChecklistItem.fromJson(Map<String, dynamic> json) {
    return WinterChecklistItem(
      id: ModelValidation.requireString(json, 'id'),
      title: ModelValidation.requireString(json, 'title'),
      description: ModelValidation.requireString(json, 'description'),
      category: ModelValidation.requireString(json, 'category'),
      completed: json['completed'] as bool? ?? false,
      updatedAt: json['updated_at'] is String
          ? DateTimeUtils.parseUtcIsoString(json['updated_at'] as String)
          : null,
    );
  }
}

/// 5-question Winter Wellness check-in structured JSON record.
class WinterWellnessCheckInModel {
  const WinterWellnessCheckInModel({
    required this.checkInId,
    required this.userId,
    required this.timestamp,
    required this.feelingWarmEnough,
    required this.hadWarmDrink,
    required this.eatenProperlyToday,
    required this.feelingOkay,
    required this.needsAssistance,
    required this.dataSource,
  });

  factory WinterWellnessCheckInModel.create({
    String? checkInId,
    required String userId,
    DateTime? timestamp,
    required bool feelingWarmEnough,
    required bool hadWarmDrink,
    required bool eatenProperlyToday,
    required bool feelingOkay,
    required bool needsAssistance,
    String dataSource = 'user_action',
  }) {
    return WinterWellnessCheckInModel(
      checkInId: ModelValidation.ensureUniqueId(checkInId),
      userId: ModelValidation.assertNonEmpty(userId, 'user_id'),
      timestamp: (timestamp ?? DateTime.now()).toUtc(),
      feelingWarmEnough: feelingWarmEnough,
      hadWarmDrink: hadWarmDrink,
      eatenProperlyToday: eatenProperlyToday,
      feelingOkay: feelingOkay,
      needsAssistance: needsAssistance,
      dataSource: dataSource,
    );
  }

  final String checkInId;
  final String userId;
  final DateTime timestamp;
  final bool feelingWarmEnough;
  final bool hadWarmDrink;
  final bool eatenProperlyToday;
  final bool feelingOkay;
  final bool needsAssistance;
  final String dataSource;

  bool get isConcerning =>
      needsAssistance || !feelingWarmEnough || !feelingOkay;

  String get summaryLabel {
    if (needsAssistance) return 'Requested Winter Assistance';
    if (!feelingOkay || !feelingWarmEnough) {
      return 'Cold / Discomfort Reported';
    }
    if (!hadWarmDrink || !eatenProperlyToday) {
      return 'Completed (Warm drink / meal reminder)';
    }
    return 'Warm, Hydrated & Okay';
  }

  Map<String, dynamic> toJson() {
    return {
      'schema_version': AppConstants.monitoringPayloadSchemaVersion,
      'check_in_id': checkInId,
      'user_id': userId,
      'timestamp': DateTimeUtils.toUtcIsoString(timestamp),
      'feeling_warm_enough': feelingWarmEnough,
      'had_warm_drink': hadWarmDrink,
      'eaten_properly_today': eatenProperlyToday,
      'feeling_okay': feelingOkay,
      'needs_assistance': needsAssistance,
      'is_concerning': isConcerning,
      'data_source': dataSource,
    };
  }

  factory WinterWellnessCheckInModel.fromJson(Map<String, dynamic> json) {
    return WinterWellnessCheckInModel(
      checkInId: ModelValidation.requireString(json, 'check_in_id'),
      userId: ModelValidation.requireString(json, 'user_id'),
      timestamp: ModelValidation.requireDateTimeUtc(json, 'timestamp'),
      feelingWarmEnough: json['feeling_warm_enough'] as bool? ?? true,
      hadWarmDrink: json['had_warm_drink'] as bool? ?? true,
      eatenProperlyToday: json['eaten_properly_today'] as bool? ?? true,
      feelingOkay: json['feeling_okay'] as bool? ?? true,
      needsAssistance: json['needs_assistance'] as bool? ?? false,
      dataSource:
          ModelValidation.optionalString(json, 'data_source') ?? 'user_action',
    );
  }
}

/// Persisted cold-safety preferences & manual/external sensor inputs.
class WinterColdSafetyRecord {
  const WinterColdSafetyRecord({
    required this.userId,
    required this.weatherScenarioId,
    this.indoorTempCelsius,
    this.indoorTempSource = IndoorTempSource.unavailable,
    this.thermalFeeling = ThermalComfortFeeling.sufficientlyWarm,
    this.externalSensorEnabled = false,
    required this.updatedAt,
  });

  final String userId;
  final String weatherScenarioId;
  final double? indoorTempCelsius;
  final IndoorTempSource indoorTempSource;
  final ThermalComfortFeeling thermalFeeling;
  final bool externalSensorEnabled;
  final DateTime updatedAt;

  WinterColdSafetyRecord copyWith({
    String? weatherScenarioId,
    double? indoorTempCelsius,
    bool clearIndoorTemp = false,
    IndoorTempSource? indoorTempSource,
    ThermalComfortFeeling? thermalFeeling,
    bool? externalSensorEnabled,
    DateTime? updatedAt,
  }) {
    return WinterColdSafetyRecord(
      userId: userId,
      weatherScenarioId: weatherScenarioId ?? this.weatherScenarioId,
      indoorTempCelsius: clearIndoorTemp
          ? null
          : (indoorTempCelsius ?? this.indoorTempCelsius),
      indoorTempSource: indoorTempSource ?? this.indoorTempSource,
      thermalFeeling: thermalFeeling ?? this.thermalFeeling,
      externalSensorEnabled:
          externalSensorEnabled ?? this.externalSensorEnabled,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'schema_version': AppConstants.monitoringPayloadSchemaVersion,
      'user_id': userId,
      'weather_scenario_id': weatherScenarioId,
      'indoor_temp_c': indoorTempCelsius,
      'indoor_temp_source': indoorTempSource.id,
      'thermal_feeling': thermalFeeling.id,
      'external_sensor_enabled': externalSensorEnabled,
      'updated_at': DateTimeUtils.toUtcIsoString(updatedAt),
    };
  }

  factory WinterColdSafetyRecord.fromJson(Map<String, dynamic> json) {
    return WinterColdSafetyRecord(
      userId: ModelValidation.requireString(json, 'user_id'),
      weatherScenarioId:
          ModelValidation.optionalString(json, 'weather_scenario_id') ??
          'dense_fog_cold_wave',
      indoorTempCelsius: (json['indoor_temp_c'] as num?)?.toDouble(),
      indoorTempSource: IndoorTempSource.fromId(
        ModelValidation.optionalString(json, 'indoor_temp_source'),
      ),
      thermalFeeling: ThermalComfortFeeling.fromId(
        ModelValidation.optionalString(json, 'thermal_feeling'),
      ),
      externalSensorEnabled: json['external_sensor_enabled'] as bool? ?? false,
      updatedAt: ModelValidation.requireDateTimeUtc(json, 'updated_at'),
    );
  }
}

/// Derived WinterShield alert item separating informational reminders from urgent alerts.
class WinterCaregiverAlertSummary {
  const WinterCaregiverAlertSummary({
    required this.id,
    required this.title,
    required this.detail,
    required this.priority,
    required this.timestampLabel,
  });

  final String id;
  final String title;
  final String detail;
  final WinterAlertPriority priority;
  final String timestampLabel;
}
