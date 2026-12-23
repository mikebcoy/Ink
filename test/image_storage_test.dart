import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ink/services/image_storage.dart';

void main() {
  test('downloads a poster into app-local image storage', () async {
    final directory = await Directory.systemTemp.createTemp('ink-image-test-');
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() async {
      await server.close(force: true);
      await directory.delete(recursive: true);
    });

    final response = server.first.then((request) async {
      request.response
        ..headers.contentType = ContentType('image', 'jpeg')
        ..headers.set(
          HttpHeaders.contentDisposition,
          'attachment; filename=poster.jpg',
        )
        ..add(utf8.encode('poster-bytes'));
      await request.response.close();
    });
    final reference = await ImageStorage.downloadAndSave(
      'http://127.0.0.1:${server.port}/poster',
      imageDirectory: Directory('${directory.path}/images'),
    );
    await response;

    expect(reference, startsWith(localImagePrefix));
    expect(
      await File(
        '${directory.path}/images/${ImageStorage.localImageName(reference)}',
      ).readAsBytes(),
      utf8.encode('poster-bytes'),
    );
    expect(ImageStorage.localImageName(reference), endsWith('.jpg'));
  });
}
