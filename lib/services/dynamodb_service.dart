import 'dart:convert';
import 'dart:io';

import 'package:nightwatch/core/configuration/dynamodb_config.dart';
import 'package:nightwatch/services/dynamodb_attribute_codec.dart';

/// Thrown when DynamoDB live calls are attempted while Preparation Mode is active
/// (prior to the 17 December activation date) or before `enabled = true`.
class DynamoDbPreparationModeException implements Exception {
  const DynamoDbPreparationModeException(this.message);
  final String message;

  @override
  String toString() => 'DynamoDbPreparationModeException: $message';
}

/// Thrown when an idempotent conditional write finds an existing item.
class DynamoDbConditionalCheckFailedException implements Exception {
  const DynamoDbConditionalCheckFailedException(this.message);
  final String message;

  @override
  String toString() => 'DynamoDbConditionalCheckFailedException: $message';
}

/// General failure executing a DynamoDB request or decoding its response.
class DynamoDbOperationException implements Exception {
  const DynamoDbOperationException(
    this.message, {
    this.statusCode,
    this.errorType,
    this.isRetryable = false,
  });

  final String message;
  final int? statusCode;
  final String? errorType;
  final bool isRetryable;

  @override
  String toString() =>
      'DynamoDbOperationException($statusCode, $errorType): $message';
}

class DynamoDbPagedResult<T> {
  const DynamoDbPagedResult({
    required this.items,
    this.lastEvaluatedKey,
    required this.scannedCount,
  });

  final List<T> items;
  final Map<String, dynamic>? lastEvaluatedKey;
  final int scannedCount;

  bool get hasMore =>
      lastEvaluatedKey != null && lastEvaluatedKey!.isNotEmpty;
}

class DynamoDbBatchWriteResult {
  const DynamoDbBatchWriteResult({
    required this.totalSubmitted,
    required this.writtenCount,
    required this.batchesExecuted,
    required this.retriedChunks,
    required this.unprocessedItems,
  });

  final int totalSubmitted;
  final int writtenCount;
  final int batchesExecuted;
  final int retriedChunks;
  final List<Map<String, dynamic>> unprocessedItems;

  bool get allWritten => unprocessedItems.isEmpty;
}

/// Low-level DynamoDB JSON API transport boundary (`X-Amz-Target: DynamoDB_20120810.*`).
abstract class DynamoDbTransport {
  Future<Map<String, dynamic>> execute({
    required DynamoDbConfig config,
    required String action,
    required Map<String, dynamic> requestBody,
  });
}

/// Default Preparation-Mode transport (16 December): blocks every remote AWS call
/// cleanly so local development never touches the user's live AWS account.
class PreparationModeDynamoDbTransport implements DynamoDbTransport {
  const PreparationModeDynamoDbTransport();

  @override
  Future<Map<String, dynamic>> execute({
    required DynamoDbConfig config,
    required String action,
    required Map<String, dynamic> requestBody,
  }) async {
    throw DynamoDbPreparationModeException(
      'DynamoDB action "$action" blocked in Preparation Mode '
      '(enabled=${config.enabled}, preparationMode=${config.preparationMode}). '
      'Activate on 17 December with region, tables, and authorized runtime credentials.',
    );
  }
}

/// Direct HTTPS transport for Amazon DynamoDB JSON 1.0 protocol with SigV4 signing.
/// Only executes network calls when `config.canAttemptLiveNetworkCalls` is true.
class HttpDynamoDbTransport implements DynamoDbTransport {
  HttpDynamoDbTransport({
    required this.credentialsProvider,
    HttpClient Function()? httpClientFactory,
  }) : _httpClientFactory = httpClientFactory ?? HttpClient.new;

  final DynamoDbCredentialsProvider credentialsProvider;
  final HttpClient Function() _httpClientFactory;

  @override
  Future<Map<String, dynamic>> execute({
    required DynamoDbConfig config,
    required String action,
    required Map<String, dynamic> requestBody,
  }) async {
    if (!config.canAttemptLiveNetworkCalls) {
      throw DynamoDbPreparationModeException(
        'Refusing live DynamoDB call "$action" while disabled or in Preparation Mode.',
      );
    }

    final creds = await credentialsProvider.getCredentials();
    if (creds == null || !creds.isValid) {
      throw const DynamoDbOperationException(
        'Missing authorized runtime AWS credentials for DynamoDB.',
        errorType: 'MissingAuthenticationTokenException',
      );
    }

    final payloadJson = jsonEncode(requestBody);
    final target = 'DynamoDB_20120810.$action';
    final headers = DynamoDbSigV4Signer.signRequest(
      credentials: creds,
      region: config.region,
      host: config.hostHeader,
      targetOperation: target,
      bodyJson: payloadJson,
    );

    final client = _httpClientFactory()
      ..connectionTimeout = config.requestTimeout;
    try {
      final req = await client.postUrl(config.serviceEndpoint);
      headers.forEach(req.headers.set);
      req.add(utf8.encode(payloadJson));

      final res = await req.close().timeout(config.requestTimeout);
      final rawBody = await res.transform(utf8.decoder).join();
      final decoded = rawBody.trim().isEmpty
          ? <String, dynamic>{}
          : jsonDecode(rawBody) as Map<String, dynamic>;

      if (res.statusCode >= 200 && res.statusCode < 300) {
        return decoded;
      }

      final type = (decoded['__type'] as String? ?? 'DynamoDbHttpError')
          .split('#')
          .last;
      final msg =
          decoded['message'] as String? ??
          decoded['Message'] as String? ??
          'HTTP ${res.statusCode}';

      if (type == 'ConditionalCheckFailedException') {
        throw DynamoDbConditionalCheckFailedException(msg);
      }

      final retryable = res.statusCode >= 500 ||
          type == 'ProvisionedThroughputExceededException' ||
          type == 'RequestLimitExceeded' ||
          type == 'ThrottlingException';
      throw DynamoDbOperationException(
        msg,
        statusCode: res.statusCode,
        errorType: type,
        isRetryable: retryable,
      );
    } on SocketException catch (e) {
      throw DynamoDbOperationException(
        'Network unreachable while contacting DynamoDB: ${e.message}',
        errorType: 'NetworkException',
        isRetryable: true,
      );
    } finally {
      client.close();
    }
  }
}

/// Complete local in-memory DynamoDB emulator transport for tests & offline prep
/// verification. Simulates tables, GSIs (`IndexName`), conditional `attribute_not_exists`,
/// `BatchWriteItem`, `UnprocessedItems`, sorting, and `ExclusiveStartKey` pagination.
class InMemoryDynamoDbTransport implements DynamoDbTransport {
  final Map<String, Map<String, Map<String, dynamic>>> tables = {};
  int simulateUnprocessedFirstBatchCount = 0;
  bool simulateTransientError = false;
  int totalCalls = 0;

  @override
  Future<Map<String, dynamic>> execute({
    required DynamoDbConfig config,
    required String action,
    required Map<String, dynamic> requestBody,
  }) async {
    totalCalls++;
    if (simulateTransientError) {
      throw const DynamoDbOperationException(
        'Simulated transient DynamoDB throttling error.',
        statusCode: 500,
        errorType: 'ProvisionedThroughputExceededException',
        isRetryable: true,
      );
    }

    return switch (action) {
      'PutItem' => _handlePutItem(requestBody),
      'GetItem' => _handleGetItem(requestBody),
      'UpdateItem' => _handleUpdateItem(requestBody),
      'BatchWriteItem' => _handleBatchWriteItem(requestBody),
      'Query' => _handleQuery(requestBody),
      _ => throw DynamoDbOperationException('Unsupported action: $action'),
    };
  }

  Map<String, Map<String, dynamic>> _table(String name) =>
      tables.putIfAbsent(name, () => <String, Map<String, dynamic>>{});

  String _compositeKey(Map<String, dynamic> item) {
    final pk = DynamoDbAttributeCodec.decodeValue(
          (item['pk'] as Map).cast<String, dynamic>(),
        ) ??
        '';
    final sk = DynamoDbAttributeCodec.decodeValue(
          (item['sk'] as Map).cast<String, dynamic>(),
        ) ??
        '';
    return '$pk||$sk';
  }

  Map<String, dynamic> _handlePutItem(Map<String, dynamic> body) {
    final tableName = body['TableName'] as String;
    final item = (body['Item'] as Map).map(
      (k, v) => MapEntry(k.toString(), (v as Map).cast<String, dynamic>()),
    );
    final condition = body['ConditionExpression'] as String? ?? '';
    final table = _table(tableName);
    final key = _compositeKey(item);

    if (condition.contains('attribute_not_exists') && table.containsKey(key)) {
      throw const DynamoDbConditionalCheckFailedException(
        'The conditional request failed (duplicate pk/sk prevented).',
      );
    }

    table[key] = item;
    return <String, dynamic>{};
  }

  Map<String, dynamic> _handleGetItem(Map<String, dynamic> body) {
    final tableName = body['TableName'] as String;
    final keyMap = (body['Key'] as Map).map(
      (k, v) => MapEntry(k.toString(), (v as Map).cast<String, dynamic>()),
    );
    final key = _compositeKey(keyMap);
    final found = _table(tableName)[key];
    return found == null ? <String, dynamic>{} : {'Item': found};
  }

  Map<String, dynamic> _handleUpdateItem(Map<String, dynamic> body) {
    final tableName = body['TableName'] as String;
    final keyMap = (body['Key'] as Map).map(
      (k, v) => MapEntry(k.toString(), (v as Map).cast<String, dynamic>()),
    );
    final key = _compositeKey(keyMap);
    final table = _table(tableName);
    final existing = Map<String, dynamic>.from(table[key] ?? keyMap);
    final exprValues = (body['ExpressionAttributeValues'] as Map? ?? const {})
        .map(
          (k, v) => MapEntry(k.toString(), (v as Map).cast<String, dynamic>()),
        );
    final exprNames = (body['ExpressionAttributeNames'] as Map? ?? const {})
        .map((k, v) => MapEntry(k.toString(), v.toString()));

    final updateExpr = body['UpdateExpression'] as String? ?? '';
    if (updateExpr.startsWith('SET ')) {
      final assignments = updateExpr.substring(4).split(',');
      for (final part in assignments) {
        final sides = part.split('=');
        if (sides.length != 2) continue;
        final rawField = sides[0].trim();
        final rawVal = sides[1].trim();
        final field = exprNames[rawField] ?? rawField;
        final attrVal = exprValues[rawVal];
        if (attrVal != null) {
          existing[field] = attrVal;
        }
      }
    }
    table[key] = existing;
    return {'Attributes': existing};
  }

  Map<String, dynamic> _handleBatchWriteItem(Map<String, dynamic> body) {
    final reqItems = (body['RequestItems'] as Map).map(
      (k, v) => MapEntry(k.toString(), (v as List).cast<Map<String, dynamic>>()),
    );
    final unprocessed = <String, List<Map<String, dynamic>>>{};

    reqItems.forEach((tableName, requests) {
      final table = _table(tableName);
      for (var i = 0; i < requests.length; i++) {
        if (simulateUnprocessedFirstBatchCount > 0 && i == requests.length - 1) {
          simulateUnprocessedFirstBatchCount--;
          unprocessed.putIfAbsent(tableName, () => []).add(requests[i]);
          continue;
        }
        final put = requests[i]['PutRequest'] as Map<String, dynamic>?;
        if (put != null) {
          final item = (put['Item'] as Map).map(
            (k, v) =>
                MapEntry(k.toString(), (v as Map).cast<String, dynamic>()),
          );
          table[_compositeKey(item)] = item;
        }
      }
    });

    return {
      if (unprocessed.isNotEmpty) 'UnprocessedItems': unprocessed,
    };
  }

  Map<String, dynamic> _handleQuery(Map<String, dynamic> body) {
    final tableName = body['TableName'] as String;
    final indexName = body['IndexName'] as String?;
    final scanForward = body['ScanIndexForward'] as bool? ?? true;
    final limit = body['Limit'] as int?;
    final startKey = body['ExclusiveStartKey'] as Map<String, dynamic>?;

    final exprValues = (body['ExpressionAttributeValues'] as Map? ?? const {})
        .map(
          (k, v) => MapEntry(
            k.toString(),
            DynamoDbAttributeCodec.decodeValue(
              (v as Map).cast<String, dynamic>(),
            ),
          ),
        );
    final keyCondition = body['KeyConditionExpression'] as String? ?? '';

    final (pkField, skField) = indexName == null
        ? ('pk', 'sk')
        : (indexName.contains('gsi2')
              ? ('gsi2pk', 'gsi2sk')
              : ('gsi1pk', 'gsi1sk'));

    final targetPk = exprValues[':pk']?.toString();
    final targetSkPrefix = exprValues[':skPrefix']?.toString();
    final targetSkStart = exprValues[':skStart']?.toString();
    final targetSkEnd = exprValues[':skEnd']?.toString();

    final matches = _table(tableName).values.where((encoded) {
      final decoded = DynamoDbAttributeCodec.decodeItem(encoded);
      if (targetPk != null && decoded[pkField]?.toString() != targetPk) {
        return false;
      }
      final sk = decoded[skField]?.toString() ?? '';
      if (keyCondition.contains('begins_with') && targetSkPrefix != null) {
        if (!sk.startsWith(targetSkPrefix)) return false;
      }
      if (keyCondition.contains('BETWEEN') &&
          targetSkStart != null &&
          targetSkEnd != null) {
        if (sk.compareTo(targetSkStart) < 0 || sk.compareTo(targetSkEnd) > 0) {
          return false;
        }
      }
      return true;
    }).toList();

    matches.sort((a, b) {
      final da = DynamoDbAttributeCodec.decodeItem(a);
      final db = DynamoDbAttributeCodec.decodeItem(b);
      final sa = da[skField]?.toString() ?? '';
      final sb = db[skField]?.toString() ?? '';
      return scanForward ? sa.compareTo(sb) : sb.compareTo(sa);
    });

    var startIndex = 0;
    if (startKey != null) {
      final startComposite = _compositeKey(startKey);
      final idx = matches.indexWhere(
        (m) => _compositeKey(m) == startComposite,
      );
      if (idx >= 0) startIndex = idx + 1;
    }

    final sliced = limit != null
        ? matches.skip(startIndex).take(limit).toList(growable: false)
        : matches.skip(startIndex).toList(growable: false);

    final hasMore = limit != null && (startIndex + sliced.length) < matches.length;
    Map<String, dynamic>? lastEvaluated;
    if (hasMore && sliced.isNotEmpty) {
      final last = sliced.last;
      lastEvaluated = {
        'pk': last['pk'],
        'sk': last['sk'],
        if (indexName != null && last.containsKey(pkField)) pkField: last[pkField],
        if (indexName != null && last.containsKey(skField)) skField: last[skField],
      };
    }

    return {
      'Items': sliced,
      'Count': sliced.length,
      'ScannedCount': matches.length,
      'LastEvaluatedKey': ?lastEvaluated,
    };
  }
}

/// Core DynamoDB client service orchestrating idempotent writes, conditional updates,
/// 25-item batch writes with retry handling, and paginated queries.
class DynamoDBService {
  DynamoDBService({
    required this.config,
    DynamoDbTransport? transport,
  }) : _transport = transport ?? const PreparationModeDynamoDbTransport();

  final DynamoDbConfig config;
  final DynamoDbTransport _transport;

  /// Writes an item idempotently when [onlyIfAbsent] is true using DynamoDB's
  /// `ConditionExpression: attribute_not_exists(pk) AND attribute_not_exists(sk)`.
  Future<bool> putItem({
    required String tableName,
    required Map<String, dynamic> item,
    bool onlyIfAbsent = true,
  }) async {
    final encoded = DynamoDbAttributeCodec.encodeItem(item);
    final body = <String, dynamic>{
      'TableName': tableName,
      'Item': encoded,
      if (onlyIfAbsent)
        'ConditionExpression':
            'attribute_not_exists(pk) AND attribute_not_exists(sk)',
    };

    try {
      await _executeWithRetry(action: 'PutItem', body: body);
      return true;
    } on DynamoDbConditionalCheckFailedException {
      // Idempotent behavior: duplicate record already safely persisted in DynamoDB.
      return false;
    }
  }

  Future<Map<String, dynamic>?> getItem({
    required String tableName,
    required String pk,
    required String sk,
  }) async {
    final res = await _executeWithRetry(
      action: 'GetItem',
      body: {
        'TableName': tableName,
        'Key': DynamoDbAttributeCodec.encodeItem({'pk': pk, 'sk': sk}),
      },
    );
    final item = res['Item'];
    if (item is Map) {
      return DynamoDbAttributeCodec.decodeItem(item.cast<String, dynamic>());
    }
    return null;
  }

  Future<void> updateFields({
    required String tableName,
    required String pk,
    required String sk,
    required Map<String, dynamic> fields,
  }) async {
    if (fields.isEmpty) return;

    final exprNames = <String, String>{};
    final exprValues = <String, dynamic>{};
    final setClauses = <String>[];
    var idx = 0;

    fields.forEach((key, val) {
      final namePlaceholder = '#f$idx';
      final valPlaceholder = ':v$idx';
      exprNames[namePlaceholder] = key;
      exprValues[valPlaceholder] = DynamoDbAttributeCodec.encodeValue(val);
      setClauses.add('$namePlaceholder = $valPlaceholder');
      idx++;
    });

    await _executeWithRetry(
      action: 'UpdateItem',
      body: {
        'TableName': tableName,
        'Key': DynamoDbAttributeCodec.encodeItem({'pk': pk, 'sk': sk}),
        'UpdateExpression': 'SET ${setClauses.join(', ')}',
        'ExpressionAttributeNames': exprNames,
        'ExpressionAttributeValues': exprValues,
      },
    );
  }

  /// Writes arbitrary item lists in DynamoDB-compliant chunks of up to 25 items,
  /// automatically retrying any `UnprocessedItems` returned by DynamoDB.
  Future<DynamoDbBatchWriteResult> batchPutItems({
    required String tableName,
    required List<Map<String, dynamic>> items,
  }) async {
    if (items.isEmpty) {
      return const DynamoDbBatchWriteResult(
        totalSubmitted: 0,
        writtenCount: 0,
        batchesExecuted: 0,
        retriedChunks: 0,
        unprocessedItems: [],
      );
    }

    final maxBatch = config.maxBatchWriteSize.clamp(1, 25);
    var writtenCount = 0;
    var batchesExecuted = 0;
    var retriedChunks = 0;
    final remainingFailed = <Map<String, dynamic>>[];

    for (var offset = 0; offset < items.length; offset += maxBatch) {
      final chunk = items.skip(offset).take(maxBatch).toList(growable: false);
      var pendingPutRequests = chunk
          .map(
            (item) => <String, dynamic>{
              'PutRequest': {'Item': DynamoDbAttributeCodec.encodeItem(item)},
            },
          )
          .toList(growable: false);

      var attempt = 0;
      while (pendingPutRequests.isNotEmpty) {
        batchesExecuted++;
        final res = await _executeWithRetry(
          action: 'BatchWriteItem',
          body: {
            'RequestItems': {tableName: pendingPutRequests},
          },
        );

        final unprocessedMap = res['UnprocessedItems'] as Map? ?? const {};
        final returnedList =
            (unprocessedMap[tableName] as List? ?? const [])
                .cast<Map<String, dynamic>>();
        writtenCount += pendingPutRequests.length - returnedList.length;

        if (returnedList.isEmpty) break;
        attempt++;
        if (attempt >= config.maxRetryAttempts) {
          for (final unp in returnedList) {
            final putItemMap = (unp['PutRequest'] as Map?)?['Item'] as Map?;
            if (putItemMap != null) {
              remainingFailed.add(
                DynamoDbAttributeCodec.decodeItem(
                  putItemMap.cast<String, dynamic>(),
                ),
              );
            }
          }
          break;
        }
        retriedChunks++;
        await Future<void>.delayed(Duration(milliseconds: 25 * attempt));
        pendingPutRequests = returnedList;
      }
    }

    return DynamoDbBatchWriteResult(
      totalSubmitted: items.length,
      writtenCount: writtenCount,
      batchesExecuted: batchesExecuted,
      retriedChunks: retriedChunks,
      unprocessedItems: remainingFailed,
    );
  }

  /// Queries a table or GSI (`indexName`) with optional `skPrefix` or `skStart..skEnd`,
  /// returning decoded items plus `lastEvaluatedKey` for cursor pagination.
  Future<DynamoDbPagedResult<Map<String, dynamic>>> query({
    required String tableName,
    required String pk,
    String? indexName,
    String? skPrefix,
    String? skStart,
    String? skEnd,
    int? limit,
    Map<String, dynamic>? exclusiveStartKey,
    bool scanIndexForward = true,
  }) async {
    final pkAttr = indexName == null
        ? 'pk'
        : (indexName.contains('gsi2') ? 'gsi2pk' : 'gsi1pk');
    final skAttr = indexName == null
        ? 'sk'
        : (indexName.contains('gsi2') ? 'gsi2sk' : 'gsi1sk');

    final exprValues = <String, dynamic>{
      ':pk': DynamoDbAttributeCodec.encodeValue(pk),
    };
    var keyCondition = '$pkAttr = :pk';
    if (skPrefix != null && skPrefix.isNotEmpty) {
      keyCondition = '$keyCondition AND begins_with($skAttr, :skPrefix)';
      exprValues[':skPrefix'] = DynamoDbAttributeCodec.encodeValue(skPrefix);
    } else if (skStart != null && skEnd != null) {
      keyCondition = '$keyCondition AND $skAttr BETWEEN :skStart AND :skEnd';
      exprValues[':skStart'] = DynamoDbAttributeCodec.encodeValue(skStart);
      exprValues[':skEnd'] = DynamoDbAttributeCodec.encodeValue(skEnd);
    }

    final body = <String, dynamic>{
      'TableName': tableName,
      'IndexName': ?indexName,
      'KeyConditionExpression': keyCondition,
      'ExpressionAttributeValues': exprValues,
      'ScanIndexForward': scanIndexForward,
      'Limit': ?limit,
      if (exclusiveStartKey != null && exclusiveStartKey.isNotEmpty)
        'ExclusiveStartKey': exclusiveStartKey,
    };

    final res = await _executeWithRetry(action: 'Query', body: body);
    final rawItems = (res['Items'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (m) => DynamoDbAttributeCodec.decodeItem(
            m.map((k, v) => MapEntry(k.toString(), v)),
          ),
        )
        .toList(growable: false);

    final lastKey = res['LastEvaluatedKey'];
    return DynamoDbPagedResult<Map<String, dynamic>>(
      items: rawItems,
      lastEvaluatedKey: lastKey is Map
          ? lastKey.map((k, v) => MapEntry(k.toString(), v))
          : null,
      scannedCount: (res['ScannedCount'] as num?)?.toInt() ?? rawItems.length,
    );
  }

  Future<Map<String, dynamic>> _executeWithRetry({
    required String action,
    required Map<String, dynamic> body,
  }) async {
    var attempt = 0;
    while (true) {
      try {
        return await _transport.execute(
          config: config,
          action: action,
          requestBody: body,
        );
      } on DynamoDbOperationException catch (e) {
        attempt++;
        if (!e.isRetryable || attempt >= config.maxRetryAttempts) {
          rethrow;
        }
        await Future<void>.delayed(Duration(milliseconds: 30 * (1 << attempt)));
      }
    }
  }
}
