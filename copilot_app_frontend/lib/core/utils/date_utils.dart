import 'package:intl/intl.dart';

/// Utility class for date/time formatting with IST timezone support
class AppDateUtils {
  // IST offset: UTC+5:30
  static const Duration istOffset = Duration(hours: 5, minutes: 30);

  /// Convert UTC DateTime to IST
  static DateTime toIST(DateTime utcTime) {
    if (utcTime.isUtc) {
      return utcTime.add(istOffset);
    }
    // If already local, convert to UTC first then to IST
    return utcTime.toUtc().add(istOffset);
  }

  /// Format DateTime to IST time string (HH:mm:ss)
  static String formatTime(DateTime? dateTime) {
    if (dateTime == null) return '--:--:--';
    final ist = toIST(dateTime);
    return DateFormat('HH:mm:ss').format(ist);
  }

  /// Format DateTime to IST date string (yyyy-MM-dd)
  static String formatDate(DateTime? dateTime) {
    if (dateTime == null) return '--';
    final ist = toIST(dateTime);
    return DateFormat('yyyy-MM-dd').format(ist);
  }

  /// Format DateTime to IST full datetime string (yyyy-MM-dd HH:mm:ss)
  static String formatDateTime(DateTime? dateTime) {
    if (dateTime == null) return '--';
    final ist = toIST(dateTime);
    return DateFormat('yyyy-MM-dd HH:mm:ss').format(ist);
  }

  /// Format DateTime to IST short datetime (dd/MM HH:mm)
  static String formatShortDateTime(DateTime? dateTime) {
    if (dateTime == null) return '--';
    final ist = toIST(dateTime);
    return DateFormat('dd/MM HH:mm').format(ist);
  }

  /// Format DateTime to IST display format (dd MMM yyyy, hh:mm a)
  static String formatDisplay(DateTime? dateTime) {
    if (dateTime == null) return '--';
    final ist = toIST(dateTime);
    return DateFormat('dd MMM yyyy, hh:mm a').format(ist);
  }

  /// Format DateTime to relative time (e.g., "2 hours ago")
  static String formatRelative(DateTime? dateTime) {
    if (dateTime == null) return '--';
    final ist = toIST(dateTime);
    final now = DateTime.now().add(istOffset);
    final difference = now.difference(ist);

    if (difference.inSeconds < 60) {
      return 'Just now';
    } else if (difference.inMinutes < 60) {
      final mins = difference.inMinutes;
      return '$mins ${mins == 1 ? 'minute' : 'minutes'} ago';
    } else if (difference.inHours < 24) {
      final hours = difference.inHours;
      return '$hours ${hours == 1 ? 'hour' : 'hours'} ago';
    } else if (difference.inDays < 7) {
      final days = difference.inDays;
      return '$days ${days == 1 ? 'day' : 'days'} ago';
    } else {
      return formatDisplay(dateTime);
    }
  }

  /// Parse ISO 8601 string to DateTime
  static DateTime? parseDateTime(String? dateString) {
    if (dateString == null || dateString.isEmpty) return null;
    try {
      return DateTime.parse(dateString);
    } catch (e) {
      return null;
    }
  }

  /// Parse and format in one step
  static String parseAndFormat(String? dateString) {
    final dt = parseDateTime(dateString);
    return formatDateTime(dt);
  }

  /// Parse and format to display format
  static String parseAndFormatDisplay(String? dateString) {
    final dt = parseDateTime(dateString);
    return formatDisplay(dt);
  }

  /// Parse and format to time only
  static String parseAndFormatTime(String? dateString) {
    final dt = parseDateTime(dateString);
    return formatTime(dt);
  }
}
