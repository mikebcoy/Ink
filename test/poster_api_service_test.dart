import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ink/services/poster_api_service.dart';

void main() {
  test('custom JSON API maps poster results and query parameters', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final requestFuture = server.first;
    final config = PosterApiConfig(
      endpoint: 'http://127.0.0.1:${server.port}/search',
      method: 'GET',
      parameters: const {'term': '{query}', 'language': 'zh-CN'},
      headers: const {'X-Test': 'configured'},
      resultsPath: 'data.items',
      imagePath: 'cover.url',
      titlePath: 'name',
    );

    final resultsFuture = PosterApiService.search(config, '花样年华');
    final request = await requestFuture;
    expect(request.uri.queryParameters['term'], '花样年华');
    expect(request.uri.queryParameters['language'], 'zh-CN');
    expect(request.headers.value('X-Test'), 'configured');
    request.response
      ..headers.contentType = ContentType.json
      ..write(
        jsonEncode({
          'data': {
            'items': [
              {
                'name': '花样年华',
                'cover': {'url': 'https://images.example/poster.jpg'},
              },
              {
                'name': 'invalid',
                'cover': {'url': 'javascript:alert(1)'},
              },
            ],
          },
        }),
      );
    await request.response.close();

    final results = await resultsFuture;
    expect(results, hasLength(1));
    expect(results.single.title, '花样年华');
    expect(results.single.imageUrl, 'https://images.example/poster.jpg');
  });

  test('custom JSON API supports POST and inferred poster fields', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final requestFuture = server.first;
    final config = PosterApiConfig(
      endpoint: 'http://127.0.0.1:${server.port}/search',
      method: 'POST',
      parameters: const {'search': '{query}'},
      headers: const {},
      resultsPath: 'items',
      imagePath: '',
      titlePath: 'title',
    );

    final resultsFuture = PosterApiService.search(config, 'Arrival');
    final request = await requestFuture;
    expect(request.method, 'POST');
    expect(jsonDecode(await utf8.decoder.bind(request).join()), {
      'search': 'Arrival',
    });
    request.response
      ..headers.contentType = ContentType.json
      ..write(
        jsonEncode({
          'items': [
            {
              'title': 'Arrival',
              'poster': {'url': 'https://images.example/arrival.jpg'},
            },
          ],
        }),
      );
    await request.response.close();

    final results = await resultsFuture;
    expect(results.single.title, 'Arrival');
    expect(results.single.imageUrl, 'https://images.example/arrival.jpg');
  });

  test('public HTTP poster API endpoints are rejected', () {
    final config = PosterApiConfig(
      endpoint: 'http://example.com/search',
      method: 'GET',
      parameters: const {'q': '{query}'},
      headers: const {},
      resultsPath: '',
      imagePath: '',
      titlePath: '',
    );

    expect(config.validationError, '公开 API 请使用 HTTPS');
  });
}
