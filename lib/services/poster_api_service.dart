import 'dart:convert';
import 'dart:io';

class PosterApiConfig {
  final String endpoint;
  final String method;
  final Map<String, dynamic> parameters;
  final Map<String, String> headers;
  final String resultsPath;
  final String imagePath;
  final String titlePath;

  const PosterApiConfig({
    required this.endpoint,
    required this.method,
    required this.parameters,
    required this.headers,
    required this.resultsPath,
    required this.imagePath,
    required this.titlePath,
  });

  factory PosterApiConfig.fromJson(Map<String, dynamic> json) {
    final parameters = json['parameters'];
    final headers = json['headers'];
    return PosterApiConfig(
      endpoint: json['endpoint']?.toString() ?? '',
      method: json['method']?.toString() == 'POST' ? 'POST' : 'GET',
      parameters: parameters is Map
          ? Map<String, dynamic>.from(parameters)
          : const {'q': '{query}'},
      headers: headers is Map
          ? headers.map(
              (key, value) => MapEntry(key.toString(), value.toString()),
            )
          : const {},
      resultsPath: json['resultsPath']?.toString() ?? '',
      imagePath: json['imagePath']?.toString() ?? '',
      titlePath: json['titlePath']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'endpoint': endpoint,
    'method': method,
    'parameters': parameters,
    'headers': headers,
    'resultsPath': resultsPath,
    'imagePath': imagePath,
    'titlePath': titlePath,
  };

  String? get validationError {
    final uri = Uri.tryParse(endpoint.trim());
    if (uri == null || uri.host.isEmpty || !uri.hasScheme) {
      return '请输入有效的 API 地址';
    }
    if (uri.scheme != 'https' &&
        !(uri.scheme == 'http' && _isLocalHost(uri.host))) {
      return '公开 API 请使用 HTTPS';
    }
    if (method != 'GET' && method != 'POST') {
      return '请求方式只能选择 GET 或 POST';
    }
    if (parameters.isEmpty) return '至少设置一个请求参数';
    return null;
  }

  bool _isLocalHost(String host) {
    final normalized = host.toLowerCase();
    return normalized == 'localhost' ||
        normalized == '127.0.0.1' ||
        normalized == '10.0.2.2' ||
        normalized.startsWith('10.') ||
        normalized.startsWith('192.168.') ||
        RegExp(r'^172\.(1[6-9]|2[0-9]|3[01])\.').hasMatch(normalized);
  }
}

class PosterResult {
  final String title;
  final String imageUrl;

  const PosterResult({required this.title, required this.imageUrl});
}

class PosterApiService {
  static Future<List<PosterResult>> search(
    PosterApiConfig config,
    String query,
  ) async {
    final validationError = config.validationError;
    if (validationError != null) throw FormatException(validationError);
    if (query.trim().isEmpty) return [];

    final endpoint = config.endpoint.replaceAll(
      '{query}',
      Uri.encodeQueryComponent(query.trim()),
    );
    final uri = Uri.parse(endpoint);
    final parameters = _replaceQuery(config.parameters, query.trim());
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = config.method == 'POST'
          ? await client.postUrl(uri)
          : await client.getUrl(_withQuery(uri, parameters));
      request.headers.set(
        HttpHeaders.acceptHeader,
        'application/json, text/plain, */*',
      );
      for (final header in config.headers.entries) {
        request.headers.set(header.key, header.value);
      }
      if (config.method == 'POST') {
        request.headers.contentType = ContentType.json;
        request.add(utf8.encode(jsonEncode(parameters)));
      }
      final response = await request.close().timeout(
        const Duration(seconds: 20),
      );
      final body = await utf8.decoder.bind(response).join();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('API 请求失败（HTTP ${response.statusCode}）');
      }
      return _parseResults(config, body);
    } finally {
      client.close(force: true);
    }
  }

  static Uri _withQuery(Uri uri, Map<String, dynamic> parameters) {
    final query = <String, String>{...uri.queryParameters};
    for (final entry in parameters.entries) {
      final value = entry.value;
      query[entry.key] = value is Map || value is List
          ? jsonEncode(value)
          : value.toString();
    }
    return uri.replace(queryParameters: query);
  }

  static Map<String, dynamic> _replaceQuery(
    Map<String, dynamic> parameters,
    String query,
  ) {
    dynamic replace(dynamic value) {
      if (value is String) return value.replaceAll('{query}', query);
      if (value is List) return value.map(replace).toList();
      if (value is Map) {
        return value.map(
          (key, nested) => MapEntry(key.toString(), replace(nested)),
        );
      }
      return value;
    }

    return Map<String, dynamic>.from(
      parameters.map((key, value) => MapEntry(key, replace(value))),
    );
  }

  static List<PosterResult> _parseResults(PosterApiConfig config, String body) {
    dynamic decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      final uri = Uri.tryParse(body.trim());
      if (uri != null && _isImageUrl(uri)) {
        return [PosterResult(title: '', imageUrl: uri.toString())];
      }
      throw const FormatException('API 必须返回图片网址或 JSON。');
    }

    final resultRoot = _readPath(decoded, config.resultsPath);
    if (resultRoot == null) throw const FormatException('没有找到搜索结果。');
    final candidates = resultRoot is List ? resultRoot : [resultRoot];
    final results = <PosterResult>[];
    final seenUrls = <String>{};
    for (final item in candidates) {
      final rawImage = config.imagePath.trim().isEmpty
          ? _guessImage(item)
          : _readPath(item, config.imagePath);
      final imageUrl = rawImage is String
          ? Uri.tryParse(rawImage.trim())
          : null;
      if (imageUrl == null || !_isImageUrl(imageUrl)) continue;
      if (!seenUrls.add(imageUrl.toString())) continue;
      final rawTitle = config.titlePath.trim().isEmpty
          ? null
          : _readPath(item, config.titlePath);
      results.add(
        PosterResult(
          title: rawTitle?.toString() ?? '',
          imageUrl: imageUrl.toString(),
        ),
      );
    }
    return results;
  }

  static dynamic _guessImage(dynamic item) {
    if (item is! Map) return item;
    for (final key in [
      'image',
      'imageUrl',
      'image_url',
      'poster',
      'cover',
      'url',
    ]) {
      final value = item[key];
      if (value is String) return value;
      if (value is Map && value['url'] is String) return value['url'];
    }
    return null;
  }

  static dynamic _readPath(dynamic value, String path) {
    if (path.trim().isEmpty) return value;
    var current = value;
    final segments = RegExp(
      r'[^.\[\]]+',
    ).allMatches(path).map((match) => match.group(0)!).toList();
    for (final segment in segments) {
      if (current is Map) {
        current = current[segment];
      } else if (current is List) {
        final index = int.tryParse(segment);
        if (index == null || index < 0 || index >= current.length) return null;
        current = current[index];
      } else {
        return null;
      }
      if (current == null) return null;
    }
    return current;
  }

  static bool _isImageUrl(Uri uri) =>
      (uri.scheme == 'https' || uri.scheme == 'http') && uri.host.isNotEmpty;
}
