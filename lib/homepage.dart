import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';

import 'entry_detail.dart';
import 'contect.dart';
import 'filereadf.dart';
import 'models/built_in_templates.dart';
import 'newink.dart';
import 'poster_batch_page.dart';
import 'poster_api_settings_page.dart';
import 'search_page.dart';
import 'services/backup_service.dart';
import 'services/image_storage.dart';
import 'services/poster_api_service.dart';
import 'services/theme_manager.dart';
import 'template_manager_page.dart';
import 'utils/id_utils.dart';
import 'widgets/ink_image.dart';
import 'widgets/activity_editor_dialog.dart';
import 'widgets/tag_icon_picker.dart';

class HomePage extends StatefulWidget {
  final Map<String, dynamic>? initialData;

  const HomePage({super.key, this.initialData});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _selectedSection = 0;
  String? _selectedTagId;
  String? _selectedActivityId;
  bool _inBatchMode = false;
  final Set<String> _batchSelected = <String>{};
  List<Map<String, dynamic>> _tags = [];
  List<Map<String, dynamic>> _activities = [];
  List<Map<String, dynamic>> _entries = [];
  List<Map<String, dynamic>> _templates = [];

  @override
  void initState() {
    super.initState();
    if (widget.initialData == null) {
      _reloadData();
    } else {
      _applyData(widget.initialData!);
    }
  }

  List<Map<String, dynamic>> _mapList(Object? value) {
    if (value is! List) return [];
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  void _applyData(Map<String, dynamic> data) {
    _tags = _mapList(data['tags']);
    _activities = _mapList(data['activities']);
    _entries = _mapList(data['entries']);
    _templates = _mapList(data['templates']);
    if (!_tags.any((tag) => tag['id']?.toString() == _selectedTagId)) {
      _selectedTagId = _tags
          .firstWhere(
            (tag) =>
                tag['parentId'] == null ||
                !_tags.any(
                  (parent) =>
                      parent['id']?.toString() == tag['parentId']?.toString(),
                ),
            orElse: () => _tags.isEmpty ? <String, dynamic>{} : _tags.first,
          )['id']
          ?.toString();
    }
    if (!_activities.any(
      (activity) => activity['id']?.toString() == _selectedActivityId,
    )) {
      _selectedActivityId = null;
    }
  }

  Future<void> _reloadData() async {
    try {
      final data = await fileread();
      if (!mounted) return;
      setState(() {
        _applyData(data);
        _inBatchMode = false;
        _batchSelected.clear();
      });
    } catch (error) {
      debugPrint('读取 Ink 数据失败: $error');
      if (mounted) _showMessage('读取数据失败，原文件未被覆盖。');
    }
  }

  Future<void> _saveCollections() async {
    final data = await fileread();
    data['tags'] = _tags;
    data['activities'] = _activities;
    data['entries'] = _entries;
    data['templates'] = _templates;
    await writeToFile(data);
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openPosterApiSettings() async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const PosterApiSettingsPage()),
    );
  }

  void _showAboutDialog() {
    showAuthorInfoDialog(context);
  }

  @override
  Widget build(BuildContext context) {
    final sections = ['Ink·标签', 'Ink·活动', 'Ink·时间线'];
    final title = sections[_selectedSection];
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            tooltip: '搜索记录',
            onPressed: _openSearch,
            icon: const Icon(Icons.search),
          ),
          PopupMenuButton<String>(
            tooltip: '更多',
            onSelected: (value) {
              if (value == 'templates') _openTemplateManager();
              if (value == 'backup') _showBackupMenu();
              if (value == 'palette') _showThemePicker();
              if (value == 'posters') _openPosterApiSettings();
              if (value == 'batch-posters') _runBatchPosterImport();
              if (value == 'about') _showAboutDialog();
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'templates',
                child: Row(
                  children: [
                    Icon(Icons.dashboard_customize_outlined),
                    SizedBox(width: 12),
                    Text('条目模板'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'backup',
                child: Row(
                  children: [
                    Icon(Icons.inventory_2_outlined),
                    SizedBox(width: 12),
                    Text('备份与恢复'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'palette',
                child: Row(
                  children: [
                    Icon(Icons.palette_outlined),
                    SizedBox(width: 12),
                    Text('主题配色'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'posters',
                child: Row(
                  children: [
                    Icon(Icons.movie_filter_outlined),
                    SizedBox(width: 12),
                    Text('海报 API 设置'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'batch-posters',
                child: Row(
                  children: [
                    Icon(Icons.auto_awesome_motion_outlined),
                    SizedBox(width: 12),
                    Text('批量匹配海报'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'about',
                child: Row(
                  children: [
                    Icon(Icons.info_outline),
                    SizedBox(width: 12),
                    Text('关于'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: IndexedStack(
        index: _selectedSection,
        children: [
          _buildTagsSection(),
          _buildActivitiesSection(),
          _buildTimelineSection(),
        ],
      ),
      floatingActionButton: GestureDetector(
        onLongPress: () {
          if (_selectedSection == 0 && !_inBatchMode) {
            _showTagEditor();
          }
        },
        child: FloatingActionButton.extended(
          heroTag: 'home-create',
          onPressed: _inBatchMode
              ? _showBatchActions
              : _selectedSection == 1 && _selectedActivityId == null
              ? _showActivityEditor
              : _addEntry,
          backgroundColor: _inBatchMode
              ? Theme.of(context).colorScheme.error
              : null,
          foregroundColor: _inBatchMode
              ? Theme.of(context).colorScheme.onError
              : null,
          icon: Icon(
            _inBatchMode
                ? Icons.delete_outline
                : _selectedSection == 1 && _selectedActivityId == null
                ? Icons.event_available_outlined
                : Icons.add,
          ),
          label: Text(
            _inBatchMode
                ? '操作 ${_batchSelected.length}'
                : _selectedSection == 1 && _selectedActivityId == null
                ? '新建活动'
                : '记录一条',
          ),
        ),
      ),
      bottomNavigationBar: _inBatchMode
          ? _buildBatchBar()
          : NavigationBar(
              selectedIndex: _selectedSection,
              onDestinationSelected: (index) {
                setState(() {
                  _selectedSection = index;
                  _batchSelected.clear();
                });
              },
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.local_library_outlined),
                  selectedIcon: Icon(Icons.local_library),
                  label: '标签',
                ),
                NavigationDestination(
                  icon: Icon(Icons.event_note_outlined),
                  selectedIcon: Icon(Icons.event_note),
                  label: '活动',
                ),
                NavigationDestination(
                  icon: Icon(Icons.view_timeline_outlined),
                  selectedIcon: Icon(Icons.view_timeline),
                  label: '时间线',
                ),
              ],
            ),
    );
  }

  Widget _buildBatchBar() => SafeArea(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Row(
        children: [
          IconButton(
            tooltip: '取消选择',
            onPressed: () => setState(() {
              _inBatchMode = false;
              _batchSelected.clear();
            }),
            icon: const Icon(Icons.close),
          ),
          Expanded(child: Text('已选 ${_batchSelected.length} 条')),
          PopupMenuButton<String>(
            tooltip: '批量操作',
            enabled: _batchSelected.isNotEmpty,
            onSelected: (action) {
              if (action == 'template') _applyTemplateToSelection();
              if (action == 'tag') _addSelectionToTag();
              if (action == 'untag') _removeSelectionFromCurrentTag();
              if (action == 'delete') _deleteSelectedEntries();
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'template', child: Text('应用模板')),
              const PopupMenuItem(value: 'tag', child: Text('添加到标签')),
              if (_selectedSection == 0 && _selectedTagId != null)
                const PopupMenuItem(value: 'untag', child: Text('从当前标签移除')),
              PopupMenuItem(
                value: 'delete',
                child: Text(
                  '删除记录',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ],
            icon: const Icon(Icons.more_horiz),
          ),
          const SizedBox(width: 4),
          if (_selectedSection == 0 && _selectedTagId != null)
            IconButton(
              tooltip: '从当前标签移除',
              onPressed: _batchSelected.isEmpty
                  ? null
                  : _removeSelectionFromCurrentTag,
              icon: const Icon(Icons.label_off_outlined),
            ),
          IconButton(
            tooltip: '删除记录',
            onPressed: _batchSelected.isEmpty ? null : _deleteSelectedEntries,
            icon: Icon(
              Icons.delete_outline,
              color: Theme.of(context).colorScheme.error,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _buildTagsSection() {
    if (_tags.isEmpty) {
      return _emptyState(
        icon: Icons.local_library_outlined,
        title: '从一个标签开始',
        description: '长按右下角按钮创建标签，例如电影、阅读或散步。',
        actionLabel: '创建第一个标签',
        onAction: _showTagEditor,
      );
    }

    final selectedTag = _tags.firstWhere(
      (tag) => tag['id']?.toString() == _selectedTagId,
      orElse: () => _tags.first,
    );
    final rootTag = _rootTagFor(selectedTag);
    final selectedPath = _tagPath(selectedTag);
    final rootTags = _tags
        .where(
          (tag) =>
              tag['parentId'] == null ||
              !_tags.any(
                (parent) =>
                    parent['id']?.toString() == tag['parentId']?.toString(),
              ),
        )
        .toList();
    final items = _entriesForTag(_selectedTagId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 12, 0),
          child: Row(
            children: [
              const Spacer(),
              Text(
                '${items.length} 条',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              IconButton(
                tooltip: '管理标签',
                visualDensity: VisualDensity.compact,
                onPressed: _showManageTags,
                icon: const Icon(Icons.tune),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 46,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
            scrollDirection: Axis.horizontal,
            itemCount: rootTags.length,
            separatorBuilder: (_, _) => const SizedBox(width: 7),
            itemBuilder: (context, index) {
              final tag = rootTags[index];
              final id = tag['id']?.toString() ?? '';
              final isSelected = id == rootTag['id']?.toString();
              return ChoiceChip(
                avatar: Icon(_tagIcon(tag), size: 18),
                label: Text(tag['name']?.toString() ?? '未命名标签'),
                selected: isSelected,
                onSelected: (_) => setState(() => _selectedTagId = id),
                visualDensity: VisualDensity.compact,
              );
            },
          ),
        ),
        if (_childTags(rootTag['id']?.toString()).isNotEmpty)
          _buildHomeChildTagRows(rootTag, selectedPath),
        Expanded(
          child: items.isEmpty
              ? _emptyState(
                  icon: Icons.auto_stories_outlined,
                  title: '这里还没有记录',
                  description: '把值得记住的内容收进这个标签。',
                  actionLabel: '添加记录',
                  onAction: _addEntry,
                )
              : _buildEntryList(items),
        ),
      ],
    );
  }

  Widget _buildActivitiesSection() {
    final selectedActivity = _activities.where(
      (activity) => activity['id']?.toString() == _selectedActivityId,
    );
    if (selectedActivity.isNotEmpty) {
      return _buildActivityDetail(selectedActivity.first);
    }
    if (_activities.isEmpty) {
      return _emptyState(
        icon: Icons.event_note_outlined,
        title: '把一段经历聚在一起',
        description: '创建一个主题活动，再把电影、散步、音乐等记录关联进来。',
        actionLabel: '新建主题活动',
        onAction: _showActivityEditor,
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
      itemCount: _activities.length,
      separatorBuilder: (_, _) => const Divider(height: 1, indent: 66),
      itemBuilder: (context, index) {
        final activity = _activities[index];
        final id = activity['id']?.toString() ?? '';
        final count = _entriesForActivity(id).length;
        final cover = activity['coverImage']?.toString();
        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _selectedActivityId = id),
          onLongPress: () => _showActivityActions(activity),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: SizedBox(
                    width: 52,
                    height: 66,
                    child: cover != null && cover.isNotEmpty
                        ? InkImage(reference: cover)
                        : ColoredBox(
                            color: Theme.of(
                              context,
                            ).colorScheme.primaryContainer,
                            child: Icon(
                              Icons.auto_awesome_outlined,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        activity['name']?.toString() ?? '未命名活动',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      if ((activity['description']?.toString() ?? '')
                          .isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          activity['description'].toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        '$count 条记录',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_right,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildActivityDetail(Map<String, dynamic> activity) {
    final id = activity['id']?.toString() ?? '';
    final items = _entriesForActivity(id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Row(
            children: [
              IconButton(
                tooltip: '返回活动列表',
                onPressed: () => setState(() => _selectedActivityId = null),
                icon: const Icon(Icons.arrow_back),
              ),
              const Spacer(),
              PopupMenuButton<String>(
                onSelected: (action) {
                  if (action == 'edit') _showActivityEditor(activity: activity);
                  if (action == 'delete') _deleteActivity(activity);
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'edit', child: Text('编辑活动')),
                  PopupMenuItem(value: 'delete', child: Text('删除活动')),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text(
            activity['name']?.toString() ?? '未命名活动',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        if ((activity['description']?.toString() ?? '').isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Text(
              activity['description'].toString(),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Text(
            '${items.length} 条相关记录',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? _emptyState(
                  icon: Icons.edit_note,
                  title: '活动还没有记录',
                  description: '添加一条记录，并可同时归档到一个或多个标签。',
                  actionLabel: '添加活动记录',
                  onAction: _addEntry,
                )
              : _buildEntryList(items),
        ),
      ],
    );
  }

  Widget _buildTimelineSection() {
    final sorted = [..._entries]..sort(_compareEntryTime);
    if (sorted.isEmpty) {
      return _emptyState(
        icon: Icons.view_timeline_outlined,
        title: '时间线还很安静',
        description: '新增一条记录，它也可以同时归档到多个标签或主题活动。',
        actionLabel: '记录一条',
        onAction: _addEntry,
      );
    }
    return _buildEntryList(sorted);
  }

  Widget _buildEntryList(List<Map<String, dynamic>> items) => ListView.builder(
    padding: const EdgeInsets.fromLTRB(12, 2, 12, 104),
    itemCount: items.length,
    itemBuilder: (context, displayIndex) {
      final entry = items[displayIndex];
      final id = entry['id']?.toString() ?? '';
      final originalIndex = _entries.indexWhere(
        (candidate) => candidate['id']?.toString() == id,
      );
      final labelNames = _relatedNames(entry['labelIds'], _tags);
      final activityNames = _relatedNames(entry['activityIds'], _activities);
      final selected = _batchSelected.contains(id);
      final images = entry['images'] is List
          ? (entry['images'] as List).map((image) => image.toString()).toList()
          : <String>[];
      final detail =
          entry['detail']?.toString() ?? entry['details']?.toString() ?? '';
      final scheme = Theme.of(context).colorScheme;
      final tile = Material(
        color: selected ? scheme.primaryContainer : scheme.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            if (_inBatchMode) {
              _toggleBatchSelection(id);
            } else if (originalIndex >= 0) {
              _openEntry(entry, originalIndex);
            }
          },
          onLongPress: () {
            if (!_inBatchMode) {
              setState(() {
                _inBatchMode = true;
                _batchSelected.add(id);
              });
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            child: Row(
              children: [
                if (_inBatchMode)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Checkbox(
                      value: selected,
                      onChanged: (_) => _toggleBatchSelection(id),
                    ),
                  )
                else
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      width: 52,
                      height: 72,
                      child: images.isEmpty
                          ? ColoredBox(
                              color: scheme.surfaceContainerHighest,
                              child: Icon(
                                Icons.auto_stories_outlined,
                                color: scheme.primary,
                                size: 22,
                              ),
                            )
                          : InkImage(reference: images.first),
                    ),
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry['title']?.toString() ?? '(无标题)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        [
                          formatIsoForDisplay(entry['time']?.toString() ?? ''),
                          entry['place']?.toString() ?? '',
                        ].where((value) => value.isNotEmpty).join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      if (detail.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Text(
                          detail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                      if (labelNames.isNotEmpty ||
                          activityNames.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 5,
                          runSpacing: 3,
                          children: [
                            ...labelNames.map(
                              (name) => _smallTag(name, Icons.sell_outlined),
                            ),
                            ...activityNames.map(
                              (name) =>
                                  _smallTag(name, Icons.event_note_outlined),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                if (!_inBatchMode) ...[
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ],
            ),
          ),
        ),
      );
      if (_inBatchMode) {
        return Padding(padding: const EdgeInsets.only(bottom: 5), child: tile);
      }
      return Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Slidable(
          key: ValueKey(id),
          startActionPane: ActionPane(
            motion: const DrawerMotion(),
            extentRatio: _selectedSection == 0 ? 0.64 : 0.42,
            children: [
              SlidableAction(
                onPressed: (_) {
                  if (originalIndex >= 0) _editEntry(entry);
                },
                backgroundColor: scheme.primary,
                foregroundColor: scheme.onPrimary,
                icon: Icons.edit_outlined,
                label: '编辑',
                borderRadius: BorderRadius.circular(12),
              ),
              if (_selectedSection == 0 && _selectedTagId != null)
                SlidableAction(
                  onPressed: (_) => _removeEntryFromCurrentTag(entry),
                  backgroundColor: scheme.secondary,
                  foregroundColor: scheme.onSecondary,
                  icon: Icons.label_off_outlined,
                  label: '移出标签',
                  borderRadius: BorderRadius.circular(12),
                ),
              SlidableAction(
                onPressed: (_) => _deleteEntry(entry),
                backgroundColor: scheme.error,
                foregroundColor: scheme.onError,
                icon: Icons.delete_outline,
                label: '删除',
                borderRadius: BorderRadius.circular(12),
              ),
            ],
          ),
          child: tile,
        ),
      );
    },
  );

  Widget _smallTag(String label, IconData icon) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.secondaryContainer,
      borderRadius: BorderRadius.circular(7),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12),
        const SizedBox(width: 3),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 105),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ),
      ],
    ),
  );

  Widget _emptyState({
    required IconData icon,
    required String title,
    required String description,
    required String actionLabel,
    required VoidCallback onAction,
  }) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 50, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              description,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.add),
              label: Text(actionLabel),
            ),
          ],
        ),
      ),
    ),
  );

  List<_TagOption> _flattenTags() {
    final result = <_TagOption>[];
    final visited = <String>{};
    void addChildren(String? parentId, int depth) {
      for (final tag in _tags) {
        final id = tag['id']?.toString() ?? '';
        if (visited.contains(id)) continue;
        if (tag['parentId']?.toString() != parentId) continue;
        visited.add(id);
        result.add(
          _TagOption(
            id: id,
            name: tag['name']?.toString() ?? '未命名标签',
            depth: depth,
          ),
        );
        addChildren(id, depth + 1);
      }
    }

    addChildren(null, 0);
    for (final tag in _tags) {
      final id = tag['id']?.toString() ?? '';
      if (visited.contains(id)) continue;
      visited.add(id);
      result.add(
        _TagOption(id: id, name: tag['name']?.toString() ?? '未命名标签', depth: 0),
      );
      addChildren(id, 1);
    }
    return result;
  }

  IconData _tagIcon(Map<String, dynamic> tag) {
    final icon = tag['icon'];
    final codePoint = icon is int
        ? icon
        : int.tryParse(icon?.toString() ?? '') ??
              Icons.folder_outlined.codePoint;
    return tagIconFromCodePoint(codePoint);
  }

  Map<String, dynamic> _rootTagFor(Map<String, dynamic> tag) {
    var current = tag;
    final visited = <String>{};
    while (current['parentId'] != null) {
      final id = current['id']?.toString() ?? '';
      if (!visited.add(id)) break;
      final parentId = current['parentId'].toString();
      final parent = _tags.where(
        (candidate) => candidate['id']?.toString() == parentId,
      );
      if (parent.isEmpty) break;
      current = parent.first;
    }
    return current;
  }

  Set<String> _tagPath(Map<String, dynamic> tag) {
    final result = <String>{};
    var current = tag;
    while (true) {
      final id = current['id']?.toString() ?? '';
      if (id.isEmpty || !result.add(id)) break;
      final parentId = current['parentId']?.toString();
      if (parentId == null) break;
      final parent = _tags.where(
        (candidate) => candidate['id']?.toString() == parentId,
      );
      if (parent.isEmpty) break;
      current = parent.first;
    }
    return result;
  }

  List<Map<String, dynamic>> _childTags(String? parentId) =>
      _tags.where((tag) => tag['parentId']?.toString() == parentId).toList();

  Widget _buildHomeChildTagRows(
    Map<String, dynamic> parent,
    Set<String> selectedPath, {
    int depth = 0,
  }) {
    final parentId = parent['id']?.toString() ?? '';
    final children = _childTags(parentId);
    if (children.isEmpty) return const SizedBox.shrink();
    final selectedChild = children.where(
      (child) => selectedPath.contains(child['id']?.toString()),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 42,
          child: ListView.separated(
            padding: EdgeInsets.only(left: 22 + depth * 16, right: 16),
            scrollDirection: Axis.horizontal,
            itemCount: children.length,
            separatorBuilder: (_, _) => const SizedBox(width: 7),
            itemBuilder: (context, index) {
              final child = children[index];
              final id = child['id']?.toString() ?? '';
              return ChoiceChip(
                avatar: Icon(_tagIcon(child), size: 16),
                label: Text(child['name']?.toString() ?? '未命名标签'),
                selected: selectedPath.contains(id),
                onSelected: (_) => setState(() => _selectedTagId = id),
                visualDensity: VisualDensity.compact,
              );
            },
          ),
        ),
        if (selectedChild.isNotEmpty)
          _buildHomeChildTagRows(
            selectedChild.first,
            selectedPath,
            depth: depth + 1,
          ),
      ],
    );
  }

  List<Map<String, dynamic>> _entriesForTag(String? tagId) {
    if (tagId == null) return [];
    final entries = _entries.where((entry) {
      final ids = entry['labelIds'];
      if (ids is List) return ids.map((id) => id.toString()).contains(tagId);
      return false;
    }).toList();
    entries.sort(_compareEntryTime);
    return entries;
  }

  List<Map<String, dynamic>> _entriesForActivity(String activityId) {
    final entries = _entries.where((entry) {
      final ids = entry['activityIds'];
      return ids is List && ids.map((id) => id.toString()).contains(activityId);
    }).toList();
    entries.sort(_compareEntryTime);
    return entries;
  }

  int _compareEntryTime(Map<String, dynamic> left, Map<String, dynamic> right) {
    final leftTime = tryParseFlexible(left['time']?.toString());
    final rightTime = tryParseFlexible(right['time']?.toString());
    if (leftTime == null && rightTime == null) return 0;
    if (leftTime == null) return 1;
    if (rightTime == null) return -1;
    return rightTime.compareTo(leftTime);
  }

  List<String> _relatedNames(
    Object? rawIds,
    List<Map<String, dynamic>> source,
  ) {
    if (rawIds is! List) return [];
    final ids = rawIds.map((id) => id.toString()).toSet();
    return source
        .where((item) => ids.contains(item['id']?.toString()))
        .map((item) => item['name']?.toString() ?? '')
        .where((name) => name.isNotEmpty)
        .toList();
  }

  Future<void> _addEntry() async {
    final labelIds = _selectedSection == 0 && _selectedTagId != null
        ? <String>[_selectedTagId!]
        : <String>[];
    final activityIds = _selectedSection == 1 && _selectedActivityId != null
        ? <String>[_selectedActivityId!]
        : <String>[];
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => NewInkPage(
          initialLabelIds: labelIds,
          initialActivityIds: activityIds,
        ),
      ),
    );
    if (result == true) await _reloadData();
  }

  Future<void> _openEntry(Map<String, dynamic> entry, int index) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EntryDetailPage(entry: entry, entryIndex: index),
      ),
    );
    if (result == true) await _reloadData();
  }

  Future<void> _editEntry(Map<String, dynamic> entry) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => NewInkPage(existingEntry: entry)),
    );
    if (result == true) await _reloadData();
  }

  Future<void> _openSearch() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SearchPage(
          entries: _entries,
          tags: _tags,
          activities: _activities,
          templates: _templates,
        ),
      ),
    );
    if (changed == true) await _reloadData();
  }

  Future<void> _runBatchPosterImport() async {
    try {
      final data = await fileread();
      if (!mounted) return;
      var config = _readPosterApiConfig(data);
      if (config == null) {
        final configured = await Navigator.push<bool>(
          context,
          MaterialPageRoute(builder: (_) => const PosterApiSettingsPage()),
        );
        if (configured != true || !mounted) return;
        config = _readPosterApiConfig(await fileread());
      }
      if (config == null) {
        _showMessage('请先设置海报 API');
        return;
      }
      final posterConfig = config;
      final movieTagIds = _tags
          .where(
            (tag) => tag['templateId']?.toString() == builtinMovieTemplateId,
          )
          .map((tag) => tag['id']?.toString())
          .whereType<String>()
          .toSet();
      final candidates = _entries.where((entry) {
        final images = entry['images'];
        final hasImages = images is List && images.isNotEmpty;
        if (hasImages) return false;
        final fields = entry['customFields'];
        final hasTmdbId = fields is Map && fields['tmdb_id'] != null;
        final hasCustomPosterSource =
            fields is Map && fields['poster_source'] != null;
        final labelIds = (entry['labelIds'] as List? ?? [])
            .map((id) => id.toString())
            .toSet();
        return entry['templateId']?.toString() == builtinMovieTemplateId ||
            hasTmdbId ||
            hasCustomPosterSource ||
            labelIds.any(movieTagIds.contains);
      }).toList();
      if (candidates.isEmpty) {
        _showMessage('没有缺少海报的电影记录');
        return;
      }
      if (!mounted) return;
      final changed = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) =>
              PosterBatchPage(entries: candidates, config: posterConfig),
        ),
      );
      if (changed == true) await _reloadData();
    } catch (error) {
      debugPrint('批量查找电影海报失败: $error');
      _showMessage('批量查找电影海报失败');
    }
  }

  PosterApiConfig? _readPosterApiConfig(Map<String, dynamic> data) {
    final integrations = data['integrations'];
    final rawConfig = integrations is Map ? integrations['posterApi'] : null;
    if (rawConfig is! Map) return null;
    try {
      final config = PosterApiConfig.fromJson(
        Map<String, dynamic>.from(rawConfig),
      );
      return config.validationError == null ? config : null;
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  void _toggleBatchSelection(String id) {
    setState(() {
      if (_batchSelected.contains(id)) {
        _batchSelected.remove(id);
      } else {
        _batchSelected.add(id);
      }
      if (_batchSelected.isEmpty) _inBatchMode = false;
    });
  }

  Future<void> _showBatchActions() async {
    if (_batchSelected.isEmpty) return;
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.dashboard_customize_outlined),
              title: const Text('应用模板'),
              onTap: () => Navigator.pop(context, 'template'),
            ),
            ListTile(
              leading: const Icon(Icons.label_outline),
              title: const Text('添加到标签'),
              onTap: () => Navigator.pop(context, 'tag'),
            ),
            if (_selectedSection == 0 && _selectedTagId != null)
              ListTile(
                leading: const Icon(Icons.label_off_outlined),
                title: const Text('从当前标签移除'),
                subtitle: const Text('记录仍保留在时间线和其他关联中'),
                onTap: () => Navigator.pop(context, 'untag'),
              ),
            ListTile(
              leading: Icon(
                Icons.delete_outline,
                color: Theme.of(context).colorScheme.error,
              ),
              title: Text(
                '删除记录',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (action == 'template') await _applyTemplateToSelection();
    if (action == 'tag') await _addSelectionToTag();
    if (action == 'untag') await _removeSelectionFromCurrentTag();
    if (action == 'delete') await _deleteSelectedEntries();
  }

  Future<void> _applyTemplateToSelection() async {
    if (_batchSelected.isEmpty || _templates.isEmpty) return;
    final template = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('选择模板'),
        children: _templates
            .map(
              (item) => SimpleDialogOption(
                onPressed: () => Navigator.pop(context, item),
                child: Text(item['name']?.toString() ?? '未命名模板'),
              ),
            )
            .toList(),
      ),
    );
    if (template == null) return;
    final templateId = template['id']?.toString();
    if (templateId == null || templateId.isEmpty) return;
    final previousEntries = _entries
        .map((entry) => Map<String, dynamic>.from(entry))
        .toList();
    for (final entry in _entries) {
      if (_batchSelected.contains(entry['id']?.toString())) {
        entry['templateId'] = templateId;
      }
    }
    try {
      await _saveCollections();
      await _reloadData();
      _showMessage('已将模板应用到所选记录');
    } catch (error) {
      debugPrint('批量应用模板失败: $error');
      if (mounted) setState(() => _entries = previousEntries);
      _showMessage('应用模板失败，记录未更新');
    }
  }

  Future<void> _addSelectionToTag() async {
    if (_batchSelected.isEmpty || _tags.isEmpty) return;
    final selectedTag = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('添加到标签'),
        children: _flattenTags().map((option) {
          final tag = _tags.firstWhere(
            (item) => item['id']?.toString() == option.id,
          );
          return SimpleDialogOption(
            onPressed: () => Navigator.pop(context, tag),
            child: Text('${'　' * option.depth}${option.name}'),
          );
        }).toList(),
      ),
    );
    final tagId = selectedTag?['id']?.toString();
    if (tagId == null || tagId.isEmpty) return;
    final previousEntries = _entries
        .map((entry) => Map<String, dynamic>.from(entry))
        .toList();
    for (final entry in _entries) {
      if (!_batchSelected.contains(entry['id']?.toString())) continue;
      final labelIds = (entry['labelIds'] as List? ?? [])
          .map((id) => id.toString())
          .toSet();
      labelIds.add(tagId);
      entry['labelIds'] = labelIds.toList();
    }
    try {
      await _saveCollections();
      await _reloadData();
      _showMessage('已添加到“${selectedTag?['name'] ?? '标签'}”');
    } catch (error) {
      debugPrint('批量添加标签失败: $error');
      if (mounted) setState(() => _entries = previousEntries);
      _showMessage('添加标签失败，记录未更新');
    }
  }

  Future<void> _removeSelectionFromCurrentTag() async {
    final tagId = _selectedTagId;
    if (tagId == null || _batchSelected.isEmpty) return;
    final selectedCount = _batchSelected.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('从当前标签移除？'),
        content: Text(
          '将从“${_tags.firstWhere((tag) => tag['id']?.toString() == tagId)['name']}”移除 $selectedCount 条记录，不会删除记录本身。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('移除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final previousEntries = _entries
        .map((entry) => Map<String, dynamic>.from(entry))
        .toList();
    for (final entry in _entries) {
      if (!_batchSelected.contains(entry['id']?.toString())) continue;
      final labelIds = (entry['labelIds'] as List? ?? [])
          .map((id) => id.toString())
          .where((id) => id != tagId)
          .toList();
      entry['labelIds'] = labelIds;
    }
    try {
      await _saveCollections();
      await _reloadData();
      _showMessage('已从当前标签移除所选记录');
    } catch (error) {
      debugPrint('从标签移除记录失败: $error');
      if (mounted) setState(() => _entries = previousEntries);
      _showMessage('移除失败，记录未更新');
    }
  }

  Future<void> _deleteSelectedEntries() async {
    if (_batchSelected.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除所选记录？'),
        content: Text('将删除 ${_batchSelected.length} 条记录。此操作会保留其他标签和活动。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() {
      _entries.removeWhere(
        (entry) => _batchSelected.contains(entry['id']?.toString()),
      );
    });
    try {
      await _saveCollections();
      await _reloadData();
      _showMessage('已删除所选记录');
    } catch (error) {
      debugPrint('批量删除失败: $error');
      await _reloadData();
      _showMessage('删除失败，数据文件未成功更新');
    }
  }

  Future<void> _deleteEntry(Map<String, dynamic> entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除这条记录？'),
        content: Text('“${entry['title'] ?? '未命名记录'}”将从所有关联标签和活动中移除。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() {
      _entries.removeWhere(
        (item) => item['id']?.toString() == entry['id']?.toString(),
      );
    });
    try {
      await _saveCollections();
      _showMessage('已删除记录');
    } catch (error) {
      debugPrint('删除记录失败: $error');
      await _reloadData();
      _showMessage('删除失败，数据文件未成功更新');
    }
  }

  Future<void> _removeEntryFromCurrentTag(Map<String, dynamic> entry) async {
    final tagId = _selectedTagId;
    if (tagId == null) return;
    final originalIds = entry['labelIds'] is List
        ? List<dynamic>.from(entry['labelIds'] as List)
        : <dynamic>[];
    entry['labelIds'] = originalIds
        .where((id) => id.toString() != tagId)
        .toList();
    try {
      await _saveCollections();
      await _reloadData();
      _showMessage('已从当前标签移除，记录仍保留');
    } catch (error) {
      entry['labelIds'] = originalIds;
      debugPrint('从标签移除记录失败: $error');
      await _reloadData();
      _showMessage('移除失败，记录未更新');
    }
  }

  Future<void> _showTagEditor({
    Map<String, dynamic>? tag,
    String? initialParentId,
  }) async {
    final nameController = TextEditingController(
      text: tag?['name']?.toString() ?? '',
    );
    final editingId = tag?['id']?.toString();
    final excluded = _descendantIds(editingId);
    if (editingId != null) excluded.add(editingId);
    String? parentId = tag?['parentId']?.toString() ?? initialParentId;
    String? templateId = tag?['templateId']?.toString();
    final icon = tag?['icon'];
    var iconCodePoint = icon is int
        ? icon
        : int.tryParse(icon?.toString() ?? '') ??
              Icons.folder_outlined.codePoint;
    if (parentId != null && excluded.contains(parentId)) parentId = null;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(tag == null ? '新建标签' : '编辑标签'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: '标签名称',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    IconButton.filledTonal(
                      tooltip: '选择图标',
                      onPressed: () async {
                        final selected = await showTagIconPicker(
                          context,
                          selectedCodePoint: iconCodePoint,
                        );
                        if (selected != null) {
                          setDialogState(() => iconCodePoint = selected);
                        }
                      },
                      icon: Icon(tagIconFromCodePoint(iconCodePoint)),
                    ),
                    const SizedBox(width: 8),
                    const Text('选择图标'),
                  ],
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String?>(
                  initialValue: parentId,
                  decoration: const InputDecoration(labelText: '上级标签'),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('顶级标签'),
                    ),
                    ..._flattenTags()
                        .where((option) => !excluded.contains(option.id))
                        .map(
                          (option) => DropdownMenuItem<String?>(
                            value: option.id,
                            child: Text('${'　' * option.depth}${option.name}'),
                          ),
                        ),
                  ],
                  onChanged: (value) => setDialogState(() => parentId = value),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String?>(
                  initialValue: templateId,
                  decoration: const InputDecoration(labelText: '默认条目模板'),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('不使用模板'),
                    ),
                    ..._templates.map(
                      (template) => DropdownMenuItem<String?>(
                        value: template['id']?.toString(),
                        child: Text(template['name']?.toString() ?? '未命名模板'),
                      ),
                    ),
                  ],
                  onChanged: (value) =>
                      setDialogState(() => templateId = value),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                dialogContext,
                nameController.text.trim().isNotEmpty,
              ),
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && nameController.text.trim().isNotEmpty) {
      final name = nameController.text.trim();
      if (tag == null) {
        _tags.add({
          'id': createStableId('tag'),
          'name': name,
          'icon': iconCodePoint,
          'parentId': parentId,
          if (templateId != null) 'templateId': templateId,
        });
      } else {
        tag['name'] = name;
        tag['icon'] = iconCodePoint;
        tag['parentId'] = parentId;
        if (templateId == null) {
          tag.remove('templateId');
        } else {
          tag['templateId'] = templateId;
        }
      }
      try {
        await _saveCollections();
        await _reloadData();
        if (tag == null) {
          final created = _tags.last;
          setState(() => _selectedTagId = created['id']?.toString());
        }
      } catch (error) {
        debugPrint('保存标签失败: $error');
        await _reloadData();
        _showMessage('保存标签失败');
      }
    }
    nameController.dispose();
  }

  Set<String> _descendantIds(String? parentId) {
    final result = <String>{};
    if (parentId == null) return result;
    void visit(String id) {
      for (final child in _tags.where(
        (item) => item['parentId']?.toString() == id,
      )) {
        final childId = child['id']?.toString() ?? '';
        if (result.add(childId)) visit(childId);
      }
    }

    visit(parentId);
    return result;
  }

  Future<void> _showManageTags() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.72,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '管理标签',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _showTagEditor();
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('新增'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _tags.isEmpty
                    ? const Center(child: Text('还没有标签'))
                    : ReorderableListView.builder(
                        padding: const EdgeInsets.only(bottom: 16),
                        buildDefaultDragHandles: false,
                        itemCount: _flattenTags().length,
                        onReorder: (oldIndex, newIndex) {
                          _reorderTags(oldIndex, newIndex);
                        },
                        itemBuilder: (context, index) {
                          final option = _flattenTags()[index];
                          final tag = _tags.firstWhere(
                            (item) => item['id']?.toString() == option.id,
                          );
                          final count = _entriesForTag(option.id).length;
                          return ListTile(
                            key: ValueKey(option.id),
                            contentPadding: EdgeInsets.only(
                              left: 18.0 + option.depth * 20,
                              right: 14,
                            ),
                            leading: Icon(_tagIcon(tag)),
                            title: Text(option.name),
                            subtitle: Text('$count 条记录'),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ReorderableDragStartListener(
                                  index: index,
                                  child: const Padding(
                                    padding: EdgeInsets.all(8),
                                    child: Icon(Icons.drag_handle),
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  onSelected: (action) {
                                    Navigator.pop(sheetContext);
                                    if (action == 'child') {
                                      _showTagEditor(
                                        initialParentId: option.id,
                                      );
                                    } else if (action == 'edit') {
                                      _showTagEditor(tag: tag);
                                    } else if (action == 'delete') {
                                      _deleteTag(tag);
                                    }
                                  },
                                  itemBuilder: (context) => const [
                                    PopupMenuItem(
                                      value: 'child',
                                      child: Text('新增子标签'),
                                    ),
                                    PopupMenuItem(
                                      value: 'edit',
                                      child: Text('编辑标签'),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Text('删除标签'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _reorderTags(int oldIndex, int newIndex) async {
    final options = _flattenTags();
    if (oldIndex < 0 || oldIndex >= options.length) return;
    final moved = options[oldIndex];
    final reorderedOptions = [...options]..removeAt(oldIndex);
    final targetIndex = (newIndex > oldIndex ? newIndex - 1 : newIndex)
        .clamp(0, reorderedOptions.length)
        .toInt();
    final siblingIndex = targetIndex < reorderedOptions.length
        ? targetIndex
        : targetIndex - 1;
    if (siblingIndex < 0) return;
    final movedParent = _tags
        .firstWhere((tag) => tag['id']?.toString() == moved.id)['parentId']
        ?.toString();
    final siblingParent = _tags
        .firstWhere(
          (tag) => tag['id']?.toString() == reorderedOptions[siblingIndex].id,
        )['parentId']
        ?.toString();
    if (movedParent != siblingParent) {
      _showMessage('标签只能在同一级内排序');
      return;
    }

    reorderedOptions.insert(targetIndex, moved);
    final tagsById = {
      for (final tag in _tags) tag['id']?.toString() ?? '': tag,
    };
    final previous = _tags;
    setState(() {
      _tags = reorderedOptions.map((option) => tagsById[option.id]!).toList();
    });
    try {
      await _saveCollections();
    } catch (error) {
      debugPrint('调整标签顺序失败: $error');
      if (mounted) {
        setState(() => _tags = previous);
        _showMessage('排序保存失败');
      }
    }
  }

  Future<void> _deleteTag(Map<String, dynamic> tag) async {
    final id = tag['id']?.toString() ?? '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除标签？'),
        content: const Text('记录不会被删除；此标签下的子标签会移到上一级，记录会保留在其他关联标签和活动中。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除标签'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final parentId = tag['parentId']?.toString();
    for (final child in _tags.where(
      (item) => item['parentId']?.toString() == id,
    )) {
      child['parentId'] = parentId;
    }
    _tags.removeWhere((item) => item['id']?.toString() == id);
    for (final entry in _entries) {
      final ids = entry['labelIds'];
      if (ids is List) {
        entry['labelIds'] = ids
            .where((value) => value.toString() != id)
            .toList();
      }
    }
    try {
      await _saveCollections();
      await _reloadData();
    } catch (error) {
      debugPrint('删除标签失败: $error');
      await _reloadData();
      _showMessage('删除标签失败');
    }
  }

  Future<void> _showActivityEditor({Map<String, dynamic>? activity}) async {
    final result = await showActivityEditorDialog(context, activity: activity);
    if (result != null) {
      final now = DateTime.now().toUtc().toIso8601String();
      try {
        final coverImage = result.localCover != null
            ? await ImageStorage.savePickedImage(result.localCover!)
            : result.coverImage;
        if (activity == null) {
          final created = {
            'id': createStableId('activity'),
            'name': result.name,
            'description': result.description,
            if (coverImage != null) 'coverImage': coverImage,
            'createdAt': now,
            'updatedAt': now,
          };
          _activities.add(created);
          _selectedActivityId = created['id'] as String;
        } else {
          activity['name'] = result.name;
          activity['description'] = result.description;
          if (coverImage == null) {
            activity.remove('coverImage');
          } else {
            activity['coverImage'] = coverImage;
          }
          activity['updatedAt'] = now;
        }
      } catch (error) {
        debugPrint('保存活动封面失败: $error');
        _showMessage('保存封面失败，活动未更新');
        return;
      }
      try {
        await _saveCollections();
        await _reloadData();
        if (activity == null) {
          setState(
            () => _selectedActivityId = _activities.last['id']?.toString(),
          );
        }
      } catch (error) {
        debugPrint('保存活动失败: $error');
        await _reloadData();
        _showMessage('保存活动失败');
      }
    }
  }

  void _showActivityActions(Map<String, dynamic> activity) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('编辑活动'),
              onTap: () {
                Navigator.pop(sheetContext);
                _showActivityEditor(activity: activity);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('删除活动'),
              onTap: () {
                Navigator.pop(sheetContext);
                _deleteActivity(activity);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteActivity(Map<String, dynamic> activity) async {
    final id = activity['id']?.toString() ?? '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除主题活动？'),
        content: const Text('相关记录和标签不会删除，只会解除与此活动的关联。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除活动'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    _activities.removeWhere((item) => item['id']?.toString() == id);
    for (final entry in _entries) {
      final ids = entry['activityIds'];
      if (ids is List) {
        entry['activityIds'] = ids
            .where((value) => value.toString() != id)
            .toList();
      }
    }
    _selectedActivityId = null;
    try {
      await _saveCollections();
      await _reloadData();
    } catch (error) {
      debugPrint('删除活动失败: $error');
      await _reloadData();
      _showMessage('删除活动失败');
    }
  }

  Future<void> _showThemePicker() async {
    var hue = HSLColor.fromColor(ThemeManager.palette.value.primary).hue;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final customPalette = InkPalette.customFromHue(hue);
          return SafeArea(
            child: SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.76,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                children: [
                  Text('选择主题色', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 12),
                  ...ThemeManager.palettes.map((palette) {
                    final selected =
                        ThemeManager.palette.value.id == palette.id;
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: palette.background,
                        child: Icon(Icons.circle, color: palette.primary),
                      ),
                      title: Text(palette.name),
                      trailing: selected ? const Icon(Icons.check) : null,
                      onTap: () async {
                        Navigator.pop(sheetContext);
                        try {
                          await ThemeManager.setPalette(palette);
                        } catch (error) {
                          debugPrint('保存主题色失败: $error');
                          _showMessage('主题色保存失败');
                        }
                      },
                    );
                  }),
                  const Divider(),
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: customPalette.primary,
                        radius: 15,
                      ),
                      const SizedBox(width: 10),
                      const Expanded(child: Text('自定义色相')),
                      Text('${hue.round()}°'),
                    ],
                  ),
                  Slider(
                    value: hue.clamp(0.0, 359.0).toDouble(),
                    min: 0,
                    max: 359,
                    divisions: 359,
                    onChanged: (value) => setSheetState(() => hue = value),
                  ),
                  FilledButton.icon(
                    onPressed: () async {
                      Navigator.pop(sheetContext);
                      try {
                        await ThemeManager.setPalette(customPalette);
                      } catch (error) {
                        debugPrint('保存自定义主题色失败: $error');
                        _showMessage('主题色保存失败');
                      }
                    },
                    icon: const Icon(Icons.color_lens_outlined),
                    label: const Text('使用这组四色搭配'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showBackupMenu() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.file_upload_outlined),
              title: const Text('导出完整备份'),
              subtitle: const Text('记录、标签、活动、模板、本地图片和录音'),
              onTap: () => Navigator.pop(sheetContext, 'export'),
            ),
            ListTile(
              leading: const Icon(Icons.file_download_outlined),
              title: const Text('合并导入备份'),
              subtitle: const Text('预览后合并；已有记录不会被覆盖'),
              onTap: () => Navigator.pop(sheetContext, 'import'),
            ),
          ],
        ),
      ),
    );
    if (action == 'export') {
      try {
        final path = await BackupService.exportCurrent();
        if (!mounted) return;
        if (path != null) _showMessage('备份已导出');
      } catch (error) {
        debugPrint('导出备份失败: $error');
        _showMessage('导出备份失败：$error');
      }
    } else if (action == 'import') {
      await _importBackup();
    }
  }

  Future<void> _importBackup() async {
    try {
      final preview = await BackupService.chooseImport();
      if (preview == null) return;
      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('合并导入备份？'),
          content: Text(
            '新增 ${preview.newEntryCount} 条记录、'
            '${preview.newTagCount} 个标签、'
            '${preview.newActivityCount} 个活动、'
            '${preview.newTemplateCount} 个模板。\n'
            '重复记录 ${preview.duplicateEntryCount} 条，将保留当前版本，不覆盖。\n'
            '备份中缺失的本地图片：${preview.bundle.missingImageCount} 张；'
            '本地录音：${preview.bundle.missingAudioCount} 段。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('合并导入'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      final result = await BackupService.applyImport(preview);
      if (!mounted) return;
      await _reloadData();
      _showMessage(
        '已导入 ${result.importedEntryCount} 条记录'
        '${result.missingImageCount == 0 ? '' : '，${result.missingImageCount} 张图片缺失'}'
        '${result.missingAudioCount == 0 ? '' : '，${result.missingAudioCount} 段录音缺失'}',
      );
    } catch (error) {
      debugPrint('导入备份失败: $error');
      _showMessage('备份无效或导入失败，现有数据未覆盖');
    }
  }

  Future<void> _openTemplateManager() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => TemplateManagerPage(templates: _templates),
      ),
    );
    if (result == true) await _reloadData();
  }
}

class _TagOption {
  final String id;
  final String name;
  final int depth;

  const _TagOption({required this.id, required this.name, required this.depth});
}
