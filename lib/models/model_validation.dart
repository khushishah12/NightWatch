import 'package:nightwatch/core/utils/date_time_utils.dart';
import 'package:uuid/uuid.dart';

/// Shared JSON parsing and validation helpers for Phase 3 domain models.
abstract final class ModelValidation {
  static const Uuid _uuid = Uuid();

  /// Returns [candidate] trimmed if non-empty, otherwise generates a new UUID v4.
  static String ensureUniqueId([String? candidate]) {
    final trimmed = candidate?.trim();
    if (trimmed != null && trimmed.isNotEmpty) return trimmed;
    return _uuid.v4();
  }

  /// Ensures [value] is non-empty, throwing an [ArgumentError] otherwise.
  static String assertNonEmpty(String value, String fieldName) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(value, fieldName, 'must not be empty');
    }
    return trimmed;
  }

  /// Reads a required non-empty string from [json], checking optional [legacyKeys].
  static String requireString(
    Map<String, dynamic> json,
    String key, {
    List<String> legacyKeys = const [],
  }) {
    final raw = _lookup(json, key, legacyKeys);
    if (raw is! String || raw.trim().isEmpty) {
      throw FormatException('Missing or empty required string field "$key".');
    }
    return raw.trim();
  }

  /// Reads an optional string field from [json].
  static String? optionalString(
    Map<String, dynamic> json,
    String key, {
    List<String> legacyKeys = const [],
  }) {
    final raw = _lookup(json, key, legacyKeys);
    if (raw == null) return null;
    if (raw is! String) {
      throw FormatException('Expected string for "$key", got ${raw.runtimeType}.');
    }
    final trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// Reads a required finite [double] from [json], optionally asserting bounds.
  static double requireDouble(
    Map<String, dynamic> json,
    String key, {
    double? min,
    double? max,
  }) {
    final raw = json[key];
    if (raw is! num || !raw.isFinite) {
      throw FormatException('Missing or invalid numeric field "$key".');
    }
    final value = raw.toDouble();
    if (min != null && value < min) {
      throw FormatException('Field "$key" ($value) must be >= $min.');
    }
    if (max != null && value > max) {
      throw FormatException('Field "$key" ($value) must be <= $max.');
    }
    return value;
  }

  /// Reads a required [int] from [json], optionally asserting [min] and [max].
  static int requireInt(
    Map<String, dynamic> json,
    String key, {
    int? min,
    int? max,
    int? defaultValue,
  }) {
    final raw = json[key];
    if (raw == null && defaultValue != null) return defaultValue;
    if (raw is! int) {
      throw FormatException('Missing or invalid integer field "$key".');
    }
    if (min != null && raw < min) {
      throw FormatException('Field "$key" ($raw) must be >= $min.');
    }
    if (max != null && raw > max) {
      throw FormatException('Field "$key" ($raw) must be <= $max.');
    }
    return raw;
  }

  /// Reads an optional [int] from [json], validating [min] and [max] when present.
  static int? optionalInt(
    Map<String, dynamic> json,
    String key, {
    int? min,
    int? max,
  }) {
    final raw = json[key];
    if (raw == null) return null;
    if (raw is! int) {
      throw FormatException('Invalid integer field "$key".');
    }
    if (min != null && raw < min) {
      throw FormatException('Field "$key" ($raw) must be >= $min.');
    }
    if (max != null && raw > max) {
      throw FormatException('Field "$key" ($raw) must be <= $max.');
    }
    return raw;
  }

  /// Reads a required boolean field from [json].
  static bool requireBool(
    Map<String, dynamic> json,
    String key, {
    bool? defaultValue,
  }) {
    final raw = json[key];
    if (raw == null && defaultValue != null) return defaultValue;
    if (raw is! bool) {
      throw FormatException('Missing or invalid boolean field "$key".');
    }
    return raw;
  }

  /// Reads an optional boolean field from [json].
  static bool? optionalBool(Map<String, dynamic> json, String key) {
    final raw = json[key];
    if (raw == null) return null;
    if (raw is! bool) {
      throw FormatException('Invalid boolean field "$key".');
    }
    return raw;
  }

  /// Reads a required UTC [DateTime] field from [json].
  static DateTime requireDateTimeUtc(
    Map<String, dynamic> json,
    String key, {
    List<String> legacyKeys = const [],
  }) {
    final raw = _lookup(json, key, legacyKeys);
    if (raw is! String) {
      throw FormatException('Missing or invalid timestamp field "$key".');
    }
    return DateTimeUtils.parseUtcIsoString(raw, fieldName: key);
  }

  /// Reads an optional UTC [DateTime] field from [json].
  static DateTime? optionalDateTimeUtc(Map<String, dynamic> json, String key) {
    final raw = json[key];
    if (raw == null) return null;
    if (raw is! String) {
      throw FormatException('Invalid timestamp field "$key".');
    }
    if (raw.trim().isEmpty) return null;
    return DateTimeUtils.parseUtcIsoString(raw, fieldName: key);
  }

  /// Reads a string list safely from [json].
  static List<String> stringList(Map<String, dynamic> json, String key) {
    final raw = json[key];
    if (raw == null) return const [];
    if (raw is! List) {
      throw FormatException('Expected list for "$key".');
    }
    return raw.map((item) => item.toString()).toList(growable: false);
  }

  /// Converts a dynamic map (e.g. from Hive or JSON decode) to `Map<String, dynamic>`.
  static Map<String, dynamic> coerceMap(Object? raw, {String fieldName = 'root'}) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) {
      return raw.map((k, v) => MapEntry(k.toString(), _deepCoerceValue(v)));
    }
    throw FormatException('Expected JSON object for "$fieldName".');
  }

  static Object? _deepCoerceValue(Object? value) {
    if (value is Map) {
      return value.map((k, v) => MapEntry(k.toString(), _deepCoerceValue(v)));
    }
    if (value is List) {
      return value.map(_deepCoerceValue).toList();
    }
    return value;
  }

  static Object? _lookup(
    Map<String, dynamic> json,
    String key,
    List<String> legacyKeys,
  ) {
    if (json.containsKey(key) && json[key] != null) return json[key];
    for (final legacy in legacyKeys) {
      if (json.containsKey(legacy) && json[legacy] != null) return json[legacy];
    }
    return null;
  }
}
