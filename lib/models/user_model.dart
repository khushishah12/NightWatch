import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/models/model_validation.dart';
import 'package:nightwatch/models/user_role.dart';

/// Core user profile model for NightWatch authentication and role context.
class UserModel {
  const UserModel({
    required this.id,
    required this.fullName,
    required this.phoneNumber,
    required this.email,
    this.role,
    required this.createdAt,
    this.updatedAt,
  });

  factory UserModel.create({
    String? id,
    required String fullName,
    required String phoneNumber,
    required String email,
    UserRole? role,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    final now = (createdAt ?? DateTime.now()).toUtc();
    return UserModel(
      id: ModelValidation.ensureUniqueId(id),
      fullName: ModelValidation.assertNonEmpty(fullName, 'full_name'),
      phoneNumber: ModelValidation.assertNonEmpty(phoneNumber, 'phone_number'),
      email: email.trim(),
      role: role,
      createdAt: now,
      updatedAt: updatedAt?.toUtc(),
    );
  }

  final String id;
  final String fullName;
  final String phoneNumber;
  final String email;
  final UserRole? role;
  final DateTime createdAt;
  final DateTime? updatedAt;

  String get firstName {
    final trimmed = fullName.trim();
    if (trimmed.isEmpty) return 'Friend';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  UserModel copyWith({
    String? id,
    String? fullName,
    String? phoneNumber,
    String? email,
    UserRole? role,
    bool clearRole = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UserModel(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      email: email ?? this.email,
      role: clearRole ? null : (role ?? this.role),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'user_id': id,
      'full_name': fullName,
      'phone_number': phoneNumber,
      'email': email,
      'role': role?.id,
      'created_at': DateTimeUtils.toUtcIsoString(createdAt),
      if (updatedAt != null)
        'updated_at': DateTimeUtils.toUtcIsoString(updatedAt!),
    };
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: ModelValidation.requireString(
        json,
        'user_id',
        legacyKeys: const ['id'],
      ),
      fullName: ModelValidation.requireString(
        json,
        'full_name',
        legacyKeys: const ['fullName'],
      ),
      phoneNumber:
          ModelValidation.optionalString(
            json,
            'phone_number',
            legacyKeys: const ['phoneNumber'],
          ) ??
          '',
      email: ModelValidation.optionalString(json, 'email') ?? '',
      role: UserRole.fromId(
        ModelValidation.optionalString(json, 'role'),
      ),
      createdAt: ModelValidation.requireDateTimeUtc(
        json,
        'created_at',
        legacyKeys: const ['createdAt'],
      ),
      updatedAt: ModelValidation.optionalDateTimeUtc(json, 'updated_at'),
    );
  }

  /// Legacy alias preserved for Phase 1 session persistence compatibility.
  Map<String, dynamic> toMap() => toJson();

  /// Legacy alias preserved for Phase 1 session persistence compatibility.
  factory UserModel.fromMap(Map<String, dynamic> map) {
    try {
      return UserModel.fromJson(map);
    } on FormatException {
      return UserModel(
        id: map['user_id'] as String? ?? map['id'] as String? ?? '',
        fullName:
            map['full_name'] as String? ?? map['fullName'] as String? ?? '',
        phoneNumber:
            map['phone_number'] as String? ??
            map['phoneNumber'] as String? ??
            '',
        email: map['email'] as String? ?? '',
        role: UserRole.fromId(map['role'] as String?),
        createdAt:
            DateTime.tryParse(
              map['created_at'] as String? ?? map['createdAt'] as String? ?? '',
            )?.toUtc() ??
            DateTime.now().toUtc(),
      );
    }
  }
}
