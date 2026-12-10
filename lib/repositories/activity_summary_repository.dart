import 'package:nightwatch/models/activity_summary_model.dart';
import 'package:nightwatch/models/model_validation.dart';
import 'package:nightwatch/storage/local_database_service.dart';

/// Persists and queries windowed [ActivitySummaryModel] records locally.
class ActivitySummaryRepository {
  ActivitySummaryRepository({required LocalDatabaseService database})
    : _bucket = database.activitySummariesBucket;

  final StorageBucket _bucket;

  int get count => _bucket.length;

  Future<void> saveSummary(ActivitySummaryModel summary) async {
    await _bucket.put(summary.summaryId, summary.toJson());
  }

  Future<void> saveBatch(List<ActivitySummaryModel> summaries) async {
    if (summaries.isEmpty) return;
    await _bucket.putAll({
      for (final summary in summaries) summary.summaryId: summary.toJson(),
    });
  }

  ActivitySummaryModel? getById(String summaryId) {
    final raw = _bucket.get(summaryId);
    if (raw == null) return null;
    return ActivitySummaryModel.fromJson(ModelValidation.coerceMap(raw));
  }

  /// Returns summaries ordered newest-first by `windowEnd`.
  List<ActivitySummaryModel> getSummaries({
    String? userId,
    int limit = 100,
  }) {
    final items = LocalDatabaseService.decodeAll(
      _bucket,
      ActivitySummaryModel.fromJson,
    ).where((item) => userId == null || item.userId == userId).toList()
      ..sort((a, b) => b.windowEnd.compareTo(a.windowEnd));

    return items.take(limit).toList(growable: false);
  }

  List<ActivitySummaryModel> getSummariesInRange({
    required DateTime start,
    required DateTime end,
    String? userId,
  }) {
    final startUtc = start.toUtc();
    final endUtc = end.toUtc();
    final items = LocalDatabaseService.decodeAll(
      _bucket,
      ActivitySummaryModel.fromJson,
    ).where((item) {
      if (userId != null && item.userId != userId) return false;
      return !item.windowEnd.isBefore(startUtc) &&
          !item.windowStart.isAfter(endUtc);
    }).toList()
      ..sort((a, b) => a.windowStart.compareTo(b.windowStart));
    return items;
  }

  Future<void> clear() => _bucket.clear();
}
