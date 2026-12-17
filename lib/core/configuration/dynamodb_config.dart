/// Configuration and table/index naming for NightWatch's Amazon DynamoDB
/// integration (Preparation Mode on 16 December; activation on 17 December).
///
/// SECURITY: Never embed real AWS access keys, secret keys, or session tokens
/// in source code or commit them to version control.
class DynamoDbTableNames {
  const DynamoDbTableNames({
    this.recordsTable = 'nightwatch_records',
    this.sensorReadingsTable = 'nightwatch_sensor_readings',
    this.gsi1CaregiverIndex = 'gsi1_caregiver_connections',
    this.gsi2UserTimelineIndex = 'gsi2_user_timeline',
    this.gsi1SensorTypeDateIndex = 'gsi1_sensor_type_date',
  });

  final String recordsTable;
  final String sensorReadingsTable;
  final String gsi1CaregiverIndex;
  final String gsi2UserTimelineIndex;
  final String gsi1SensorTypeDateIndex;
}

/// TTL retention periods (in days) mapped to DynamoDB `ttl_epoch` (Unix seconds).
class DynamoDbRetentionPolicy {
  const DynamoDbRetentionPolicy({
    this.sensorReadingsTtlDays = 30,
    this.activitySummariesTtlDays = 180,
    this.checkInsTtlDays = 180,
    this.monitoringStatusTtlDays = 90,
  });

  final int sensorReadingsTtlDays;
  final int activitySummariesTtlDays;
  final int checkInsTtlDays;
  final int monitoringStatusTtlDays;

  int? ttlEpochForDays(int days, DateTime referenceUtc) {
    if (days <= 0) return null;
    return referenceUtc.toUtc().add(Duration(days: days)).millisecondsSinceEpoch ~/
        1000;
  }
}

/// Ephemeral runtime AWS credentials holder supplied outside source control
/// on activation (17 December). Never serialize or commit credentials.
class DynamoDbRuntimeCredentials {
  const DynamoDbRuntimeCredentials({
    required this.accessKeyId,
    required this.secretAccessKey,
    this.sessionToken,
  });

  final String accessKeyId;
  final String secretAccessKey;
  final String? sessionToken;

  bool get isValid =>
      accessKeyId.trim().isNotEmpty && secretAccessKey.trim().isNotEmpty;
}

/// Abstraction for obtaining temporary/runtime AWS credentials when enabled.
abstract class DynamoDbCredentialsProvider {
  Future<DynamoDbRuntimeCredentials?> getCredentials();
}

/// Default preparation-mode provider returning null (no credentials stored).
class UnconfiguredDynamoDbCredentialsProvider
    implements DynamoDbCredentialsProvider {
  const UnconfiguredDynamoDbCredentialsProvider();

  @override
  Future<DynamoDbRuntimeCredentials?> getCredentials() async => null;
}

/// Central Amazon DynamoDB integration configuration.
class DynamoDbConfig {
  const DynamoDbConfig({
    this.enabled = false,
    this.preparationMode = true,
    this.region = 'ap-south-1',
    this.endpointOverride,
    this.tables = const DynamoDbTableNames(),
    this.retention = const DynamoDbRetentionPolicy(),
    this.maxBatchWriteSize = 25,
    this.defaultPageSize = 50,
    this.maxRetryAttempts = 3,
    this.requestTimeout = const Duration(seconds: 12),
  });

  /// Must remain `false` during 16 Dec Preparation Mode. Flip to `true` on 17 Dec
  /// once tables and authorized runtime access are configured.
  final bool enabled;

  /// Explicitly marks preparation mode so live AWS requests are blocked even if
  /// accidentally triggered before 17 December.
  final bool preparationMode;

  /// AWS Region configured on 17 December (defaulted to `ap-south-1` for India).
  final String region;

  /// Optional custom endpoint (e.g., local DynamoDB emulator on 17 Dec testing).
  final String? endpointOverride;

  final DynamoDbTableNames tables;
  final DynamoDbRetentionPolicy retention;

  /// DynamoDB `BatchWriteItem` hard cap is 25 PutRequest/DeleteRequest items.
  final int maxBatchWriteSize;
  final int defaultPageSize;
  final int maxRetryAttempts;
  final Duration requestTimeout;

  Uri get serviceEndpoint {
    final custom = endpointOverride?.trim();
    if (custom != null && custom.isNotEmpty) {
      return Uri.parse(custom);
    }
    return Uri.https('dynamodb.$region.amazonaws.com', '/');
  }

  String get hostHeader => serviceEndpoint.hasPort
      ? '${serviceEndpoint.host}:${serviceEndpoint.port}'
      : serviceEndpoint.host;

  bool get canAttemptLiveNetworkCalls => enabled && !preparationMode;

  DynamoDbConfig copyWith({
    bool? enabled,
    bool? preparationMode,
    String? region,
    String? endpointOverride,
    DynamoDbTableNames? tables,
    DynamoDbRetentionPolicy? retention,
    int? maxBatchWriteSize,
    int? defaultPageSize,
    int? maxRetryAttempts,
    Duration? requestTimeout,
  }) {
    return DynamoDbConfig(
      enabled: enabled ?? this.enabled,
      preparationMode: preparationMode ?? this.preparationMode,
      region: region ?? this.region,
      endpointOverride: endpointOverride ?? this.endpointOverride,
      tables: tables ?? this.tables,
      retention: retention ?? this.retention,
      maxBatchWriteSize: maxBatchWriteSize ?? this.maxBatchWriteSize,
      defaultPageSize: defaultPageSize ?? this.defaultPageSize,
      maxRetryAttempts: maxRetryAttempts ?? this.maxRetryAttempts,
      requestTimeout: requestTimeout ?? this.requestTimeout,
    );
  }

  static const DynamoDbConfig preparation = DynamoDbConfig(
    enabled: false,
    preparationMode: true,
    region: 'ap-south-1',
  );
}
