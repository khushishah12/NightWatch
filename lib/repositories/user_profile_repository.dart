import 'package:nightwatch/models/caregiver_profile_model.dart';
import 'package:nightwatch/models/elderly_profile_model.dart';
import 'package:nightwatch/models/model_validation.dart';
import 'package:nightwatch/models/user_model.dart';
import 'package:nightwatch/storage/local_database_service.dart';

/// Persists [UserModel], [ElderlyProfileModel], and [CaregiverProfileModel]
/// records locally using structured JSON maps.
class UserProfileRepository {
  UserProfileRepository({required LocalDatabaseService database})
    : _bucket = database.profilesBucket;

  final StorageBucket _bucket;

  static const String _userPrefix = 'user:';
  static const String _elderlyPrefix = 'elderly:';
  static const String _caregiverPrefix = 'caregiver:';

  Future<void> saveUser(UserModel user) async {
    await _bucket.put('$_userPrefix${user.id}', user.toJson());
  }

  UserModel? getUser(String userId) {
    final raw = _bucket.get('$_userPrefix$userId');
    if (raw == null) return null;
    return UserModel.fromJson(ModelValidation.coerceMap(raw));
  }

  Future<void> saveElderlyProfile(ElderlyProfileModel profile) async {
    await _bucket.put('$_elderlyPrefix${profile.userId}', profile.toJson());
  }

  ElderlyProfileModel? getElderlyProfile(String userId) {
    final raw = _bucket.get('$_elderlyPrefix$userId');
    if (raw == null) return null;
    return ElderlyProfileModel.fromJson(ModelValidation.coerceMap(raw));
  }

  List<ElderlyProfileModel> getAllElderlyProfiles() {
    final result = <ElderlyProfileModel>[];
    for (final key in _bucket.keys) {
      if (key is String && key.startsWith(_elderlyPrefix)) {
        final raw = _bucket.get(key);
        if (raw != null) {
          result.add(
            ElderlyProfileModel.fromJson(ModelValidation.coerceMap(raw)),
          );
        }
      }
    }
    return result;
  }

  Future<void> saveCaregiverProfile(CaregiverProfileModel profile) async {
    await _bucket.put('$_caregiverPrefix${profile.userId}', profile.toJson());
  }

  CaregiverProfileModel? getCaregiverProfile(String userId) {
    final raw = _bucket.get('$_caregiverPrefix$userId');
    if (raw == null) return null;
    return CaregiverProfileModel.fromJson(ModelValidation.coerceMap(raw));
  }

  List<CaregiverProfileModel> getAllCaregiverProfiles() {
    final result = <CaregiverProfileModel>[];
    for (final key in _bucket.keys) {
      if (key is String && key.startsWith(_caregiverPrefix)) {
        final raw = _bucket.get(key);
        if (raw != null) {
          result.add(
            CaregiverProfileModel.fromJson(ModelValidation.coerceMap(raw)),
          );
        }
      }
    }
    return result;
  }

  Future<void> deleteUserProfiles(String userId) async {
    await _bucket.deleteAll([
      '$_userPrefix$userId',
      '$_elderlyPrefix$userId',
      '$_caregiverPrefix$userId',
    ]);
  }
}
