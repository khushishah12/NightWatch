import 'package:nightwatch/models/check_in_model.dart';
import 'package:nightwatch/models/model_validation.dart';
import 'package:nightwatch/storage/local_database_service.dart';

/// Persists and retrieves [CheckInModel] entries locally.
class CheckInRepository {
  CheckInRepository({required LocalDatabaseService database})
    : _bucket = database.checkInsBucket;

  final StorageBucket _bucket;

  int get count => _bucket.length;

  Future<void> saveCheckIn(CheckInModel checkIn) async {
    await _bucket.put(checkIn.checkInId, checkIn.toJson());
  }

  Future<void> saveBatch(List<CheckInModel> checkIns) async {
    if (checkIns.isEmpty) return;
    await _bucket.putAll({
      for (final item in checkIns) item.checkInId: item.toJson(),
    });
  }

  CheckInModel? getById(String checkInId) {
    final raw = _bucket.get(checkInId);
    if (raw == null) return null;
    return CheckInModel.fromJson(ModelValidation.coerceMap(raw));
  }

  /// Returns check-ins ordered newest-first.
  List<CheckInModel> getCheckIns({String? userId, int limit = 100}) {
    final items = LocalDatabaseService.decodeAll(
      _bucket,
      CheckInModel.fromJson,
    ).where((item) => userId == null || item.userId == userId).toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

    return items.take(limit).toList(growable: false);
  }

  CheckInModel? getLatestCheckIn({String? userId}) {
    final list = getCheckIns(userId: userId, limit: 1);
    return list.isEmpty ? null : list.first;
  }

  Future<void> clear() => _bucket.clear();
}
