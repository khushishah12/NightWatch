import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/models/model_validation.dart';

/// Profile details for a family member or caregiver connected to loved ones.
class CaregiverProfileModel {
  const CaregiverProfileModel({
    required this.profileId,
    required this.userId,
    required this.fullName,
    required this.relationshipToElderly,
    required this.phoneNumber,
    this.email,
    this.receiveUrgentAlerts = true,
    this.receiveDailySummary = true,
    this.connectedElderlyIds = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  factory CaregiverProfileModel.create({
    String? profileId,
    required String userId,
    required String fullName,
    required String relationshipToElderly,
    required String phoneNumber,
    String? email,
    bool receiveUrgentAlerts = true,
    bool receiveDailySummary = true,
    List<String> connectedElderlyIds = const [],
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    final now = (createdAt ?? DateTime.now()).toUtc();
    return CaregiverProfileModel(
      profileId: ModelValidation.ensureUniqueId(profileId),
      userId: ModelValidation.assertNonEmpty(userId, 'user_id'),
      fullName: ModelValidation.assertNonEmpty(fullName, 'full_name'),
      relationshipToElderly: ModelValidation.assertNonEmpty(
        relationshipToElderly,
        'relationship_to_elderly',
      ),
      phoneNumber: ModelValidation.assertNonEmpty(phoneNumber, 'phone_number'),
      email: email?.trim(),
      receiveUrgentAlerts: receiveUrgentAlerts,
      receiveDailySummary: receiveDailySummary,
      connectedElderlyIds: List.unmodifiable(connectedElderlyIds),
      createdAt: now,
      updatedAt: (updatedAt ?? now).toUtc(),
    );
  }

  final String profileId;
  final String userId;
  final String fullName;
  final String relationshipToElderly;
  final String phoneNumber;
  final String? email;
  final bool receiveUrgentAlerts;
  final bool receiveDailySummary;
  final List<String> connectedElderlyIds;
  final DateTime createdAt;
  final DateTime updatedAt;

  CaregiverProfileModel copyWith({
    String? profileId,
    String? userId,
    String? fullName,
    String? relationshipToElderly,
    String? phoneNumber,
    String? email,
    bool? receiveUrgentAlerts,
    bool? receiveDailySummary,
    List<String>? connectedElderlyIds,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return CaregiverProfileModel(
      profileId: profileId ?? this.profileId,
      userId: userId ?? this.userId,
      fullName: fullName ?? this.fullName,
      relationshipToElderly:
          relationshipToElderly ?? this.relationshipToElderly,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      email: email ?? this.email,
      receiveUrgentAlerts: receiveUrgentAlerts ?? this.receiveUrgentAlerts,
      receiveDailySummary: receiveDailySummary ?? this.receiveDailySummary,
      connectedElderlyIds: connectedElderlyIds ?? this.connectedElderlyIds,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'profile_id': profileId,
      'user_id': userId,
      'full_name': fullName,
      'relationship_to_elderly': relationshipToElderly,
      'phone_number': phoneNumber,
      'email': email,
      'receive_urgent_alerts': receiveUrgentAlerts,
      'receive_daily_summary': receiveDailySummary,
      'connected_elderly_ids': connectedElderlyIds,
      'created_at': DateTimeUtils.toUtcIsoString(createdAt),
      'updated_at': DateTimeUtils.toUtcIsoString(updatedAt),
    };
  }

  factory CaregiverProfileModel.fromJson(Map<String, dynamic> json) {
    return CaregiverProfileModel(
      profileId: ModelValidation.requireString(json, 'profile_id'),
      userId: ModelValidation.requireString(json, 'user_id'),
      fullName: ModelValidation.requireString(json, 'full_name'),
      relationshipToElderly: ModelValidation.requireString(
        json,
        'relationship_to_elderly',
      ),
      phoneNumber: ModelValidation.requireString(json, 'phone_number'),
      email: ModelValidation.optionalString(json, 'email'),
      receiveUrgentAlerts: ModelValidation.requireBool(
        json,
        'receive_urgent_alerts',
        defaultValue: true,
      ),
      receiveDailySummary: ModelValidation.requireBool(
        json,
        'receive_daily_summary',
        defaultValue: true,
      ),
      connectedElderlyIds: ModelValidation.stringList(
        json,
        'connected_elderly_ids',
      ),
      createdAt: ModelValidation.requireDateTimeUtc(json, 'created_at'),
      updatedAt: ModelValidation.requireDateTimeUtc(json, 'updated_at'),
    );
  }
}
