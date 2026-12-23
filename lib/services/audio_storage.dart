import 'dart:io';

import 'package:path_provider/path_provider.dart';

const String localAudioPrefix = 'local://audio/';

class AudioStorage {
  static Future<Directory> _audioDirectory() async {
    final documents = await getApplicationDocumentsDirectory();
    final directory = Directory('${documents.path}/ink_audio');
    await directory.create(recursive: true);
    return directory;
  }

  static Future<String> newRecordingPath() async {
    final directory = await _audioDirectory();
    final name = '${DateTime.now().microsecondsSinceEpoch}.m4a';
    return '${directory.path}/$name';
  }

  static Future<String> saveAudioBytes(List<int> bytes) async {
    final path = await newRecordingPath();
    await File(path).writeAsBytes(bytes, flush: true);
    final reference = await referenceForPath(path);
    if (reference == null) {
      throw StateError('Could not create a valid local audio reference.');
    }
    return reference;
  }

  static Future<String?> referenceForPath(String path) async {
    final fileName = path.split(Platform.pathSeparator).last;
    if (!RegExp(r'^[a-zA-Z0-9_-]+\.m4a$').hasMatch(fileName)) return null;
    final directory = await _audioDirectory();
    final expectedPath = '${directory.path}${Platform.pathSeparator}$fileName';
    if (File(path).absolute.path != File(expectedPath).absolute.path) {
      return null;
    }
    return await File(path).exists() ? '$localAudioPrefix$fileName' : null;
  }

  static Future<File?> resolve(String reference) async {
    if (!reference.startsWith(localAudioPrefix)) return null;
    final fileName = reference.substring(localAudioPrefix.length);
    if (!RegExp(r'^[a-zA-Z0-9_-]+\.m4a$').hasMatch(fileName)) return null;
    final directory = await _audioDirectory();
    final file = File('${directory.path}${Platform.pathSeparator}$fileName');
    return await file.exists() ? file : null;
  }

  static Future<void> delete(String reference) async {
    final file = await resolve(reference);
    if (file != null) await file.delete();
  }

  static String? localAudioName(String reference) {
    if (!reference.startsWith(localAudioPrefix)) return null;
    final name = reference.substring(localAudioPrefix.length);
    if (!RegExp(r'^[a-zA-Z0-9_-]+\.m4a$').hasMatch(name)) return null;
    return name;
  }
}
