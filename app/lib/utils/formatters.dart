import 'package:intl/intl.dart';

class Formatters {
  Formatters._();

  /// Converts UTC/ISO DateTime to local time and returns a friendly label:
  /// "Today at 5:42 PM", "Yesterday at 7:15 PM", "3 days ago", or "Oct 24, 2024".
  static String formatRelativeDate(DateTime dateTime, {DateTime? now}) {
    final local = dateTime.toLocal();
    final current = (now ?? DateTime.now()).toLocal();

    final todayStart = DateTime(current.year, current.month, current.day);
    final dateStart = DateTime(local.year, local.month, local.day);
    final dayDiff = todayStart.difference(dateStart).inDays;

    if (dayDiff == 0) {
      return 'Today at ${DateFormat.jm().format(local)}';
    }
    if (dayDiff == 1) {
      return 'Yesterday at ${DateFormat.jm().format(local)}';
    }
    if (dayDiff > 1 && dayDiff < 7) {
      return '$dayDiff days ago';
    }
    return DateFormat('MMM d, y').format(local);
  }

  static String formatFullLocalDateTime(DateTime dateTime) {
    final local = dateTime.toLocal();
    return DateFormat('EEEE, MMM d, y • h:mm a').format(local);
  }

  static String formatShortTime(DateTime dateTime) {
    return DateFormat.jm().format(dateTime.toLocal());
  }

  static String formatCoordinates(double latitude, double longitude) {
    final latDir = latitude >= 0 ? 'N' : 'S';
    final lngDir = longitude >= 0 ? 'E' : 'W';
    return '${latitude.abs().toStringAsFixed(4)}° $latDir, '
        '${longitude.abs().toStringAsFixed(4)}° $lngDir';
  }
}
