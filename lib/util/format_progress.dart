import 'package:intl/intl.dart';

/// Pure formatter for download progress display lines.
///
/// Builds segments joined by ' · ', including a segment ONLY when its data is
/// present. Examples:
///   formatProgressLine(doneBytes: 196083712, totalBytes: 327155712,
///     speedBytesPerSec: 11953766, eta: Duration(seconds: 11))
///   → '187.0 MB / 312.0 MB · 60% · 11.4 MB/s · ~0m 11s'
String formatProgressLine({
  required int doneBytes,
  int? totalBytes,
  double? speedBytesPerSec,
  Duration? eta,
  double? progress,
  String locale = 'en',
}) {
  String mb(num bytes) => formatMegabytes(bytes, locale);

  final segments = <String>[];

  // First segment: done MB (and total MB if available and non-zero)
  if (totalBytes != null && totalBytes > 0) {
    segments.add('${mb(doneBytes)} MB / ${mb(totalBytes)} MB');
    final pct = ((doneBytes / totalBytes) * 100).round();
    segments.add('$pct%');
  } else {
    if (doneBytes > 0) {
      segments.add('${mb(doneBytes)} MB');
    }
    if (progress != null && progress >= 0) {
      final pct = (progress * 100).round();
      segments.add('$pct%');
    }
  }

  // Speed segment
  if (speedBytesPerSec != null && speedBytesPerSec > 0) {
    segments.add('${mb(speedBytesPerSec)} MB/s');
  }

  // ETA segment
  if (eta != null) {
    final minutes = eta.inMinutes;
    final seconds = eta.inSeconds % 60;
    segments.add('~${minutes}m ${seconds}s');
  }

  return segments.isEmpty ? '0%' : segments.join(' · ');
}

/// [bytes] in megabytes with one decimal, written the way [locale] does.
String formatMegabytes(num bytes, String locale) =>
    NumberFormat.decimalPatternDigits(
      locale: locale,
      decimalDigits: 1,
    ).format(bytes / (1024 * 1024));
