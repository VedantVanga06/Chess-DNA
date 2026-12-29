import 'package:intl/intl.dart';

/// Date, duration, percentage, and day-key formatting utilities.
class Formatters {
  Formatters._();

  static final _shortDate = DateFormat('MMM d');
  static final _fullDate = DateFormat('MMM d, y');
  static final _dayKey = DateFormat('yyyy-MM-dd');

  static String shortDate(DateTime dt) => _shortDate.format(dt);
  static String fullDate(DateTime dt) => _fullDate.format(dt);
  static String dayKey(DateTime dt) => _dayKey.format(dt);

  static String relativeTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return _shortDate.format(dt);
  }

  static String durationShort(Duration d) {
    if (d.inMinutes >= 1) {
      final secs = d.inSeconds % 60;
      return '${d.inMinutes}m ${secs.toString().padLeft(2, '0')}s';
    }
    return '${(d.inMilliseconds / 1000).toStringAsFixed(1)}s';
  }

  static String pct(double value, {int decimals = 0}) =>
      '${value.toStringAsFixed(decimals)}%';

  static String clockSeconds(double seconds) {
    final total = seconds.round().clamp(0, 86400);
    final m = total ~/ 60;
    final s = total % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  static String capitalize(String s) {
    if (s.isEmpty) return s;
    return '${s[0].toUpperCase()}${s.substring(1)}';
  }
}
