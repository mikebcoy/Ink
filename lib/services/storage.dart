import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/built_in_templates.dart';

const int currentStorageVersion = 3;

Future<File> _getInkFile() async {
  final dir = await getApplicationDocumentsDirectory();
  return File('${dir.path}/inklife.ink');
}

Map<String, dynamic> emptyStorage() => {
  'schemaVersion': currentStorageVersion,
  'tags': <Map<String, dynamic>>[],
  'activities': <Map<String, dynamic>>[],
  'entries': <Map<String, dynamic>>[],
  'templates': defaultTemplateData(),
};

List<Map<String, dynamic>> _mapList(Object? value, String field) {
  if (value == null) return <Map<String, dynamic>>[];
  if (value is! List) {
    throw FormatException('Expected "$field" to be a list.');
  }
  return value.map((item) {
    if (item is! Map) {
      throw FormatException('Found an invalid item in "$field".');
    }
    return Map<String, dynamic>.from(item);
  }).toList();
}

String _stableLegacyId(String kind, int index) => 'legacy-$kind-${index + 1}';

int? _legacyTagIndex(Object? value, List<Map<String, dynamic>> tags) {
  if (value is int) return value;
  if (value is! String) return null;
  final parsedIndex = int.tryParse(value);
  if (parsedIndex != null) return parsedIndex;
  final normalizedName = value.toLowerCase();
  for (var index = 0; index < tags.length; index++) {
    if ((tags[index]['name']?.toString() ?? '').toLowerCase() ==
        normalizedName) {
      return index;
    }
  }
  return null;
}

Map<String, dynamic> migrateLegacyStorage(Map<String, dynamic> source) {
  final sourceVersion = int.tryParse(source['schemaVersion']?.toString() ?? '');
  if (sourceVersion != null && sourceVersion > currentStorageVersion) {
    throw FormatException(
      'This data file uses a newer schema version ($sourceVersion).',
    );
  }

  final oldTags = _mapList(source['tags'], 'tags');
  final tags = <Map<String, dynamic>>[];
  for (var index = 0; index < oldTags.length; index++) {
    final tag = Map<String, dynamic>.from(oldTags[index]);
    final id = tag['id']?.toString();
    tag['id'] = id == null || id.isEmpty ? _stableLegacyId('tag', index) : id;
    tag.putIfAbsent('parentId', () => null);
    tags.add(tag);
  }

  final oldActivities = _mapList(source['activities'], 'activities');
  final activities = <Map<String, dynamic>>[];
  for (var index = 0; index < oldActivities.length; index++) {
    final activity = Map<String, dynamic>.from(oldActivities[index]);
    final id = activity['id']?.toString();
    activity['id'] = id == null || id.isEmpty
        ? _stableLegacyId('activity', index)
        : id;
    activities.add(activity);
  }

  final oldEntries = _mapList(source['entries'], 'entries');
  final entries = <Map<String, dynamic>>[];
  for (var index = 0; index < oldEntries.length; index++) {
    final entry = Map<String, dynamic>.from(oldEntries[index]);
    final id = entry['id']?.toString();
    entry['id'] = id == null || id.isEmpty
        ? _stableLegacyId('entry', index)
        : id;

    final existingLabelIds = entry['labelIds'];
    if (existingLabelIds is List) {
      entry['labelIds'] = existingLabelIds.map((id) => id.toString()).toList();
    } else {
      final oldIndex = _legacyTagIndex(entry['tagIndex'], oldTags);
      entry['labelIds'] =
          oldIndex != null && oldIndex >= 0 && oldIndex < tags.length
          ? <String>[tags[oldIndex]['id'].toString()]
          : <String>[];
    }

    final existingActivityIds = entry['activityIds'];
    entry['activityIds'] = existingActivityIds is List
        ? existingActivityIds.map((id) => id.toString()).toList()
        : <String>[];
    if (entry['customFields'] is! Map) {
      entry['customFields'] = <String, dynamic>{};
    } else {
      entry['customFields'] = Map<String, dynamic>.from(
        entry['customFields'] as Map,
      );
    }
    if (entry['images'] is! List) {
      entry['images'] = <String>[];
    } else {
      entry['images'] = (entry['images'] as List)
          .map((image) => image.toString())
          .toList();
    }
    entries.add(entry);
  }

  final migrated = Map<String, dynamic>.from(source)
    ..['schemaVersion'] = currentStorageVersion
    ..['tags'] = tags
    ..['activities'] = activities
    ..['entries'] = entries
    ..['templates'] = _includeBuiltInTemplates(
      _mapList(source['templates'], 'templates'),
    );
  return migrated;
}

List<Map<String, dynamic>> _includeBuiltInTemplates(
  List<Map<String, dynamic>> templates,
) {
  final ids = templates.map((item) => item['id']?.toString()).toSet();
  for (final template in defaultTemplateData()) {
    if (ids.add(template['id']?.toString())) templates.add(template);
  }
  return templates;
}

Future<void> _recoverInterruptedWrite(File file) async {
  final rollback = File('${file.path}.rollback');
  if (!await rollback.exists()) return;

  if (await file.exists()) {
    await rollback.delete();
    return;
  }
  await rollback.rename(file.path);
}

Future<void> _preserveLegacyFile(File file) async {
  final backup = File('${file.path}.pre-v$currentStorageVersion.bak');
  final originalBytes = await file.readAsBytes();

  if (await backup.exists()) {
    final backupBytes = await backup.readAsBytes();
    if (!_bytesEqual(originalBytes, backupBytes)) {
      throw StateError(
        'A different legacy backup already exists at ${backup.path}.',
      );
    }
    return;
  }

  await backup.writeAsBytes(originalBytes, flush: true);
  final backupBytes = await backup.readAsBytes();
  if (!_bytesEqual(originalBytes, backupBytes)) {
    throw StateError('Could not verify the legacy data backup.');
  }
}

bool _bytesEqual(List<int> left, List<int> right) {
  if (left.length != right.length) return false;
  for (var index = 0; index < left.length; index++) {
    if (left[index] != right[index]) return false;
  }
  return true;
}

Future<void> _writeAtomically(File file, String contents) async {
  await _recoverInterruptedWrite(file);
  await file.parent.create(recursive: true);
  final temporary = File('${file.path}.tmp');
  final rollback = File('${file.path}.rollback');
  if (await temporary.exists()) await temporary.delete();
  if (await rollback.exists()) await rollback.delete();

  await temporary.writeAsString(contents, flush: true);
  final hadOriginal = await file.exists();
  if (hadOriginal) await file.copy(rollback.path);

  try {
    if (hadOriginal) await file.delete();
    await temporary.rename(file.path);
  } catch (error) {
    if (!await file.exists() && await rollback.exists()) {
      await rollback.rename(file.path);
    }
    rethrow;
  } finally {
    if (await temporary.exists()) await temporary.delete();
    if (await rollback.exists()) await rollback.delete();
  }
}

Future<Map<String, dynamic>> readStorage({File? file}) async {
  final storageFile = file ?? await _getInkFile();
  await _recoverInterruptedWrite(storageFile);

  if (!await storageFile.exists()) {
    final data = emptyStorage();
    await _writeAtomically(storageFile, jsonEncode(data));
    return data;
  }

  final contents = await storageFile.readAsString();
  if (contents.trim().isEmpty) {
    await _preserveLegacyFile(storageFile);
    final data = emptyStorage();
    await _writeAtomically(storageFile, jsonEncode(data));
    return data;
  }

  final decoded = jsonDecode(contents);
  if (decoded is! Map) {
    throw const FormatException(
      'The Ink data file is not a JSON object; the original was left unchanged.',
    );
  }
  final source = Map<String, dynamic>.from(decoded);
  final version = int.tryParse(source['schemaVersion']?.toString() ?? '');
  if (version == currentStorageVersion) {
    final tags = _mapList(source['tags'], 'tags');
    final activities = _mapList(source['activities'], 'activities');
    final entries = _mapList(source['entries'], 'entries');
    final templates = _includeBuiltInTemplates(
      _mapList(source['templates'], 'templates'),
    );
    if (templates.length != _mapList(source['templates'], 'templates').length) {
      final updated = Map<String, dynamic>.from(source)
        ..['tags'] = tags
        ..['activities'] = activities
        ..['entries'] = entries
        ..['templates'] = templates;
      await _writeAtomically(storageFile, jsonEncode(updated));
      return updated;
    }
    return source;
  }

  if (version != null && version > currentStorageVersion) {
    throw FormatException(
      'This data file uses a newer schema version ($version); the original was left unchanged.',
    );
  }

  await _preserveLegacyFile(storageFile);
  final migrated = migrateLegacyStorage(source);
  await _writeAtomically(storageFile, jsonEncode(migrated));
  return migrated;
}

Future<void> writeStorage(Map<String, dynamic> data, {File? file}) async {
  final storageFile = file ?? await _getInkFile();
  final existing = await readStorage(file: storageFile);
  final snapshot = <String, dynamic>{...existing, ...data}
    ..['schemaVersion'] = currentStorageVersion
    ..putIfAbsent('tags', () => <Map<String, dynamic>>[])
    ..putIfAbsent('activities', () => <Map<String, dynamic>>[])
    ..putIfAbsent('entries', () => <Map<String, dynamic>>[])
    ..putIfAbsent('templates', () => <Map<String, dynamic>>[]);
  await _writeAtomically(storageFile, jsonEncode(snapshot));
}
