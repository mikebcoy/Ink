import 'dart:async';

import 'package:flutter/material.dart';

import 'services/storage.dart';
import 'services/image_storage.dart';
import 'services/poster_api_service.dart';
import 'widgets/ink_image.dart';

class PosterBatchPage extends StatefulWidget {
  final List<Map<String, dynamic>> entries;
  final PosterApiConfig config;

  const PosterBatchPage({
    super.key,
    required this.entries,
    required this.config,
  });

  @override
  State<PosterBatchPage> createState() => _PosterBatchPageState();
}

class _PosterBatchPageState extends State<PosterBatchPage> {
  final List<_PosterItem> _items = [];
  bool _loading = true;
  bool _saving = false;
  int _processed = 0;

  @override
  void initState() {
    super.initState();
    _findPosters();
  }

  Future<void> _findPosters() async {
    for (final entry in widget.entries) {
      final title = entry['title']?.toString().trim() ?? '';
      final item = _PosterItem(entry: entry, title: title);
      if (title.isNotEmpty) {
        try {
          item.results = await PosterApiService.search(widget.config, title);
          item.selected =
              _exactMatch(title, item.results) ??
              (item.results.length == 1 ? item.results.single : null);
        } catch (error) {
          item.error = error.toString();
        }
      } else {
        item.error = '记录没有标题';
      }
      if (!mounted) return;
      setState(() {
        _items.add(item);
        _processed++;
      });
      if (_processed < widget.entries.length) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  PosterResult? _exactMatch(String title, List<PosterResult> results) {
    final normalized = _normalize(title);
    for (final result in results) {
      if (result.title.isNotEmpty && _normalize(result.title) == normalized) {
        return result;
      }
    }
    return null;
  }

  String _normalize(String value) => value.toLowerCase().replaceAll(
    RegExp(r'[\s\p{P}\p{S}]', unicode: true),
    '',
  );

  Future<void> _savePosters() async {
    if (_saving) return;
    final selected = _items.where((item) => item.selected != null).toList();
    if (selected.isEmpty) return;
    setState(() => _saving = true);
    final downloadedImages = <String>[];
    try {
      final data = await readStorage();
      final storedEntries = (data['entries'] as List? ?? [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      var updated = 0;
      for (final item in selected) {
        final id = item.entry['id']?.toString();
        if (id == null || id.isEmpty) continue;
        final index = storedEntries.indexWhere(
          (entry) => entry['id']?.toString() == id,
        );
        if (index < 0) continue;
        final entry = storedEntries[index];
        final images = entry['images'];
        if (images is List && images.isNotEmpty) continue;
        final poster = item.selected!;
        final localReference = await ImageStorage.downloadAndSave(
          poster.imageUrl,
        );
        downloadedImages.add(localReference);
        entry['images'] = [localReference];
        storedEntries[index] = entry;
        updated++;
      }
      data['entries'] = storedEntries;
      await writeStorage(data);
      if (!mounted) return;
      Navigator.pop(context, updated > 0);
    } catch (error) {
      for (final reference in downloadedImages) {
        try {
          await ImageStorage.delete(reference);
        } catch (cleanupError) {
          debugPrint('清理未保存海报失败: $cleanupError');
        }
      }
      debugPrint('批量保存电影海报失败: $error');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('保存失败，原有记录未更改')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedCount = _items.where((item) => item.selected != null).length;
    return Scaffold(
      appBar: AppBar(title: const Text('批量添加海报')),
      body: Column(
        children: [
          if (_loading) const LinearProgressIndicator(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              _loading
                  ? '正在查找 $_processed / ${widget.entries.length} 条影片。'
                  : '已匹配 $selectedCount 条记录；检查结果后再保存。已有图片的记录不会被替换。',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Expanded(
            child: _items.isEmpty && !_loading
                ? const Center(child: Text('没有可查找的电影记录'))
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    itemCount: _items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) => _buildItem(_items[index]),
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _loading || _saving || selectedCount == 0
                      ? null
                      : _savePosters,
                  icon: const Icon(Icons.download_done_outlined),
                  label: Text(_saving ? '保存中…' : '确认添加 $selectedCount 张海报'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItem(_PosterItem item) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.title.isEmpty ? '（无标题）' : item.title,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            if (item.results.isNotEmpty)
              DropdownButtonFormField<PosterResult?>(
                initialValue: item.selected,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: '匹配的海报',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: [
                  const DropdownMenuItem<PosterResult?>(
                    value: null,
                    child: Text('不添加海报'),
                  ),
                  ...item.results.map(
                    (result) => DropdownMenuItem<PosterResult?>(
                      value: result,
                      child: Text(
                        result.title.isEmpty ? '海报' : result.title,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
                onChanged: (result) => setState(() => item.selected = result),
              )
            else
              Text(
                item.error ?? '没有搜索结果',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (item.selected case final selected?) ...[
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox(
                      width: 54,
                      height: 80,
                      child: InkImage(reference: selected.imageUrl),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      selected.title.isEmpty ? '海报来源：自定义 API' : selected.title,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PosterItem {
  final Map<String, dynamic> entry;
  final String title;
  List<PosterResult> results = [];
  PosterResult? selected;
  String? error;

  _PosterItem({required this.entry, required this.title});
}
