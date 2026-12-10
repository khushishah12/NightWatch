import 'dart:math';

import 'package:nightwatch/data/demo_data.dart';
import 'package:nightwatch/models/connection_models.dart';
import 'package:nightwatch/models/model_validation.dart';
import 'package:nightwatch/storage/local_database_service.dart';
import 'package:uuid/uuid.dart';

/// Repository abstraction for NightWatch family/caregiver–elderly links.
///
/// Phase 7 provides [LocalConnectionRepository] for same-device demonstration.
/// Later backend integration can swap this implementation without changing UI.
abstract class ConnectionRepository {
  Future<ConnectionCodeModel> generateConnectionCode({
    required String elderlyUserId,
    required String elderlyName,
    String elderlyRelationship = 'Father',
    String elderlyPhone = '(555) 234-5678',
    Duration validFor = const Duration(hours: 24),
    DateTime? now,
  });

  ConnectionCodeModel? getActiveConnectionCode({
    required String elderlyUserId,
    DateTime? now,
  });

  ConnectionCodeModel? lookupCode(String code, {DateTime? now});

  Future<FamilyConnectionModel> requestAccessByCode({
    required String code,
    required String caregiverUserId,
    required String caregiverName,
    String caregiverRelationship = 'Family Member',
    DateTime? now,
  });

  Future<FamilyConnectionModel> requestAccessByPhone({
    required String phoneNumber,
    required String caregiverUserId,
    required String caregiverName,
    String caregiverRelationship = 'Family Member',
    DateTime? now,
  });

  Future<FamilyConnectionModel?> approveRequest(
    String connectionId, {
    bool isPrimary = false,
    bool shareCheckIns = true,
    bool shareActivitySummaries = true,
    bool shareIncidentAlerts = true,
    bool shareDeviceStatus = true,
    DateTime? now,
  });

  Future<FamilyConnectionModel?> rejectRequest(
    String connectionId, {
    DateTime? now,
  });

  Future<FamilyConnectionModel?> revokeConsent(
    String connectionId, {
    DateTime? now,
  });

  Future<void> withdrawRequest(String connectionId);

  List<FamilyConnectionModel> getIncomingRequestsForElderly(
    String elderlyUserId,
  );

  List<FamilyConnectionModel> getConnectedCaregiversForElderly(
    String elderlyUserId,
  );

  List<FamilyConnectionModel> getOutgoingRequestsForCaregiver(
    String caregiverUserId,
  );

  List<FamilyConnectionModel> getApprovedElderlyForCaregiver(
    String caregiverUserId,
  );

  List<FamilyConnectionModel> getAllConnections();

  Future<void> seedDemoDefaultsIfNeeded();

  Future<void> clear();
}

/// Local-only Hive-backed [ConnectionRepository] simulating same-device linking.
///
/// Independently installed phones cannot synchronize through local storage alone;
/// a cloud backend is required for cross-device pairing.
class LocalConnectionRepository implements ConnectionRepository {
  LocalConnectionRepository({
    required LocalDatabaseService database,
    Uuid? uuid,
    Random? random,
  }) : _bucket = database.profilesBucket,
       _uuid = uuid ?? const Uuid(),
       _random = random ?? Random();

  final StorageBucket _bucket;
  final Uuid _uuid;
  final Random _random;

  static const String _connPrefix = 'conn:';
  static const String _codePrefix = 'code:';
  static const String _seededKey = 'conn_meta:seeded';

  String _connKey(String id) => '$_connPrefix$id';
  String _codeKey(String code) => '$_codePrefix${code.trim().toUpperCase()}';

  @override
  Future<ConnectionCodeModel> generateConnectionCode({
    required String elderlyUserId,
    required String elderlyName,
    String elderlyRelationship = 'Father',
    String elderlyPhone = '(555) 234-5678',
    Duration validFor = const Duration(hours: 24),
    DateTime? now,
  }) async {
    final nowUtc = (now ?? DateTime.now()).toUtc();
    // Remove previous active codes for this elderly profile so rotation stays clean
    final staleKeys = <String>[];
    for (final key in _bucket.keys) {
      if (key is String && key.startsWith(_codePrefix)) {
        final raw = _bucket.get(key);
        if (raw != null) {
          try {
            final decoded = ConnectionCodeModel.fromJson(
              ModelValidation.coerceMap(raw),
            );
            if (decoded.elderlyUserId == elderlyUserId) {
              staleKeys.add(key);
            }
          } catch (_) {}
        }
      }
    }
    if (staleKeys.isNotEmpty) {
      await _bucket.deleteAll(staleKeys);
    }

    final digits = 1000 + _random.nextInt(9000);
    final code = 'NW-$digits';
    final record = ConnectionCodeModel(
      code: code,
      elderlyUserId: elderlyUserId,
      elderlyName: elderlyName,
      elderlyRelationship: elderlyRelationship,
      elderlyPhone: elderlyPhone,
      generatedAt: nowUtc,
      expiresAt: nowUtc.add(validFor),
    );
    await _bucket.put(_codeKey(code), record.toJson());
    return record;
  }

  @override
  ConnectionCodeModel? getActiveConnectionCode({
    required String elderlyUserId,
    DateTime? now,
  }) {
    final nowUtc = (now ?? DateTime.now()).toUtc();
    ConnectionCodeModel? latest;
    for (final key in _bucket.keys) {
      if (key is String && key.startsWith(_codePrefix)) {
        final raw = _bucket.get(key);
        if (raw == null) continue;
        try {
          final parsed = ConnectionCodeModel.fromJson(
            ModelValidation.coerceMap(raw),
          );
          if (parsed.elderlyUserId == elderlyUserId && !parsed.isExpiredAt(nowUtc)) {
            if (latest == null ||
                parsed.generatedAt.isAfter(latest.generatedAt)) {
              latest = parsed;
            }
          }
        } catch (_) {}
      }
    }
    return latest;
  }

  @override
  ConnectionCodeModel? lookupCode(String code, {DateTime? now}) {
    final raw = _bucket.get(_codeKey(code));
    if (raw == null) return null;
    try {
      final parsed = ConnectionCodeModel.fromJson(ModelValidation.coerceMap(raw));
      final nowUtc = (now ?? DateTime.now()).toUtc();
      if (parsed.isExpiredAt(nowUtc)) return null;
      return parsed;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<FamilyConnectionModel> requestAccessByCode({
    required String code,
    required String caregiverUserId,
    required String caregiverName,
    String caregiverRelationship = 'Family Member',
    DateTime? now,
  }) async {
    final normalized = code.trim().toUpperCase();
    if (normalized.length < 4) {
      throw ArgumentError.value(code, 'code', 'Connection code is too short.');
    }
    final matchedCode = lookupCode(normalized, now: now);
    final nowUtc = (now ?? DateTime.now()).toUtc();

    final connection = FamilyConnectionModel.create(
      connectionId: _uuid.v4(),
      elderlyUserId: matchedCode?.elderlyUserId ?? 'elderly_001',
      elderlyName: matchedCode?.elderlyName ?? 'Arthur Miller',
      elderlyRelationship: matchedCode?.elderlyRelationship ?? 'Father',
      elderlyPhone: matchedCode?.elderlyPhone ?? '(555) 234-5678',
      caregiverUserId: caregiverUserId,
      caregiverName: caregiverName,
      caregiverRelationship: caregiverRelationship,
      connectionCode: normalized,
      status: ConnectionLinkStatus.pending,
      now: nowUtc,
    );

    await _bucket.put(_connKey(connection.connectionId), connection.toJson());
    return connection;
  }

  @override
  Future<FamilyConnectionModel> requestAccessByPhone({
    required String phoneNumber,
    required String caregiverUserId,
    required String caregiverName,
    String caregiverRelationship = 'Family Member',
    DateTime? now,
  }) async {
    final trimmed = phoneNumber.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(
        phoneNumber,
        'phoneNumber',
        'Phone number cannot be empty.',
      );
    }
    final connection = FamilyConnectionModel.create(
      connectionId: _uuid.v4(),
      elderlyUserId: 'elderly_001',
      elderlyName: 'Elderly Invite ($trimmed)',
      elderlyRelationship: 'Loved One',
      elderlyPhone: trimmed,
      caregiverUserId: caregiverUserId,
      caregiverName: caregiverName,
      caregiverRelationship: caregiverRelationship,
      status: ConnectionLinkStatus.pending,
      now: now,
    );
    await _bucket.put(_connKey(connection.connectionId), connection.toJson());
    return connection;
  }

  Future<FamilyConnectionModel?> _updateStatus(
    String connectionId,
    ConnectionLinkStatus status, {
    bool? isPrimary,
    bool? shareCheckIns,
    bool? shareActivitySummaries,
    bool? shareIncidentAlerts,
    bool? shareDeviceStatus,
    DateTime? now,
  }) async {
    final raw = _bucket.get(_connKey(connectionId));
    if (raw == null) return null;
    final existing = FamilyConnectionModel.fromJson(
      ModelValidation.coerceMap(raw),
    );
    final updated = existing.copyWith(
      status: status,
      isPrimary: isPrimary,
      shareCheckIns: shareCheckIns,
      shareActivitySummaries: shareActivitySummaries,
      shareIncidentAlerts: shareIncidentAlerts,
      shareDeviceStatus: shareDeviceStatus,
      updatedAt: now,
    );
    await _bucket.put(_connKey(connectionId), updated.toJson());
    return updated;
  }

  @override
  Future<FamilyConnectionModel?> approveRequest(
    String connectionId, {
    bool isPrimary = false,
    bool shareCheckIns = true,
    bool shareActivitySummaries = true,
    bool shareIncidentAlerts = true,
    bool shareDeviceStatus = true,
    DateTime? now,
  }) {
    return _updateStatus(
      connectionId,
      ConnectionLinkStatus.approved,
      isPrimary: isPrimary,
      shareCheckIns: shareCheckIns,
      shareActivitySummaries: shareActivitySummaries,
      shareIncidentAlerts: shareIncidentAlerts,
      shareDeviceStatus: shareDeviceStatus,
      now: now,
    );
  }

  @override
  Future<FamilyConnectionModel?> rejectRequest(
    String connectionId, {
    DateTime? now,
  }) {
    return _updateStatus(connectionId, ConnectionLinkStatus.rejected, now: now);
  }

  @override
  Future<FamilyConnectionModel?> revokeConsent(
    String connectionId, {
    DateTime? now,
  }) {
    return _updateStatus(connectionId, ConnectionLinkStatus.revoked, now: now);
  }

  @override
  Future<void> withdrawRequest(String connectionId) async {
    await _bucket.delete(_connKey(connectionId));
  }

  @override
  List<FamilyConnectionModel> getAllConnections() {
    final results = <FamilyConnectionModel>[];
    for (final key in _bucket.keys) {
      if (key is String && key.startsWith(_connPrefix)) {
        final raw = _bucket.get(key);
        if (raw == null) continue;
        try {
          results.add(
            FamilyConnectionModel.fromJson(ModelValidation.coerceMap(raw)),
          );
        } catch (_) {}
      }
    }
    results.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return results;
  }

  @override
  List<FamilyConnectionModel> getIncomingRequestsForElderly(
    String elderlyUserId,
  ) {
    return getAllConnections()
        .where(
          (c) =>
              c.elderlyUserId == elderlyUserId &&
              c.status == ConnectionLinkStatus.pending,
        )
        .toList(growable: false);
  }

  @override
  List<FamilyConnectionModel> getConnectedCaregiversForElderly(
    String elderlyUserId,
  ) {
    return getAllConnections()
        .where(
          (c) =>
              c.elderlyUserId == elderlyUserId &&
              c.status == ConnectionLinkStatus.approved,
        )
        .toList(growable: false);
  }

  @override
  List<FamilyConnectionModel> getOutgoingRequestsForCaregiver(
    String caregiverUserId,
  ) {
    return getAllConnections()
        .where((c) => c.caregiverUserId == caregiverUserId)
        .toList(growable: false);
  }

  @override
  List<FamilyConnectionModel> getApprovedElderlyForCaregiver(
    String caregiverUserId,
  ) {
    return getAllConnections()
        .where(
          (c) =>
              c.caregiverUserId == caregiverUserId &&
              c.status == ConnectionLinkStatus.approved,
        )
        .toList(growable: false);
  }

  @override
  Future<void> seedDemoDefaultsIfNeeded() async {
    if (_bucket.get(_seededKey) != null) return;
    final nowUtc = DateTime.now().toUtc();

    final demoCode = ConnectionCodeModel(
      code: DemoData.demoConnectionCode,
      elderlyUserId: 'elderly_001',
      elderlyName: 'Arthur Miller',
      elderlyRelationship: 'Father',
      elderlyPhone: '(555) 234-5678',
      generatedAt: nowUtc,
      expiresAt: nowUtc.add(const Duration(hours: 24)),
    );
    await _bucket.put(_codeKey(demoCode.code), demoCode.toJson());

    final seeds = [
      FamilyConnectionModel.create(
        connectionId: 'conn_arthur_sarah',
        elderlyUserId: 'elderly_001',
        elderlyName: 'Arthur Miller',
        elderlyRelationship: 'Father',
        elderlyPhone: '(555) 234-5678',
        caregiverUserId: 'caregiver_001',
        caregiverName: 'Sarah Miller',
        caregiverRelationship: 'Daughter',
        connectionCode: DemoData.demoConnectionCode,
        status: ConnectionLinkStatus.approved,
        isPrimary: true,
        now: nowUtc.subtract(const Duration(days: 5)),
      ),
      FamilyConnectionModel.create(
        connectionId: 'conn_eleanor_sarah',
        elderlyUserId: 'eleanor',
        elderlyName: 'Eleanor Vance',
        elderlyRelationship: 'Mother-in-law',
        elderlyPhone: '(555) 719-4021',
        caregiverUserId: 'caregiver_001',
        caregiverName: 'Sarah Miller',
        caregiverRelationship: 'Daughter-in-law',
        connectionCode: 'NW-7731',
        status: ConnectionLinkStatus.approved,
        isPrimary: true,
        now: nowUtc.subtract(const Duration(days: 3)),
      ),
      FamilyConnectionModel.create(
        connectionId: 'conn_arthur_david',
        elderlyUserId: 'elderly_001',
        elderlyName: 'Arthur Miller',
        elderlyRelationship: 'Father',
        elderlyPhone: '(555) 234-5678',
        caregiverUserId: 'caregiver_002',
        caregiverName: 'David Miller',
        caregiverRelationship: 'Son',
        status: ConnectionLinkStatus.approved,
        isPrimary: false,
        now: nowUtc.subtract(const Duration(days: 4)),
      ),
      FamilyConnectionModel.create(
        connectionId: 'req-emma',
        elderlyUserId: 'elderly_001',
        elderlyName: 'Arthur Miller',
        elderlyRelationship: 'Father',
        elderlyPhone: '(555) 234-5678',
        caregiverUserId: 'caregiver_003',
        caregiverName: 'Emma Miller',
        caregiverRelationship: 'Granddaughter',
        status: ConnectionLinkStatus.pending,
        now: nowUtc.subtract(const Duration(hours: 2)),
      ),
    ];

    for (final item in seeds) {
      await _bucket.put(_connKey(item.connectionId), item.toJson());
    }
    await _bucket.put(_seededKey, {'seeded': true});
  }

  @override
  Future<void> clear() async {
    final keysToDelete = _bucket.keys
        .whereType<String>()
        .where(
          (k) =>
              k.startsWith(_connPrefix) ||
              k.startsWith(_codePrefix) ||
              k == _seededKey,
        )
        .toList();
    await _bucket.deleteAll(keysToDelete);
  }
}
