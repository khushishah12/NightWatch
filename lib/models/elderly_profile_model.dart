import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/models/model_validation.dart';

/// Profile details for an elderly user monitored by NightWatch.
class ElderlyProfileModel {
  const ElderlyProfileModel({
    required this.profileId,
    required this.userId,
    required this.fullName,
    this.dateOfBirth,
    required this.phoneNumber,
    this.address,
    this.medicalNotes,
    this.sleepStartHour = 22,
    this.sleepEndHour = 7,
    this.dailyCheckInHour = 9,
    this.emergencyContactIds = const [],
    this.connectedCaregiverIds = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  factory ElderlyProfileModel.create({
    String? profileId,
    required String userId,
    required String fullName,
    DateTime? dateOfBirth,
    required String phoneNumber,
    String? address,
    String? medicalNotes,
    int sleepStartHour = 22,
    int sleepEndHour = 7,
    int dailyCheckInHour = 9,
    List<String> emergencyContactIds = const [],
    List<String> connectedCaregiverIds = const [],
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    if (sleepStartHour < 0 || sleepStartHour > 23) {
      throw RangeError.range(sleepStartHour, 0, 23, 'sleepStartHour');
    }
    if (sleepEndHour < 0 || sleepEndHour > 23) {
      throw RangeError.range(sleepEndHour, 0, 23, 'sleepEndHour');
    }
    if (dailyCheckInHour < 0 || dailyCheckInHour > 23) {
      throw RangeError.range(dailyCheckInHour, 0, 23, 'dailyCheckInHour');
    }
    final now = (createdAt ?? DateTime.now()).toUtc();
    return ElderlyProfileModel(
      profileId: ModelValidation.ensureUniqueId(profileId),
      userId: ModelValidation.assertNonEmpty(userId, 'user_id'),
      fullName: ModelValidation.assertNonEmpty(fullName, 'full_name'),
      dateOfBirth: dateOfBirth?.toUtc(),
      phoneNumber: ModelValidation.assertNonEmpty(phoneNumber, 'phone_number'),
      address: address?.trim(),
      medicalNotes: medicalNotes?.trim(),
      sleepStartHour: sleepStartHour,
      sleepEndHour: sleepEndHour,
      dailyCheckInHour: dailyCheckInHour,
      emergencyContactIds: List.unmodifiable(emergencyContactIds),
      connectedCaregiverIds: List.unmodifiable(connectedCaregiverIds),
      createdAt: now,
      updatedAt: (updatedAt ?? now).toUtc(),
    );
  }

  final String profileId;
  final String userId;
  final String fullName;
  final DateTime? dateOfBirth;
  final String phoneNumber;
  final String? address;
  final String? medicalNotes;
  final int sleepStartHour;
  final int sleepEndHour;
  final int dailyCheckInHour;
  final List<String> emergencyContactIds;
  final List<String> connectedCaregiverIds;
  final DateTime createdAt;
  final DateTime updatedAt;

  ElderlyProfileModel copyWith({
    String? profileId,
    String? userId,
    String? fullName,
    DateTime? dateOfBirth,
    String? phoneNumber,
    String? address,
    String? medicalNotes,
    int? sleepStartHour,
    int? sleepEndHour,
    int? dailyCheckInHour,
    List<String>? emergencyContactIds,
    List<String>? connectedCaregiverIds,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ElderlyProfileModel(
      profileId: profileId ?? this.profileId,
      userId: userId ?? this.userId,
      fullName: fullName ?? this.fullName,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      address: address ?? this.address,
      medicalNotes: medicalNotes ?? this.medicalNotes,
      sleepStartHour: sleepStartHour ?? this.sleepStartHour,
      sleepEndHour: sleepEndHour ?? this.sleepEndHour,
      dailyCheckInHour: dailyCheckInHour ?? this.dailyCheckInHour,
      emergencyContactIds: emergencyContactIds ?? this.emergencyContactIds,
      connectedCaregiverIds:
          connectedCaregiverIds ?? this.connectedCaregiverIds,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'profile_id': profileId,
      'user_id': userId,
      'full_name': fullName,
      'date_of_birth': dateOfBirth != null
          ? DateTimeUtils.toUtcIsoString(dateOfBirth!)
          : null,
      'phone_number': phoneNumber,
      'address': address,
      'medical_notes': medicalNotes,
      'sleep_start_hour': sleepStartHour,
      'sleep_end_hour': sleepEndHour,
      'daily_check_in_hour': dailyCheckInHour,
      'emergency_contact_ids': emergencyContactIds,
      'connected_caregiver_ids': connectedCaregiverIds,
      'created_at': DateTimeUtils.toUtcIsoString(createdAt),
      'updated_at': DateTimeUtils.toUtcIsoString(updatedAt),
    };
  }

  factory ElderlyProfileModel.fromJson(Map<String, dynamic> json) {
    return ElderlyProfileModel(
      profileId: ModelValidation.requireString(json, 'profile_id'),
      userId: ModelValidation.requireString(json, 'user_id'),
      fullName: ModelValidation.requireString(json, 'full_name'),
      dateOfBirth: ModelValidation.optionalDateTimeUtc(json, 'date_of_birth'),
      phoneNumber: ModelValidation.requireString(json, 'phone_number'),
      address: ModelValidation.optionalString(json, 'address'),
      medicalNotes: ModelValidation.optionalString(json, 'medical_notes'),
      sleepStartHour: ModelValidation.requireInt(
        json,
        'sleep_start_hour',
        min: 0,
        max: 23,
        defaultValue: 22,
      ),
      sleepEndHour: ModelValidation.requireInt(
        json,
        'sleep_end_hour',
        min: 0,
        max: 23,
        defaultValue: 7,
      ),
      dailyCheckInHour: ModelValidation.requireInt(
        json,
        'daily_check_in_hour',
        min: 0,
        max: 23,
        defaultValue: 9,
      ),
      emergencyContactIds: ModelValidation.stringList(
        json,
        'emergency_contact_ids',
      ),
      connectedCaregiverIds: ModelValidation.stringList(
        json,
        'connected_caregiver_ids',
      ),
      createdAt: ModelValidation.requireDateTimeUtc(json, 'created_at'),
      updatedAt: ModelValidation.requireDateTimeUtc(json, 'updated_at'),
    );
  }
}
