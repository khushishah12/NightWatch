import 'dart:convert';
import 'dart:typed_data';

import 'package:nightwatch/core/configuration/dynamodb_config.dart';

/// Lossless codec between standard Dart JSON maps and Amazon DynamoDB's typed
/// AttributeValue wire format (`S`, `N`, `BOOL`, `NULL`, `L`, `M`).
class DynamoDbAttributeCodec {
  const DynamoDbAttributeCodec._();

  static Map<String, Map<String, dynamic>> encodeItem(
    Map<String, dynamic> item,
  ) {
    final out = <String, Map<String, dynamic>>{};
    item.forEach((key, value) {
      if (value == null) return;
      out[key] = encodeValue(value);
    });
    return out;
  }

  static Map<String, dynamic> encodeValue(dynamic value) {
    if (value == null) return const {'NULL': true};
    if (value is bool) return {'BOOL': value};
    if (value is num) return {'N': value.toString()};
    if (value is String) return {'S': value};
    if (value is DateTime) return {'S': value.toUtc().toIso8601String()};
    if (value is List) {
      return {'L': value.map(encodeValue).toList(growable: false)};
    }
    if (value is Map) {
      final nested = <String, dynamic>{};
      value.forEach((k, v) {
        if (v != null) {
          nested[k.toString()] = encodeValue(v);
        }
      });
      return {'M': nested};
    }
    return {'S': value.toString()};
  }

  static Map<String, dynamic> decodeItem(Map<String, dynamic> raw) {
    final out = <String, dynamic>{};
    raw.forEach((key, attr) {
      if (attr is Map<String, dynamic>) {
        out[key] = decodeValue(attr);
      } else if (attr is Map) {
        out[key] = decodeValue(
          attr.map((k, v) => MapEntry(k.toString(), v)),
        );
      } else {
        out[key] = attr;
      }
    });
    return out;
  }

  static dynamic decodeValue(Map<String, dynamic> attr) {
    if (attr.containsKey('S')) return attr['S'] as String?;
    if (attr.containsKey('N')) {
      final rawNum = attr['N']?.toString() ?? '0';
      if (rawNum.contains('.') || rawNum.contains('e') || rawNum.contains('E')) {
        return double.tryParse(rawNum) ?? 0.0;
      }
      return int.tryParse(rawNum) ?? double.tryParse(rawNum) ?? 0;
    }
    if (attr.containsKey('BOOL')) return attr['BOOL'] == true;
    if (attr['NULL'] == true) return null;
    if (attr.containsKey('L')) {
      final list = attr['L'] as List<dynamic>? ?? const [];
      return list
          .map((e) => e is Map
              ? decodeValue(e.map((k, v) => MapEntry(k.toString(), v)))
              : e)
          .toList(growable: false);
    }
    if (attr.containsKey('M')) {
      final map = attr['M'] as Map? ?? const {};
      return decodeItem(map.map((k, v) => MapEntry(k.toString(), v)));
    }
    if (attr.containsKey('SS')) {
      return List<String>.from(attr['SS'] as List? ?? const []);
    }
    if (attr.containsKey('NS')) {
      return (attr['NS'] as List? ?? const [])
          .map((e) => num.tryParse(e.toString()) ?? 0)
          .toList(growable: false);
    }
    return null;
  }
}

/// Pure-Dart AWS Signature Version 4 (`AWS4-HMAC-SHA256`) signer for Amazon
/// DynamoDB (`dynamodb` service) with zero third-party SDK dependencies.
class DynamoDbSigV4Signer {
  const DynamoDbSigV4Signer._();

  static Map<String, String> signRequest({
    required DynamoDbRuntimeCredentials credentials,
    required String region,
    required String host,
    required String targetOperation,
    required String bodyJson,
    DateTime? timestampUtc,
  }) {
    final now = (timestampUtc ?? DateTime.now()).toUtc();
    final amzDate = _formatAmzDate(now);
    final dateStamp = amzDate.substring(0, 8);
    final payloadHash = _sha256Hex(utf8.encode(bodyJson));

    final headerMap = <String, String>{
      'content-type': 'application/x-amz-json-1.0',
      'host': host,
      'x-amz-date': amzDate,
      if (credentials.sessionToken != null &&
          credentials.sessionToken!.trim().isNotEmpty)
        'x-amz-security-token': credentials.sessionToken!.trim(),
      'x-amz-target': targetOperation,
    };

    final sortedKeys = headerMap.keys.toList()..sort();
    final canonicalHeaders = sortedKeys
        .map((k) => '$k:${headerMap[k]!.trim()}\n')
        .join();
    final signedHeaders = sortedKeys.join(';');

    final canonicalRequest = [
      'POST',
      '/',
      '',
      canonicalHeaders,
      signedHeaders,
      payloadHash,
    ].join('\n');

    final credentialScope = '$dateStamp/$region/dynamodb/aws4_request';
    final stringToSign = [
      'AWS4-HMAC-SHA256',
      amzDate,
      credentialScope,
      _sha256Hex(utf8.encode(canonicalRequest)),
    ].join('\n');

    final kDate = _hmacSha256(
      utf8.encode('AWS4${credentials.secretAccessKey}'),
      utf8.encode(dateStamp),
    );
    final kRegion = _hmacSha256(kDate, utf8.encode(region));
    final kService = _hmacSha256(kRegion, utf8.encode('dynamodb'));
    final kSigning = _hmacSha256(kService, utf8.encode('aws4_request'));
    final signature = _toHex(_hmacSha256(kSigning, utf8.encode(stringToSign)));

    final authorization =
        'AWS4-HMAC-SHA256 Credential=${credentials.accessKeyId}/$credentialScope, '
        'SignedHeaders=$signedHeaders, Signature=$signature';

    return {
      'Content-Type': 'application/x-amz-json-1.0',
      'Host': host,
      'X-Amz-Date': amzDate,
      'X-Amz-Target': targetOperation,
      if (credentials.sessionToken != null &&
          credentials.sessionToken!.trim().isNotEmpty)
        'X-Amz-Security-Token': credentials.sessionToken!.trim(),
      'Authorization': authorization,
    };
  }

  static String _formatAmzDate(DateTime utc) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${utc.year}${two(utc.month)}${two(utc.day)}T'
        '${two(utc.hour)}${two(utc.minute)}${two(utc.second)}Z';
  }

  static String _sha256Hex(List<int> bytes) => _toHex(_sha256(bytes));

  static String _toHex(List<int> bytes) =>
      bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  static List<int> _hmacSha256(List<int> key, List<int> message) {
    const blockSize = 64;
    var k = key.length > blockSize ? _sha256(key) : List<int>.from(key);
    if (k.length < blockSize) {
      k = [...k, ...List<int>.filled(blockSize - k.length, 0)];
    }
    final oKeyPad = List<int>.generate(blockSize, (i) => k[i] ^ 0x5c);
    final iKeyPad = List<int>.generate(blockSize, (i) => k[i] ^ 0x36);
    final inner = _sha256([...iKeyPad, ...message]);
    return _sha256([...oKeyPad, ...inner]);
  }

  static List<int> _sha256(List<int> data) {
    const k = <int>[
      0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1,
      0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
      0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
      0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
      0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
      0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
      0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
      0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
      0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
      0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
      0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
    ];
    final h = <int>[
      0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
      0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
    ];

    final bitLen = data.length * 8;
    final padded = <int>[...data, 0x80];
    while ((padded.length % 64) != 56) {
      padded.add(0);
    }
    for (var shift = 56; shift >= 0; shift -= 8) {
      padded.add((bitLen >> shift) & 0xff);
    }

    final w = Uint32List(64);
    for (var offset = 0; offset < padded.length; offset += 64) {
      for (var i = 0; i < 16; i++) {
        final j = offset + i * 4;
        w[i] = (padded[j] << 24) |
            (padded[j + 1] << 16) |
            (padded[j + 2] << 8) |
            padded[j + 3];
      }
      for (var i = 16; i < 64; i++) {
        final s0 = _rotr(w[i - 15], 7) ^ _rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
        final s1 = _rotr(w[i - 2], 17) ^ _rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
      }

      var a = h[0], b = h[1], c = h[2], d = h[3];
      var e = h[4], f = h[5], g = h[6], hh = h[7];

      for (var i = 0; i < 64; i++) {
        final s1 = _rotr(e, 6) ^ _rotr(e, 11) ^ _rotr(e, 25);
        final ch = (e & f) ^ ((~e & 0xffffffff) & g);
        final temp1 = (hh + s1 + ch + k[i] + w[i]) & 0xffffffff;
        final s0 = _rotr(a, 2) ^ _rotr(a, 13) ^ _rotr(a, 22);
        final maj = (a & b) ^ (a & c) ^ (b & c);
        final temp2 = (s0 + maj) & 0xffffffff;

        hh = g;
        g = f;
        f = e;
        e = (d + temp1) & 0xffffffff;
        d = c;
        c = b;
        b = a;
        a = (temp1 + temp2) & 0xffffffff;
      }

      h[0] = (h[0] + a) & 0xffffffff;
      h[1] = (h[1] + b) & 0xffffffff;
      h[2] = (h[2] + c) & 0xffffffff;
      h[3] = (h[3] + d) & 0xffffffff;
      h[4] = (h[4] + e) & 0xffffffff;
      h[5] = (h[5] + f) & 0xffffffff;
      h[6] = (h[6] + g) & 0xffffffff;
      h[7] = (h[7] + hh) & 0xffffffff;
    }

    final out = <int>[];
    for (final word in h) {
      out.add((word >> 24) & 0xff);
      out.add((word >> 16) & 0xff);
      out.add((word >> 8) & 0xff);
      out.add(word & 0xff);
    }
    return out;
  }

  static int _rotr(int x, int n) =>
      ((x & 0xffffffff) >> n) | ((x << (32 - n)) & 0xffffffff);
}
