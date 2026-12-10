import 'package:intl/intl.dart';

/// Date and time formatting helpers following the Stitch voice strategy
/// (12-hour clock with AM/PM and calm human-friendly dates).
abstract final class DateTimeUtils {
  static String formatHeaderDate(DateTime dateTime) {
    return DateFormat('EEEE, MMM d').format(dateTime);
  }

  static String formatTime12Hour(DateTime dateTime) {
    return DateFormat('h:mm a').format(dateTime);
  }

  static String formatHourRange(int startHour, int endHour) {
    final start = DateTime(2026, 1, 1, startHour);
    final end = DateTime(2026, 1, 1, endHour);
    return '${DateFormat('h a').format(start)} – ${DateFormat('h:mm a').format(end)}';
  }

  /// Formats [dateTime] as a canonical UTC ISO-8601 string (e.g. `2026-12-10T12:00:00.000Z`).
  static String toUtcIsoString(DateTime dateTime) {
    return dateTime.toUtc().toIso8601String();
  }

  /// Parses an ISO-8601 timestamp string and normalizes it to UTC.
  static DateTime parseUtcIsoString(
    String? raw, {
    String fieldName = 'timestamp',
  }) {
    if (raw == null || raw.trim().isEmpty) {
      throw FormatException('Missing required timestamp field "$fieldName".');
    }
    final parsed = DateTime.tryParse(raw.trim());
    if (parsed == null) {
      throw FormatException('Invalid ISO-8601 timestamp for "$fieldName": $raw');
    }
    return parsed.toUtc();
  }

  /// Compact filesystem-safe UTC timestamp for unique export filenames.
  static String formatCompactUtcTimestamp(DateTime dateTime) {
    final utc = dateTime.toUtc();
    String two(int v) => v.toString().padLeft(2, '0');
    String three(int v) => v.toString().padLeft(3, '0');
    return '${utc.year}${two(utc.month)}${two(utc.day)}T'
        '${two(utc.hour)}${two(utc.minute)}${two(utc.second)}_${three(utc.millisecond)}Z';
  }
}
