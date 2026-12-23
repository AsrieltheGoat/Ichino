String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  final kb = bytes / 1024;
  if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
  final mb = kb / 1024;
  if (mb < 1024) return '${mb.toStringAsFixed(1)} MB';
  return '${(mb / 1024).toStringAsFixed(2)} GB';
}

String twoDigits(int value) => value.toString().padLeft(2, '0');

String formatClock(DateTime value) =>
    '${twoDigits(value.hour)}:${twoDigits(value.minute)}:${twoDigits(value.second)}';

String formatDateTimeShort(DateTime value) =>
    '${twoDigits(value.month)}-${twoDigits(value.day)} ${formatClock(value)}';

/// `yyyy-MM-dd HH:mm:ss` matches the cabinet and title server format without a time zone offset.
String formatDateTime(DateTime value) =>
    '${value.year}-${twoDigits(value.month)}-${twoDigits(value.day)} ${formatClock(value)}';

/// `yyyy-MM-dd HH:mm:ss.f` matches the single fractional digit in `TimeManager.GetDateString`.
String formatPlayDateTime(DateTime value) => '${formatDateTime(value)}.0';

/// Converts full-width ASCII (and the ideographic space) to half-width.
String toHalfWidth(String value) {
  final buffer = StringBuffer();
  for (final rune in value.runes) {
    if (rune == 0x3000) {
      buffer.writeCharCode(0x20);
    } else if (rune >= 0xFF01 && rune <= 0xFF5E) {
      buffer.writeCharCode(rune - 0xFEE0);
    } else {
      buffer.writeCharCode(rune);
    }
  }
  return buffer.toString();
}
