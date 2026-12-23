import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

const String localImagePrefix = 'local://images/';

class ImageStorage {
  static const int _maxDownloadBytes = 25 * 1024 * 1024;

  static Future<Directory> _imageDirectory() async {
    final documents = await getApplicationDocumentsDirectory();
    final directory = Directory('${documents.path}/ink_images');
    await directory.create(recursive: true);
    return directory;
  }

  static Future<String> savePickedImage(XFile picked) async {
    final bytes = await picked.readAsBytes();
    return saveImageBytes(bytes, picked.name);
  }

  static Future<String> saveImageBytes(
    List<int> bytes,
    String originalName,
  ) async {
    final directory = await _imageDirectory();
    return _saveImageBytesToDirectory(bytes, originalName, directory);
  }

  static Future<String> _saveImageBytesToDirectory(
    List<int> bytes,
    String originalName,
    Directory directory,
  ) async {
    await directory.create(recursive: true);
    final extension = _safeExtension(originalName);
    final name = '${DateTime.now().microsecondsSinceEpoch}$extension';
    final file = File('${directory.path}/$name');
    await file.writeAsBytes(bytes, flush: true);
    return '$localImagePrefix$name';
  }

  static Future<String> downloadAndSave(
    String url, {
    Directory? imageDirectory,
  }) async {
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !const {'http', 'https'}.contains(uri.scheme) ||
        uri.host.isEmpty) {
      throw const FormatException('图片地址无效。');
    }
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.acceptHeader, 'image/*,*/*;q=0.8');
      final response = await request.close().timeout(
        const Duration(seconds: 30),
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('下载图片失败（HTTP ${response.statusCode}）');
      }
      final bytes = <int>[];
      await for (final chunk in response) {
        if (bytes.length + chunk.length > _maxDownloadBytes) {
          throw const FormatException('图片超过 25 MB，未保存。');
        }
        bytes.addAll(chunk);
      }
      if (bytes.isEmpty) throw const FormatException('下载到的图片为空。');
      final name = _fileNameFromResponse(uri, response);
      final directory = imageDirectory ?? await _imageDirectory();
      return _saveImageBytesToDirectory(bytes, name, directory);
    } finally {
      client.close(force: true);
    }
  }

  static Future<List<int>> readBytes(String reference) async {
    if (reference.startsWith(localImagePrefix)) {
      final file = await resolve(reference);
      if (file == null) throw const FileSystemException('本地图片不存在。');
      return file.readAsBytes();
    }
    if (reference.startsWith('http://') || reference.startsWith('https://')) {
      final uri = Uri.parse(reference);
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 15);
      try {
        final request = await client.getUrl(uri);
        final response = await request.close().timeout(
          const Duration(seconds: 30),
        );
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw HttpException('读取图片失败（HTTP ${response.statusCode}）');
        }
        final bytes = <int>[];
        await for (final chunk in response) {
          if (bytes.length + chunk.length > _maxDownloadBytes) {
            throw const FormatException('图片超过 25 MB。');
          }
          bytes.addAll(chunk);
        }
        return bytes;
      } finally {
        client.close(force: true);
      }
    }
    final file = File(reference);
    if (!await file.exists()) {
      throw const FileSystemException('图片文件不存在。');
    }
    return file.readAsBytes();
  }

  static Future<File?> resolve(String reference) async {
    if (!reference.startsWith(localImagePrefix)) return null;
    final name = reference.substring(localImagePrefix.length);
    if (name.isEmpty ||
        name == '.' ||
        name == '..' ||
        name.contains('/') ||
        name.contains(r'\')) {
      return null;
    }
    final directory = await _imageDirectory();
    final file = File('${directory.path}/$name');
    return await file.exists() ? file : null;
  }

  static Future<void> delete(String reference) async {
    final file = await resolve(reference);
    if (file != null) await file.delete();
  }

  static String? localImageName(String reference) {
    if (!reference.startsWith(localImagePrefix)) return null;
    final name = reference.substring(localImagePrefix.length);
    if (name.isEmpty ||
        name == '.' ||
        name == '..' ||
        name.contains('/') ||
        name.contains(r'\')) {
      return null;
    }
    return name;
  }

  static String _safeExtension(String name) {
    final dot = name.lastIndexOf('.');
    if (dot < 0 || dot == name.length - 1) return '.jpg';
    final extension = name.substring(dot).toLowerCase();
    return RegExp(r'^\.[a-z0-9]{1,8}$').hasMatch(extension)
        ? extension
        : '.jpg';
  }

  static String _fileNameFromResponse(Uri uri, HttpClientResponse response) {
    final disposition = response.headers.value(HttpHeaders.contentDisposition);
    final dispositionName = disposition == null
        ? null
        : RegExp(
            r'filename\*?=(?:UTF-8'
            '|")?([^";]+)',
          ).firstMatch(disposition)?.group(1);
    final pathName = uri.pathSegments.isEmpty ? null : uri.pathSegments.last;
    final rawName = dispositionName ?? pathName;
    final cleaned = rawName?.split('/').last.split(r'\').last.trim();
    if (cleaned != null && cleaned.isNotEmpty) return cleaned;
    final subtype = response.headers.contentType?.subType.toLowerCase();
    final extension = switch (subtype) {
      'jpeg' => 'jpg',
      'png' => 'png',
      'webp' => 'webp',
      'gif' => 'gif',
      'avif' => 'avif',
      _ => 'jpg',
    };
    return 'poster.$extension';
  }
}
