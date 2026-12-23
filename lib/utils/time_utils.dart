DateTime? tryParseFlexible(String? s) {
  if (s == null) return null;
  s = s.trim();
  if (s.isEmpty) return null;
  try {
    return DateTime.parse(s);
  } catch (_) {}
  try {
    final norm = s.replaceAll('/', '-');
    return DateTime.parse(norm);
  } catch (_) {}
  final dateOnly = RegExp(r'^(\d{4})[-/](\d{1,2})[-/](\d{1,2})');
  final m = dateOnly.firstMatch(s);
  if (m != null) {
    try {
      final y = int.parse(m.group(1)!);
      final mm = int.parse(m.group(2)!);
      final d = int.parse(m.group(3)!);
      return DateTime(y, mm, d);
    } catch (_) {}
  }
  return null;
}

String formatIsoForDisplay(String? iso) {
  if (iso == null) return '';
  try {
    final dt = DateTime.parse(iso);
    String two(int v) => v.toString().padLeft(2, '0');
    return '${dt.year}年${dt.month}月${dt.day}日   ${two(dt.hour)}:${two(dt.minute)}';
  } catch (_) {
    return iso;
  }
}
