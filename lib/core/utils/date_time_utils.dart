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
}
