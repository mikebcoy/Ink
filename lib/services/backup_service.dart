import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';

import 'audio_storage.dart';
import 'image_storage.dart';
import 'storage.dart';

const String backupProtocol = 'ink.backup';
const int backupVersion = 1;

class InkBackupBundle {
  final Map<String, dynamic> data;
  final Map<String, Uint8List> images;
  final Map<String, Uint8List> audioFiles;
  final int missingImageCount;
  final int missingAudioCount;

  const InkBackupBundle({
    required this.data,
    required this.images,
    required this.missingImageCount,
    this.audioFiles = const {},
    this.missingAudioCount = 0,
  });
}

class BackupImportPreview {
  final InkBackupBundle bundle;
  final int newEntryCount;
  final int duplicateEntryCount;
  final int newTagCount;
  final int newActivityCount;
  final int newTemplateCount;

  const BackupImportPreview({
    required this.bundle,
    required this.newEntryCount,
    required this.duplicateEntryCount,
    required this.newTagCount,
    required this.newActivityCount,
    required this.newTemplateCount,
  });
}

class BackupImportResult {
  final int importedEntryCount;
  final int duplicateEntryCount;
  final int importedImageCount;
  final int importedAudioCount;
  final int missingImageCount;
  final int missingAudioCount;

  const BackupImportResult({
    required this.importedEntryCount,
    required this.duplicateEntryCount,
    required this.importedImageCount,
    required this.importedAudioCount,
    required this.missingImageCount,
    required this.missingAudioCount,
  });
}

class BackupService {
  static Future<String?> exportCurrent() async {
    final data = await readStorage();
    final images = <String, Uint8List>{};
    final audioFiles = <String, Uint8List>{};
    final entries = data['entries'] as List<dynamic>? ?? [];
    for (final rawEntry in entries) {
      if (rawEntry is! Map) continue;
      final references = rawEntry['images'];
      if (references is List) {
        for (final reference in references) {
          final value = reference.toString();
          final name = ImageStorage.localImageName(value);
          if (name == null || images.containsKey(name)) continue;
          final file = await ImageStorage.resolve(value);
          if (file != null) images[name] = await file.readAsBytes();
        }
      }
      final audioReferences = rawEntry['audioNotes'];
      if (audioReferences is List) {
        for (final reference in audioReferences) {
          final value = reference.toString();
          final name = AudioStorage.localAudioName(value);
          if (name == null || audioFiles.containsKey(name)) continue;
          final file = await AudioStorage.resolve(value);
          if (file != null) audioFiles[name] = await file.readAsBytes();
        }
      }
    }
    for (final collectionName in ['tags', 'activities']) {
      final records = data[collectionName] as List<dynamic>? ?? [];
      for (final record in records) {
        if (record is! Map) continue;
        final reference = record['coverImage']?.toString();
        if (reference == null) continue;
        final name = ImageStorage.localImageName(reference);
        if (name == null || images.containsKey(name)) continue;
        final file = await ImageStorage.resolve(reference);
        if (file != null) images[name] = await file.readAsBytes();
      }
    }

    final bytes = encodeBackup(data, images, audioFiles: audioFiles);
    return FilePicker.saveFile(
      dialogTitle: '导出 Ink 全量备份',
      fileName:
          'ink-backup-${DateTime.now().toIso8601String().substring(0, 10)}.inkbackup',
      type: FileType.custom,
      allowedExtensions: const ['inkbackup'],
      bytes: bytes,
    );
  }

  static bool _isSecretName(String name) {
    final normalized = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    return normalized.contains('authorization') ||
        normalized.contains('token') ||
        normalized.contains('secret') ||
        normalized.contains('password') ||
        normalized.contains('apikey') ||
        normalized.contains('accesskey') ||
        normalized.contains('authkey') ||
        normalized == 'key' ||
        normalized.endsWith('key');
  }

  static dynamic _withoutSecrets(dynamic value) {
    if (value is Map) {
      return Map<String, dynamic>.from(value)
        ..removeWhere((key, _) => _isSecretName(key.toString()))
        ..updateAll((_, nested) => _withoutSecrets(nested));
    }
    if (value is List) return value.map(_withoutSecrets).toList();
    return value;
  }

  static Future<BackupImportPreview?> chooseImport() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['inkbackup'],
      withData: true,
      allowMultiple: false,
    );
    if (result == null || result.files.isEmpty) return null;

    final picked = result.files.single;
    final bytes =
        picked.bytes ??
        (picked.path == null ? null : await File(picked.path!).readAsBytes());
    if (bytes == null) {
      throw const FormatException('无法读取所选备份文件。');
    }

    final bundle = decodeBackup(bytes);
    final current = await readStorage();
    return previewImport(current, bundle);
  }

  static Uint8List encodeBackup(
    Map<String, dynamic> data,
    Map<String, List<int>> images, {
    Map<String, List<int>> audioFiles = const {},
  }) {
    final archive = Archive();
    final snapshot = Map<String, dynamic>.from(data)
      ..['schemaVersion'] = currentStorageVersion;
    final integrations = snapshot['integrations'];
    if (integrations is Map) {
      final exportedIntegrations = Map<String, dynamic>.from(integrations)
        ..remove('tmdbReadAccessToken');
      final posterApi = exportedIntegrations['posterApi'];
      if (posterApi is Map) {
        final safePosterApi = Map<String, dynamic>.from(posterApi);
        final endpoint = safePosterApi['endpoint']?.toString();
        final endpointUri = endpoint == null ? null : Uri.tryParse(endpoint);
        if (endpointUri != null && endpointUri.queryParameters.isNotEmpty) {
          final safeEndpoint = endpointUri
              .replace(
                queryParameters: Map.fromEntries(
                  endpointUri.queryParametersAll.entries
                      .where((entry) => !_isSecretName(entry.key))
                      .map((entry) => MapEntry(entry.key, entry.value.first)),
                ),
              )
              .toString();
          safePosterApi['endpoint'] = safeEndpoint.replaceFirst(
            RegExp(r'\?(?=#|$)'),
            '',
          );
        }
        final parameters = safePosterApi['parameters'];
        if (parameters is Map) {
          safePosterApi['parameters'] = _withoutSecrets(parameters);
        }
        final headers = safePosterApi['headers'];
        if (headers is Map) {
          safePosterApi['headers'] = Map<String, dynamic>.from(headers)
            ..removeWhere((key, _) => _isSecretName(key.toString()));
        }
        exportedIntegrations['posterApi'] = safePosterApi;
      }
      if (exportedIntegrations.isEmpty) {
        snapshot.remove('integrations');
      } else {
        snapshot['integrations'] = exportedIntegrations;
      }
    }
    final dataBytes = utf8.encode(jsonEncode(snapshot));
    final manifestBytes = utf8.encode(
      jsonEncode({
        'protocol': backupProtocol,
        'version': backupVersion,
        'createdAt': DateTime.now().toUtc().toIso8601String(),
        'counts': {
          'tags': (snapshot['tags'] as List?)?.length ?? 0,
          'activities': (snapshot['activities'] as List?)?.length ?? 0,
          'entries': (snapshot['entries'] as List?)?.length ?? 0,
          'templates': (snapshot['templates'] as List?)?.length ?? 0,
        },
      }),
    );
    archive.addFile(ArchiveFile.bytes('manifest.json', manifestBytes));
    archive.addFile(ArchiveFile.bytes('data.json', dataBytes));
    for (final image in images.entries) {
      final name = image.key;
      if (!_isSafeArchiveImageName(name)) {
        throw FormatException('无效的本地图片文件名：$name');
      }
      archive.addFile(ArchiveFile.bytes('images/$name', image.value));
    }
    for (final audio in audioFiles.entries) {
      final name = audio.key;
      if (!_isSafeArchiveAudioName(name)) {
        throw FormatException('无效的本地录音文件名：$name');
      }
      archive.addFile(ArchiveFile.bytes('audio/$name', audio.value));
    }
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  static InkBackupBundle decodeBackup(List<int> bytes) {
    final archive = ZipDecoder().decodeBytes(bytes, verify: true);
    final files = <String, ArchiveFile>{};
    for (final item in archive) {
      if (!item.isFile || item.isSymbolicLink) continue;
      if (files.containsKey(item.name)) {
        throw FormatException('备份中包含重名文件：${item.name}');
      }
      files[item.name] = item;
    }

    final manifestFile = files['manifest.json'];
    final dataFile = files['data.json'];
    if (manifestFile == null || dataFile == null) {
      throw const FormatException('备份缺少 manifest.json 或 data.json。');
    }

    final manifest = _decodeJsonObject(manifestFile.content, 'manifest.json');
    if (manifest['protocol'] != backupProtocol ||
        manifest['version'] != backupVersion) {
      throw const FormatException('不支持此 Ink 备份格式或版本。');
    }
    final rawData = _decodeJsonObject(dataFile.content, 'data.json');
    final version = int.tryParse(rawData['schemaVersion']?.toString() ?? '');
    final data = version == currentStorageVersion
        ? rawData
        : migrateLegacyStorage(rawData);
    _validateSnapshot(data);

    final images = <String, Uint8List>{};
    final audioFiles = <String, Uint8List>{};
    for (final archiveEntry in files.entries) {
      if (!archiveEntry.key.startsWith('images/')) continue;
      final name = archiveEntry.key.substring('images/'.length);
      if (!_isSafeArchiveImageName(name)) {
        throw FormatException('备份中包含无效图片路径：${archiveEntry.key}');
      }
      images[name] = archiveEntry.value.content;
    }
    for (final archiveEntry in files.entries) {
      if (!archiveEntry.key.startsWith('audio/')) continue;
      final name = archiveEntry.key.substring('audio/'.length);
      if (!_isSafeArchiveAudioName(name)) {
        throw FormatException('备份中包含无效录音路径：${archiveEntry.key}');
      }
      audioFiles[name] = archiveEntry.value.content;
    }

    final referencedImages = <String>{};
    final referencedAudio = <String>{};
    for (final rawEntry in data['entries'] as List<dynamic>) {
      final entry = rawEntry as Map;
      final refs = entry['images'];
      if (refs is List) {
        for (final ref in refs) {
          final name = ImageStorage.localImageName(ref.toString());
          if (name != null) referencedImages.add(name);
        }
      }
      final audioRefs = entry['audioNotes'];
      if (audioRefs is List) {
        for (final ref in audioRefs) {
          final name = AudioStorage.localAudioName(ref.toString());
          if (name != null) referencedAudio.add(name);
        }
      }
    }
    for (final collectionName in ['tags', 'activities']) {
      for (final rawRecord
          in data[collectionName] as List<dynamic>? ?? const []) {
        final record = rawRecord as Map;
        final name = ImageStorage.localImageName(
          record['coverImage']?.toString() ?? '',
        );
        if (name != null) referencedImages.add(name);
      }
    }
    final missingCount = referencedImages
        .where((name) => !images.containsKey(name))
        .length;
    final missingAudioCount = referencedAudio
        .where((name) => !audioFiles.containsKey(name))
        .length;
    return InkBackupBundle(
      data: data,
      images: images,
      missingImageCount: missingCount,
      audioFiles: audioFiles,
      missingAudioCount: missingAudioCount,
    );
  }

  static BackupImportPreview previewImport(
    Map<String, dynamic> current,
    InkBackupBundle bundle,
  ) {
    return BackupImportPreview(
      bundle: bundle,
      newEntryCount: _newCount(current['entries'], bundle.data['entries']),
      duplicateEntryCount: _duplicateCount(
        current['entries'],
        bundle.data['entries'],
      ),
      newTagCount: _newCount(current['tags'], bundle.data['tags']),
      newActivityCount: _newCount(
        current['activities'],
        bundle.data['activities'],
      ),
      newTemplateCount: _newCount(
        current['templates'],
        bundle.data['templates'],
      ),
    );
  }

  static Future<BackupImportResult> applyImport(
    BackupImportPreview preview,
  ) async {
    final current = await readStorage();
    final incoming = preview.bundle.data;
    final currentEntryIds = _ids(current['entries']);
    final incomingEntries = incoming['entries'] as List<dynamic>;
    final newEntries = incomingEntries
        .where((entry) => !currentEntryIds.contains(_idOf(entry)))
        .map((entry) => Map<String, dynamic>.from(entry as Map))
        .toList();
    final currentTagIds = _ids(current['tags']);
    final currentActivityIds = _ids(current['activities']);
    final newTags = _asMaps(incoming['tags'])
        .where((item) => !currentTagIds.contains(_idOf(item)))
        .map(Map<String, dynamic>.from)
        .toList();
    final newActivities = _asMaps(incoming['activities'])
        .where((item) => !currentActivityIds.contains(_idOf(item)))
        .map(Map<String, dynamic>.from)
        .toList();

    final imageRemap = <String, String>{};
    final audioRemap = <String, String>{};
    final createdImageRefs = <String>[];
    final createdAudioRefs = <String>[];
    try {
      for (final entry in newEntries) {
        final rawImages = entry['images'];
        if (rawImages is List) {
          final newImages = <String>[];
          for (final rawReference in rawImages) {
            final reference = rawReference.toString();
            final name = ImageStorage.localImageName(reference);
            final bytes = name == null ? null : preview.bundle.images[name];
            if (name == null || bytes == null) {
              newImages.add(reference);
              continue;
            }
            final savedReference = imageRemap.putIfAbsent(reference, () => '');
            if (savedReference.isEmpty) {
              final importedReference = await ImageStorage.saveImageBytes(
                bytes,
                name,
              );
              imageRemap[reference] = importedReference;
              createdImageRefs.add(importedReference);
              newImages.add(importedReference);
            } else {
              newImages.add(savedReference);
            }
          }
          entry['images'] = newImages;
        }
        final rawAudio = entry['audioNotes'];
        if (rawAudio is List) {
          final newAudio = <String>[];
          for (final rawReference in rawAudio) {
            final reference = rawReference.toString();
            final name = AudioStorage.localAudioName(reference);
            final bytes = name == null ? null : preview.bundle.audioFiles[name];
            if (name == null || bytes == null) {
              newAudio.add(reference);
              continue;
            }
            var savedReference = audioRemap[reference];
            if (savedReference == null) {
              savedReference = await AudioStorage.saveAudioBytes(bytes);
              audioRemap[reference] = savedReference;
              createdAudioRefs.add(savedReference);
            }
            newAudio.add(savedReference);
          }
          entry['audioNotes'] = newAudio;
        }
      }
      for (final record in [...newTags, ...newActivities]) {
        final reference = record['coverImage']?.toString();
        if (reference == null) continue;
        final name = ImageStorage.localImageName(reference);
        final bytes = name == null ? null : preview.bundle.images[name];
        if (name == null || bytes == null) continue;
        var savedReference = imageRemap[reference];
        if (savedReference == null) {
          savedReference = await ImageStorage.saveImageBytes(bytes, name);
          imageRemap[reference] = savedReference;
          createdImageRefs.add(savedReference);
        }
        record['coverImage'] = savedReference;
      }

      final merged = Map<String, dynamic>.from(current);
      merged['tags'] = _mergeById(current['tags'], newTags);
      merged['activities'] = _mergeById(current['activities'], newActivities);
      merged['templates'] = _mergeById(
        current['templates'],
        incoming['templates'],
      );
      merged['entries'] = _mergeById(current['entries'], newEntries);
      await writeStorage(merged);
    } catch (_) {
      for (final reference in createdImageRefs) {
        await ImageStorage.delete(reference);
      }
      for (final reference in createdAudioRefs) {
        await AudioStorage.delete(reference);
      }
      rethrow;
    }

    return BackupImportResult(
      importedEntryCount: newEntries.length,
      duplicateEntryCount: incomingEntries.length - newEntries.length,
      importedImageCount: createdImageRefs.length,
      importedAudioCount: createdAudioRefs.length,
      missingImageCount: preview.bundle.missingImageCount,
      missingAudioCount: preview.bundle.missingAudioCount,
    );
  }

  static int _newCount(Object? current, Object? incoming) {
    final ids = _ids(current);
    return _asMaps(incoming).where((item) => !ids.contains(_idOf(item))).length;
  }

  static int _duplicateCount(Object? current, Object? incoming) =>
      _asMaps(incoming).length - _newCount(current, incoming);

  static Set<String> _ids(Object? value) =>
      _asMaps(value).map(_idOf).where((id) => id.isNotEmpty).toSet();

  static String _idOf(Object? item) =>
      item is Map ? item['id']?.toString() ?? '' : '';

  static List<Map<String, dynamic>> _asMaps(Object? value) {
    if (value == null) return [];
    if (value is! List) {
      throw const FormatException('备份数据集合格式无效。');
    }
    return value.map((item) {
      if (item is! Map) {
        throw const FormatException('备份中包含无效记录。');
      }
      return Map<String, dynamic>.from(item);
    }).toList();
  }

  static List<Map<String, dynamic>> _mergeById(
    Object? current,
    Object? incoming,
  ) {
    final result = _asMaps(current);
    final ids = _ids(current);
    for (final item in _asMaps(incoming)) {
      final id = _idOf(item);
      if (id.isEmpty) {
        throw const FormatException('备份记录缺少稳定 id。');
      }
      if (ids.add(id)) result.add(item);
    }
    return result;
  }

  static Map<String, dynamic> _decodeJsonObject(
    List<int> bytes,
    String fileName,
  ) {
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map) {
      throw FormatException('$fileName 必须是 JSON 对象。');
    }
    return Map<String, dynamic>.from(decoded);
  }

  static void _validateSnapshot(Map<String, dynamic> data) {
    for (final key in ['tags', 'activities', 'entries', 'templates']) {
      _asMaps(data[key]);
    }
  }

  static bool _isSafeArchiveImageName(String name) =>
      name.isNotEmpty &&
      name != '.' &&
      name != '..' &&
      !name.contains('/') &&
      !name.contains(r'\') &&
      !name.contains('..');

  static bool _isSafeArchiveAudioName(String name) =>
      RegExp(r'^[a-zA-Z0-9_-]+\.m4a$').hasMatch(name);
}
