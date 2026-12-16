enum LogLevel { info, success, warning, error, api }

class LogEntry {
  const LogEntry({
    required this.time,
    required this.level,
    required this.title,
    required this.message,
  });

  final DateTime time;
  final LogLevel level;
  final String title;
  final String message;
}
