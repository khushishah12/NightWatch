# NightWatch – Amazon DynamoDB Activation Guide (17 December)

> **Preparation Mode Notice:** All DynamoDB schemas, mappers, offline sync queues, and tests were prepared locally with zero live AWS connections, zero AWS table modifications, and zero embedded credentials. Only Amazon DynamoDB is used (no Lambda, API Gateway, SNS, SQS, Cognito, S3, CloudWatch, SAM, or CDK).

---

## 1. Security Limitations of Direct Flutter-to-DynamoDB Access

Accessing Amazon DynamoDB directly from a client mobile app without an intermediate backend or AWS token vending service carries important security constraints:

1. **No Embedded Static Keys:** Long-lived IAM Access Key IDs and Secret Access Keys must **never** be hardcoded in Dart files, `assets/`, Android resources, or committed to GitHub — compiled APKs can be reverse-engineered to extract embedded secrets.
2. **Row-Level Authorization Limitation:** Without a backend API or IAM identity federation layer, DynamoDB table credentials on a client device cannot enforce per-user fine-grained authorization unless scoped using a short-lived authorized session mechanism injected securely at runtime (never stored in version control).
3. **Preparation Safeguard:** By default (`DynamoDbConfig.preparation`), `enabled = false` and `preparationMode = true`, which routes all calls through `PreparationModeDynamoDbTransport` and refuses network calls until explicitly activated on 17 December.

---

## 2. Step-by-Step Activation on 17 December

### Step 1: Configure AWS Region
Select the target AWS Region closest to your elderly users (for India: `ap-south-1` Mumbai). In `DynamoDbConfig` (`lib/core/configuration/dynamodb_config.dart`), set `region: 'ap-south-1'`.

### Step 2: Configure Authorized Runtime DynamoDB Access
Implement `DynamoDbCredentialsProvider` (in `lib/core/configuration/dynamodb_config.dart`) so runtime-authorized ephemeral credentials (`DynamoDbRuntimeCredentials(accessKeyId, secretAccessKey, sessionToken)`) are supplied at runtime outside source control (e.g., injected via `--dart-define` during secure authorized demo runs or retrieved in memory from an authorized runtime source — **never** committed to source files).

Override `dynamoDbCredentialsProvider` in `ProviderScope` or `lib/providers/data_providers.dart`.

### Step 3: Create Required DynamoDB Tables Manually in AWS Console

Create **two** DynamoDB tables using **On-Demand** capacity mode (Billing mode: *On-demand* recommended for bursty monitoring traffic):

#### Table 1: `nightwatch_records`
- **Partition key:** `pk` (`String`)
- **Sort key:** `sk` (`String`)
- **Time to Live (TTL):** Enable TTL on attribute `ttl_epoch` (after creation under *Additional settings → Time to Live*)
- **Global Secondary Indexes (GSIs):**
  1. **Index name:** `gsi1_caregiver_connections`
     - **Partition key:** `gsi1pk` (`String`)
     - **Sort key:** `gsi1sk` (`String`)
     - **Projection:** `ALL`
  2. **Index name:** `gsi2_user_timeline`
     - **Partition key:** `gsi2pk` (`String`)
     - **Sort key:** `gsi2sk` (`String`)
     - **Projection:** `ALL`

#### Table 2: `nightwatch_sensor_readings`
- **Partition key:** `pk` (`String`)
- **Sort key:** `sk` (`String`)
- **Time to Live (TTL):** Enable TTL on attribute `ttl_epoch` (expires raw sensor points after 30 days by default)
- **Global Secondary Index (GSI):**
  1. **Index name:** `gsi1_sensor_type_date`
     - **Partition key:** `gsi1pk` (`String`)
     - **Sort key:** `gsi1sk` (`String`)
     - **Projection:** `ALL`

### Step 4: Configure Table Names in the Application
Confirm `DynamoDbTableNames` inside `DynamoDbConfig`:
- `recordsTable: 'nightwatch_records'`
- `sensorReadingsTable: 'nightwatch_sensor_readings'`
- `gsi1CaregiverIndex: 'gsi1_caregiver_connections'`
- `gsi2UserTimelineIndex: 'gsi2_user_timeline'`
- `gsi1SensorTypeDateIndex: 'gsi1_sensor_type_date'`

### Step 5: Enable the DynamoDB Connection
Update `dynamoDbConfigProvider` in `lib/providers/data_providers.dart` (or override at startup):
```dart
DynamoDbConfig(
  enabled: true,
  preparationMode: false,
  region: 'ap-south-1',
)
```
When `enabled: true` and `preparationMode: false`, `dynamoDbTransportProvider` automatically switches from `PreparationModeDynamoDbTransport` to `HttpDynamoDbTransport`.

### Step 6: Upload Actual NightWatch Records
Call `ref.read(dynamoDbDataSyncRepositoryProvider).syncPendingRecords(...)` or use `DynamoDBRepository` methods (`saveUser`, `saveFamilyConnection`, `batchSaveSensorReadings`, `uploadMonitoringPayload`, etc.). Sensor readings are automatically chunked into 25-item `BatchWriteItem` calls with retry, and events/check-ins/summaries use conditional `attribute_not_exists(pk) AND attribute_not_exists(sk)` idempotency.

### Step 7: Retrieve Records for a Selected Date
Use `DynamoDBRepository`:
- `getDailyBundleForDate(userId: ..., date: selectedDate)`
- `getSensorReadingsForDate(userId: ..., date: selectedDate, sensorType: ..., pageSize: 50, exclusiveStartKey: ...)`
- `getActivitySummariesForDate(userId: ..., date: selectedDate)`
- `getSafetyEventsForDate(userId: ..., date: selectedDate)`
- `getCheckInsForDate(userId: ..., date: selectedDate)`

### Step 8: Verify in AWS Console
1. Open **AWS Console → DynamoDB → Tables → Explore items**.
2. Inspect `nightwatch_records` (query `pk = USER#<user_id>` or `pk = USER#<user_id>#DATE#<YYYY-MM-DD>` or GSI `gsi1_caregiver_connections` for `CAREGIVER#<id>`).
3. Inspect `nightwatch_sensor_readings` (query `pk = SENSOR#<user_id>#DATE#<YYYY-MM-DD>`).
