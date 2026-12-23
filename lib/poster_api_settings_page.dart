import 'dart:convert';

import 'package:flutter/material.dart';

import 'services/poster_api_service.dart';
import 'services/storage.dart';
import 'widgets/ink_image.dart';

class PosterApiSettingsPage extends StatefulWidget {
  const PosterApiSettingsPage({super.key});

  @override
  State<PosterApiSettingsPage> createState() => _PosterApiSettingsPageState();
}

class _PosterApiSettingsPageState extends State<PosterApiSettingsPage> {
  final _endpointController = TextEditingController();
  final _parametersController = TextEditingController(text: '{"q":"{query}"}');
  final _headersController = TextEditingController(text: '{}');
  final _resultsPathController = TextEditingController();
  final _imagePathController = TextEditingController();
  final _titlePathController = TextEditingController(text: 'title');
  String _method = 'GET';
  bool _loading = true;
  bool _saving = false;
  String? _message;
  List<PosterResult> _testResults = [];

  @override
  void initState() {
    super.initState();
    _loadConfig();
  }

  @override
  void dispose() {
    _endpointController.dispose();
    _parametersController.dispose();
    _headersController.dispose();
    _resultsPathController.dispose();
    _imagePathController.dispose();
    _titlePathController.dispose();
    super.dispose();
  }

  Future<void> _loadConfig() async {
    try {
      final data = await readStorage();
      final integrations = data['integrations'];
      final rawConfig = integrations is Map ? integrations['posterApi'] : null;
      if (rawConfig is Map) {
        final config = PosterApiConfig.fromJson(
          Map<String, dynamic>.from(rawConfig),
        );
        _endpointController.text = config.endpoint;
        _method = config.method;
        _parametersController.text = const JsonEncoder.withIndent(
          '  ',
        ).convert(config.parameters);
        _headersController.text = const JsonEncoder.withIndent(
          '  ',
        ).convert(config.headers);
        _resultsPathController.text = config.resultsPath;
        _imagePathController.text = config.imagePath;
        _titlePathController.text = config.titlePath;
      }
    } catch (error) {
      debugPrint('读取海报 API 配置失败: $error');
      if (mounted) _message = '读取配置失败';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Map<String, dynamic> _readJsonMap(String text, String label) {
    final decoded = jsonDecode(text);
    if (decoded is! Map) throw FormatException('$label 必须是 JSON 对象');
    return Map<String, dynamic>.from(decoded);
  }

  PosterApiConfig _currentConfig() {
    final headers = _readJsonMap(_headersController.text, '请求头');
    return PosterApiConfig(
      endpoint: _endpointController.text.trim(),
      method: _method,
      parameters: _readJsonMap(_parametersController.text, '请求参数'),
      headers: headers.map((key, value) => MapEntry(key, value.toString())),
      resultsPath: _resultsPathController.text.trim(),
      imagePath: _imagePathController.text.trim(),
      titlePath: _titlePathController.text.trim(),
    );
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _message = null;
    });
    try {
      final config = _currentConfig();
      final error = config.validationError;
      if (error != null) throw FormatException(error);
      final data = await readStorage();
      final integrations = data['integrations'] is Map
          ? Map<String, dynamic>.from(data['integrations'] as Map)
          : <String, dynamic>{};
      integrations['posterApi'] = config.toJson();
      data['integrations'] = integrations;
      await writeStorage(data);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) setState(() => _message = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _test() async {
    setState(() {
      _saving = true;
      _message = '正在测试…';
      _testResults = [];
    });
    try {
      final results = await PosterApiService.search(_currentConfig(), '电影');
      if (mounted) {
        setState(() {
          _testResults = results.take(6).toList();
          _message = '找到 ${results.length} 个图片结果';
        });
      }
    } catch (error) {
      if (mounted) setState(() => _message = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    String? hint,
    int lines = 1,
    TextInputType? keyboardType,
  }) {
    return TextField(
      controller: controller,
      minLines: lines == 1 ? 1 : lines,
      maxLines: lines,
      keyboardType: keyboardType,
      autocorrect: false,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        border: const OutlineInputBorder(),
        alignLabelWithHint: lines > 1,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('海报 API')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
              children: [
                Text(
                  '使用你有权限访问的 JSON API。参数中的 {query} 会替换成电影名；不会抓取网页内容。',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 18),
                _field(
                  'API 地址',
                  _endpointController,
                  hint: 'https://example.com/search',
                  keyboardType: TextInputType.url,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _method,
                  decoration: const InputDecoration(
                    labelText: '请求方式',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'GET', child: Text('GET')),
                    DropdownMenuItem(value: 'POST', child: Text('POST')),
                  ],
                  onChanged: (value) =>
                      setState(() => _method = value ?? 'GET'),
                ),
                const SizedBox(height: 12),
                _field(
                  '请求参数（JSON）',
                  _parametersController,
                  hint: '{"q":"{query}"}',
                  lines: 4,
                ),
                const SizedBox(height: 12),
                _field(
                  '请求头（JSON，可选）',
                  _headersController,
                  hint: '{"Authorization":"Bearer ..."}',
                  lines: 3,
                ),
                const SizedBox(height: 12),
                _field(
                  '结果路径',
                  _resultsPathController,
                  hint: 'data.items；留空表示整个返回内容',
                ),
                const SizedBox(height: 12),
                _field(
                  '图片 URL 字段',
                  _imagePathController,
                  hint: 'cover.url；留空自动识别常见字段',
                ),
                const SizedBox(height: 12),
                _field('标题字段（可选）', _titlePathController, hint: 'title'),
                if (_message != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _message!,
                    style: TextStyle(
                      color:
                          _message!.startsWith('找到') ||
                              _message!.startsWith('正在测试')
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                if (_testResults.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _testResults
                        .map(
                          (result) => ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: SizedBox(
                              width: 76,
                              height: 108,
                              child: InkImage(reference: result.imageUrl),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
                const SizedBox(height: 18),
                OutlinedButton.icon(
                  onPressed: _saving ? null : _test,
                  icon: const Icon(Icons.wifi_tethering_outlined),
                  label: const Text('测试接口'),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? '处理中…' : '保存'),
                ),
                const SizedBox(height: 8),
                Text(
                  '带密钥的请求头会保存在本机数据文件中；该文件目前未加密。公开 API 请使用 HTTPS。',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
    );
  }
}
