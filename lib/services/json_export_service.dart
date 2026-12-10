import 'dart:convert';
import 'dart:io';

import 'package:nightwatch/core/constants/app_constants.dart';
import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:nightwatch/models/activity_summary_model.dart';
import 'package:nightwatch/models/monitoring_payload_model.dart';
import 'package:nightwatch/models/safety_event_model.dart';
import 'package:nightwatch/models/sensor_reading_model.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Exception thrown when JSON serialization or local file export fails.
class JsonExportException implements Exception {
  const JsonExportException(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() =>
      cause == null ? 'JsonExportException: $message' : 'JsonExportException: $message ($cause)';
}

/// Metadata returned after writing a validated JSON export file locally.
class JsonExportResult {
  const JsonExportResult({
    required this.filePath,
    required this.fileName,
    required this.exportType,
    required this.recordCount,
    required this.exportedAt,
    required this.byteSize,
    required this.jsonContent,
  });

  final String filePath;
  final String fileName;
  final String exportType;
  final int recordCount;
  final DateTime exportedAt;
  final int byteSize;
  final String jsonContent;
}

/// Exports versioned NightWatch telemetry, events, and monitoring payloads
/// to unique local JSON files for inspection and Phase 3 verification.
class JsonExportService {
  JsonExportService({
    Future<Directory> Function()? directoryProvider,
    Uuid? uuid,
  }) : _directoryProvider = directoryProvider ?? _defaultExportDirectory,
       _uuid = uuid ?? const Uuid();

  final Future<Directory> Function() _directoryProvider;
  final Uuid _uuid;

  static Future<Directory> _defaultExportDirectory() async {
    final docsDir = await getApplicationDocumentsDirectory();
    return Directory('${docsDir.path}${Platform.pathSeparator}nightwatch_exports');
  }

  Future<JsonExportResult> exportSensorReadings(
    List<SensorReadingModel> readings, {
    bool pretty = true,
    String? userId,
  }) async {
    return _exportEnvelope(
      category: 'sensor_readings',
      userId: userId,
      records: readings.map((r) => r.toJson()).toList(growable: false),
      pretty: pretty,
    );
  }

  Future<JsonExportResult> exportActivitySummaries(
    List<ActivitySummaryModel> summaries, {
    bool pretty = true,
    String? userId,
  }) async {
    return _exportEnvelope(
      category: 'activity_summaries',
      userId: userId,
      records: summaries.map((s) => s.toJson()).toList(growable: false),
      pretty: pretty,
    );
  }

  Future<JsonExportResult> exportSafetyEvents(
    List<SafetyEventModel> events, {
    bool pretty = true,
    String? userId,
  }) async {
    return _exportEnvelope(
      category: 'safety_events',
      userId: userId,
      records: events.map((e) => e.toJson()).toList(growable: false),
      pretty: pretty,
    );
  }

  Future<JsonExportResult> exportMonitoringPayload(
    MonitoringPayloadModel payload, {
    bool pretty = true,
  }) async {
    final exportedAt = DateTime.now().toUtc();
    final map = payload.toJson();
    final recordCount =
        payload.sensorReadings.length +
        payload.activitySummaries.length +
        payload.safetyEvents.length +
        payload.checkIns.length;

    return _writeJsonDocument(
      category: 'monitoring_payload',
      data: map,
      recordCount: recordCount,
      exportedAt: exportedAt,
      pretty: pretty,
    );
  }

  Future<JsonExportResult> exportMonitoringPayloadBatch(
    List<MonitoringPayloadModel> payloads, {
    bool pretty = true,
  }) async {
    final exportedAt = DateTime.now().toUtc();
    final envelope = <String, dynamic>{
      'schema_version': AppConstants.monitoringPayloadSchemaVersion,
      'batch_id': _uuid.v4(),
      'export_type': 'monitoring_payload_batch',
      'exported_at': DateTimeUtils.toUtcIsoString(exportedAt),
      'batch_count': payloads.length,
      'payloads': payloads.map((p) => p.toJson()).toList(growable: false),
    };
    return _writeJsonDocument(
      category: 'monitoring_payload_batch',
      data: envelope,
      recordCount: payloads.length,
      exportedAt: exportedAt,
      pretty: pretty,
    );
  }

  /// Exports any pre-validated JSON encodable object directly (useful for error testing).
  Future<JsonExportResult> exportRawEncodable({
    required String category,
    required Object data,
    required int recordCount,
    bool pretty = true,
  }) {
    return _writeJsonDocument(
      category: category,
      data: data,
      recordCount: recordCount,
      exportedAt: DateTime.now().toUtc(),
      pretty: pretty,
    );
  }

  Future<List<File>> listExportedFiles() async {
    final dir = await _directoryProvider();
    if (!await dir.exists()) return const [];
    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.toLowerCase().endsWith('.json'))
        .toList()
      ..sort((a, b) => b.path.compareTo(a.path));
    return files;
  }

  Future<JsonExportResult> _exportEnvelope({
    required String category,
    String? userId,
    required List<Map<String, dynamic>> records,
    required bool pretty,
  }) {
    final exportedAt = DateTime.now().toUtc();
    final envelope = <String, dynamic>{
      'schema_version': AppConstants.monitoringPayloadSchemaVersion,
      'export_id': _uuid.v4(),
      'export_type': category,
      if (userId != null && userId.trim().isNotEmpty) 'user_id': userId.trim(),
      'exported_at': DateTimeUtils.toUtcIsoString(exportedAt),
      'record_count': records.length,
      'records': records,
    };
    return _writeJsonDocument(
      category: category,
      data: envelope,
      recordCount: records.length,
      exportedAt: exportedAt,
      pretty: pretty,
    );
  }

  Future<JsonExportResult> _writeJsonDocument({
    required String category,
    required Object data,
    required int recordCount,
    required DateTime exportedAt,
    required bool pretty,
  }) async {
    final String encoded;
    try {
      final encoder = pretty
          ? const JsonEncoder.withIndent('  ')
          : const JsonEncoder();
      encoded = encoder.convert(data);
      // Verify round-trip parseability before saving to disk.
      jsonDecode(encoded);
    } on JsonUnsupportedObjectError catch (e) {
      throw JsonExportException(
        'Unable to serialize "$category" to valid JSON.',
        e,
      );
    } on FormatException catch (e) {
      throw JsonExportException(
        'Generated invalid JSON content for "$category".',
        e,
      );
    } catch (e) {
      throw JsonExportException(
        'Unexpected JSON serialization failure for "$category".',
        e,
      );
    }

    try {
      final dir = await _directoryProvider();
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      final timestampPart = DateTimeUtils.formatCompactUtcTimestamp(exportedAt);
      final uniqueSuffix = _uuid.v4().split('-').first;
      final fileName = 'nightwatch_${category}_${timestampPart}_$uniqueSuffix.json';
      final filePath = '${dir.path}${Platform.pathSeparator}$fileName';
      final file = File(filePath);
      await file.writeAsString(encoded, flush: true);
      final bytes = await file.length();

      return JsonExportResult(
        filePath: file.path,
        fileName: fileName,
        exportType: category,
        recordCount: recordCount,
        exportedAt: exportedAt,
        byteSize: bytes,
        jsonContent: encoded,
      );
    } on FileSystemException catch (e) {
      throw JsonExportException(
        'Failed to write "$category" JSON export to local storage.',
        e,
      );
    }
  }
}
