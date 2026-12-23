import 'utils/time_utils.dart' as time_utils;
import 'services/storage.dart';

// 兼容旧接口：fileread / writeToFile / tryParseFlexible / formatIsoForDisplay / normalizeTimes

Future<Map<String, dynamic>> fileread() async => await readStorage();

Future<void> writeToFile(Map<String, dynamic> data) async =>
    await writeStorage(data);

DateTime? tryParseFlexible(String? s) => time_utils.tryParseFlexible(s);

String formatIsoForDisplay(String? iso) => time_utils.formatIsoForDisplay(iso);

Future<void> normalizeTimes() async {
  final data = await readStorage();
  final entries = (data['entries'] as List<dynamic>?) ?? [];
  var changed = false;
  for (var i = 0; i < entries.length; i++) {
    final e = entries[i] as Map<String, dynamic>;
    final raw = e['time']?.toString();
    final dt = time_utils.tryParseFlexible(raw);
    if (dt != null) {
      final iso = dt.toIso8601String();
      if (raw != iso) {
        e['time'] = iso;
        changed = true;
      }
    }
  }
  if (changed) await writeStorage(data);
}
