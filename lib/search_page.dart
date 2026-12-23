import 'package:flutter/material.dart';

import 'entry_detail.dart';
import 'filereadf.dart';
import 'widgets/tag_icon_picker.dart';
import 'widgets/ink_image.dart';

class SearchPage extends StatefulWidget {
  final List<Map<String, dynamic>> entries;
  final List<Map<String, dynamic>> tags;
  final List<Map<String, dynamic>> activities;
  final List<Map<String, dynamic>> templates;

  const SearchPage({
    super.key,
    required this.entries,
    required this.tags,
    required this.activities,
    this.templates = const [],
  });

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  String? _selectedTagId;
  String? _selectedActivityId;
  DateTime? _fromDate;
  DateTime? _toDate;
  late List<Map<String, dynamic>> _entries;

  @override
  void initState() {
    super.initState();
    _entries = [...widget.entries]..sort(_compareTime);
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  int _compareTime(Map<String, dynamic> left, Map<String, dynamic> right) {
    final a = tryParseFlexible(left['time']?.toString());
    final b = tryParseFlexible(right['time']?.toString());
    if (a == null && b == null) return 0;
    if (a == null) return 1;
    if (b == null) return -1;
    return b.compareTo(a);
  }

  Set<String> _ids(dynamic value) =>
      value is List ? value.map((item) => item.toString()).toSet() : {};

  bool _matches(Map<String, dynamic> entry) {
    final query = _controller.text.trim().toLowerCase();
    final entryTime = tryParseFlexible(entry['time']?.toString());
    if (_fromDate != null &&
        (entryTime == null || entryTime.isBefore(_dateOnly(_fromDate!)))) {
      return false;
    }
    if (_toDate != null &&
        (entryTime == null ||
            !entryTime.isBefore(
              _dateOnly(_toDate!).add(const Duration(days: 1)),
            ))) {
      return false;
    }
    if (query.isNotEmpty) {
      final fields = <String>[
        entry['title']?.toString() ?? '',
        entry['detail']?.toString() ?? '',
        entry['details']?.toString() ?? '',
        entry['place']?.toString() ?? '',
        entry['time']?.toString() ?? '',
        formatIsoForDisplay(entry['time']?.toString() ?? ''),
        ...((entry['customFields'] is Map)
            ? (entry['customFields'] as Map).entries.expand(
                (field) => [field.key, ..._searchableValues(field.value)],
              )
            : <String>[]),
        ..._relatedNames(entry['labelIds'], widget.tags),
        ..._relatedNames(entry['activityIds'], widget.activities),
        ..._templateFieldNames(entry['templateId']?.toString()),
      ];
      if (!fields.any((field) => field.toLowerCase().contains(query))) {
        return false;
      }
    }
    if (_selectedTagId != null &&
        !_ids(entry['labelIds']).contains(_selectedTagId)) {
      return false;
    }
    if (_selectedActivityId != null &&
        !_ids(entry['activityIds']).contains(_selectedActivityId)) {
      return false;
    }
    return true;
  }

  DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  List<String> _searchableValues(Object? value) {
    if (value is Map) {
      return value.entries
          .expand(
            (entry) => [
              entry.key.toString(),
              ..._searchableValues(entry.value),
            ],
          )
          .toList();
    }
    if (value is Iterable) {
      return value.expand(_searchableValues).toList();
    }
    return value == null ? const [] : [value.toString()];
  }

  List<String> _relatedNames(
    Object? rawIds,
    List<Map<String, dynamic>> source,
  ) {
    if (rawIds is! List) return const [];
    final ids = rawIds.map((id) => id.toString()).toSet();
    return source
        .where((item) => ids.contains(item['id']?.toString()))
        .map((item) => item['name']?.toString() ?? '')
        .where((name) => name.isNotEmpty)
        .toList();
  }

  List<String> _templateFieldNames(String? templateId) {
    if (templateId == null) return const [];
    final template = widget.templates.where(
      (item) => item['id']?.toString() == templateId,
    );
    if (template.isEmpty || template.first['fields'] is! List) {
      return const [];
    }
    return [
      template.first['name']?.toString() ?? '',
      ...(template.first['fields'] as List)
          .whereType<Map>()
          .map((field) => field['label']?.toString() ?? '')
          .where((label) => label.isNotEmpty),
    ];
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final from = await showDatePicker(
      context: context,
      initialDate: _fromDate ?? _toDate ?? now,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
      helpText: '选择开始日期',
    );
    if (from == null || !mounted) return;
    final to = await showDatePicker(
      context: context,
      initialDate: _toDate != null && !_toDate!.isBefore(from)
          ? _toDate!
          : from,
      firstDate: from,
      lastDate: DateTime(2200),
      helpText: '选择结束日期',
    );
    if (to == null) return;
    setState(() {
      _fromDate = _dateOnly(from);
      _toDate = _dateOnly(to);
    });
  }

  String _formatDate(DateTime? date) {
    if (date == null) return '';
    return '${date.year}年${date.month}月${date.day}日';
  }

  Future<void> _openEntry(Map<String, dynamic> entry) async {
    final index = _entries.indexWhere(
      (item) => item['id']?.toString() == entry['id']?.toString(),
    );
    if (index < 0) return;
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EntryDetailPage(entry: entry, entryIndex: index),
      ),
    );
    if (changed == true && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final results = _entries.where(_matches).toList();
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('搜索记录')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '快速查找',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  _controller.text.isEmpty
                      ? '全部 ${results.length} 条'
                      : '${results.length} 条结果',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: SearchBar(
              controller: _controller,
              focusNode: _focusNode,
              hintText: '标题、正文、日期、标签或模板字段',
              leading: const Icon(Icons.search),
              elevation: const WidgetStatePropertyAll(0),
              backgroundColor: WidgetStatePropertyAll(
                scheme.surfaceContainerHighest.withValues(alpha: 0.55),
              ),
              shape: const WidgetStatePropertyAll(
                RoundedRectangleBorder(
                  borderRadius: BorderRadius.all(Radius.circular(14)),
                ),
              ),
              trailing: [
                if (_controller.text.isNotEmpty)
                  IconButton(
                    tooltip: '清除搜索',
                    onPressed: _controller.clear,
                    icon: const Icon(Icons.close),
                  ),
              ],
            ),
          ),
          if (widget.tags.isNotEmpty)
            _FilterRow(
              label: '标签',
              selectedId: _selectedTagId,
              options: widget.tags,
              iconForOption: (tag) {
                final raw = tag['icon'];
                final codePoint = raw is int
                    ? raw
                    : int.tryParse(raw?.toString() ?? '') ??
                          Icons.folder_outlined.codePoint;
                return tagIconFromCodePoint(codePoint);
              },
              onSelected: (id) => setState(() => _selectedTagId = id),
            ),
          if (widget.activities.isNotEmpty)
            _FilterRow(
              label: '活动',
              selectedId: _selectedActivityId,
              options: widget.activities,
              onSelected: (id) => setState(() => _selectedActivityId = id),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
            child: Row(
              children: [
                ActionChip(
                  avatar: const Icon(Icons.date_range_outlined, size: 18),
                  label: Text(
                    _fromDate == null
                        ? '按日期筛选'
                        : '${_formatDate(_fromDate)} — ${_formatDate(_toDate)}',
                  ),
                  onPressed: _pickDateRange,
                ),
                if (_fromDate != null || _toDate != null)
                  IconButton(
                    tooltip: '清除日期筛选',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() {
                      _fromDate = null;
                      _toDate = null;
                    }),
                    icon: const Icon(Icons.close),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 5, 20, 5),
            child: Text(
              '${results.length} 条记录',
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
          Expanded(
            child: results.isEmpty
                ? Center(
                    child: Text(
                      _controller.text.isEmpty ? '还没有记录' : '没有找到匹配内容',
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: results.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final entry = results[index];
                      final images = entry['images'] is List
                          ? (entry['images'] as List)
                                .map((image) => image.toString())
                                .toList()
                          : <String>[];
                      final detail =
                          entry['detail']?.toString() ??
                          entry['details']?.toString() ??
                          '';
                      final matchingLabels = widget.tags
                          .where(
                            (tag) => _ids(
                              entry['labelIds'],
                            ).contains(tag['id']?.toString()),
                          )
                          .map((tag) => tag['name']?.toString() ?? '')
                          .where((name) => name.isNotEmpty)
                          .toList();
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 6,
                        ),
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(
                            width: 48,
                            height: 68,
                            child: images.isEmpty
                                ? ColoredBox(
                                    color: scheme.surfaceContainerHighest,
                                    child: Icon(
                                      Icons.auto_stories_outlined,
                                      color: scheme.primary,
                                    ),
                                  )
                                : InkImage(reference: images.first),
                          ),
                        ),
                        title: Text(
                          entry['title']?.toString() ?? '(无标题)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                formatIsoForDisplay(
                                  entry['time']?.toString() ?? '',
                                ),
                                maxLines: 1,
                              ),
                              if (detail.isNotEmpty)
                                Text(
                                  detail,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              if (matchingLabels.isNotEmpty)
                                Text(
                                  matchingLabels.join(' · '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right, size: 20),
                        onTap: () => _openEntry(entry),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _FilterRow extends StatelessWidget {
  final String label;
  final String? selectedId;
  final List<Map<String, dynamic>> options;
  final IconData Function(Map<String, dynamic>)? iconForOption;
  final ValueChanged<String?> onSelected;

  const _FilterRow({
    required this.label,
    required this.selectedId,
    required this.options,
    this.iconForOption,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(label, style: Theme.of(context).textTheme.labelMedium),
          ),
          FilterChip(
            label: const Text('全部'),
            selected: selectedId == null,
            onSelected: (_) => onSelected(null),
          ),
          const SizedBox(width: 6),
          ...options.map((option) {
            final id = option['id']?.toString() ?? '';
            return Padding(
              padding: const EdgeInsets.only(right: 6),
              child: FilterChip(
                avatar: Icon(
                  iconForOption?.call(option) ?? Icons.event_note_outlined,
                  size: 16,
                ),
                label: Text(option['name']?.toString() ?? '未命名'),
                selected: selectedId == id,
                onSelected: (_) => onSelected(id),
              ),
            );
          }),
        ],
      ),
    );
  }
}
