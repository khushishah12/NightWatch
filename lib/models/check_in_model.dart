import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/models/domain_enums.dart';
import 'package:nightwatch/models/model_validation.dart';

/// Elderly check-in or welfare-prompt response record.
class CheckInModel {
  const CheckInModel({
    required this.checkInId,
    required this.userId,
    required this.timestamp,
    required this.status,
    this.promptType = 'manual',
    this.responseNote,
    this.dataSource = DataSource.userAction,
  });

  factory CheckInModel.create({
    String? checkInId,
    required String userId,
    DateTime? timestamp,
    required String status,
    String promptType = 'manual',
    String? responseNote,
    DataSource dataSource = DataSource.userAction,
  }) {
    return CheckInModel(
      checkInId: ModelValidation.ensureUniqueId(checkInId),
      userId: ModelValidation.assertNonEmpty(userId, 'user_id'),
      timestamp: (timestamp ?? DateTime.now()).toUtc(),
      status: ModelValidation.assertNonEmpty(status, 'status'),
      promptType: ModelValidation.assertNonEmpty(promptType, 'prompt_type'),
      responseNote: responseNote?.trim(),
      dataSource: dataSource,
    );
  }

  final String checkInId;
  final String userId;
  final DateTime timestamp;
  final String status;
  final String promptType;
  final String? responseNote;
  final DataSource dataSource;

  Map<String, dynamic> toJson() {
    return {
      'checkin_id': checkInId,
      'user_id': userId,
      'timestamp': DateTimeUtils.toUtcIsoString(timestamp),
      'status': status,
      'prompt_type': promptType,
      'response_note': responseNote,
      'data_source': dataSource.id,
    };
  }

  factory CheckInModel.fromJson(Map<String, dynamic> json) {
    return CheckInModel(
      checkInId: ModelValidation.requireString(
        json,
        'checkin_id',
        legacyKeys: const ['check_in_id'],
      ),
      userId: ModelValidation.requireString(json, 'user_id'),
      timestamp: ModelValidation.requireDateTimeUtc(json, 'timestamp'),
      status: ModelValidation.requireString(json, 'status'),
      promptType:
          ModelValidation.optionalString(json, 'prompt_type') ?? 'manual',
      responseNote: ModelValidation.optionalString(json, 'response_note'),
      dataSource: DataSource.fromId(
        ModelValidation.optionalString(json, 'data_source'),
        fallback: DataSource.userAction,
      ),
    );
  }
}
