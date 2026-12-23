import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';

import 'filereadf.dart';
import 'models/activity.dart';
import 'models/built_in_templates.dart';
import 'models/entry_template.dart';
import 'models/tag.dart';
import 'services/audio_storage.dart';
import 'services/image_storage.dart';
import 'services/poster_api_service.dart';
import 'services/storage.dart';
import 'utils/id_utils.dart';
import 'widgets/audio_note_player.dart';
import 'widgets/ink_image.dart';
import 'widgets/activity_editor_dialog.dart';
import 'widgets/tag_icon_picker.dart';
import 'poster_api_settings_page.dart';

class NewInkPage extends StatefulWidget {
  final int? entryIndex;
  final Map<String, dynamic>? existingEntry;
  final List<String> initialLabelIds;
  final List<String> initialActivityIds;

  const NewInkPage({
    super.key,
    this.entryIndex,
    this.existingEntry,
    this.initialLabelIds = const [],
    this.initialActivityIds = const [],
  });

  @override
  State<NewInkPage> createState() => _NewInkPageState();
}

class _NewInkPageState extends State<NewInkPage> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _detailsController = TextEditingController();
  final _placeController = TextEditingController();
  final _imageUrlController = TextEditingController();
  final _imagePicker = ImagePicker();

  List<Map<String, dynamic>> _labels = [];
  List<Map<String, dynamic>> _activities = [];
  List<Map<String, dynamic>> _templates = [];
  final Set<String> _selectedLabelIds = {};
  final Set<String> _selectedActivityIds = {};
  final List<XFile> _pendingImages = [];
  final List<String> _images = [];
  final List<String> _audioNotes = [];
  final Map<String, dynamic> _customValues = {};
  final Map<String, TextEditingController> _customTextControllers = {};
  DateTime _occurredAt = DateTime.now();
  String? _templateId;
  bool _loading = true;
  bool _saving = false;
  bool _searchingPoster = false;
  AudioRecorder? _audioRecorder;
  bool _recording = false;

  bool get _isEditing => widget.existingEntry != null;

  @override
  void initState() {
    super.initState();
    final entry = widget.existingEntry;
    if (entry != null) {
      _titleController.text = entry['title']?.toString() ?? '';
      _detailsController.text =
          entry['details']?.toString() ?? entry['detail']?.toString() ?? '';
      _placeController.text = entry['place']?.toString() ?? '';
      final rawTime = entry['time']?.toString();
      if (rawTime != null) {
        _occurredAt = DateTime.tryParse(rawTime) ?? _occurredAt;
      }
      _templateId = entry['templateId']?.toString();
      final fields = entry['customFields'];
      if (fields is Map) {
        _customValues.addAll(Map<String, dynamic>.from(fields));
      }
      final rawImages = entry['images'];
      if (rawImages is List) {
        _images.addAll(rawImages.whereType<String>());
      }
      final rawAudioNotes = entry['audioNotes'];
      if (rawAudioNotes is List) {
        _audioNotes.addAll(rawAudioNotes.whereType<String>());
      }
    }
    _selectedLabelIds.addAll(widget.initialLabelIds);
    _selectedActivityIds.addAll(widget.initialActivityIds);
    final entryLabels = entry?['labelIds'];
    if (entryLabels is List) {
      _selectedLabelIds.addAll(entryLabels.whereType<String>());
    }
    final entryActivities = entry?['activityIds'];
    if (entryActivities is List) {
      _selectedActivityIds.addAll(entryActivities.whereType<String>());
    }
    _loadData();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _detailsController.dispose();
    _placeController.dispose();
    _imageUrlController.dispose();
    for (final controller in _customTextControllers.values) {
      controller.dispose();
    }
    unawaited(_audioRecorder?.dispose() ?? Future<void>.value());
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      final data = await fileread();
      final labels = _mapList(data['tags']);
      final activities = _mapList(data['activities']);
      final templates = _mapList(data['templates']);
      final entry = widget.existingEntry;
      if (entry != null && _selectedLabelIds.isEmpty) {
        final legacyIndex = entry['tagIndex'];
        if (legacyIndex is int &&
            legacyIndex >= 0 &&
            legacyIndex < labels.length) {
          final legacyId = labels[legacyIndex]['id']?.toString();
          if (legacyId != null) _selectedLabelIds.add(legacyId);
        }
      }
      final validLabelIds = labels
          .map((label) => label['id']?.toString())
          .whereType<String>()
          .toSet();
      final validActivityIds = activities
          .map((activity) => activity['id']?.toString())
          .whereType<String>()
          .toSet();
      _selectedLabelIds.removeWhere((id) => !validLabelIds.contains(id));
      for (final label in labels) {
        if (!_selectedLabelIds.contains(label['id']?.toString())) continue;
        var parentId = label['parentId']?.toString();
        while (parentId != null && validLabelIds.contains(parentId)) {
          _selectedLabelIds.add(parentId);
          final parent = labels.firstWhere(
            (candidate) => candidate['id']?.toString() == parentId,
          );
          parentId = parent['parentId']?.toString();
        }
      }
      _selectedActivityIds.removeWhere((id) => !validActivityIds.contains(id));

      if (_templateId == null) {
        final assignedTemplates = labels
            .where(
              (label) => _selectedLabelIds.contains(label['id']?.toString()),
            )
            .map((label) => label['templateId']?.toString())
            .whereType<String>()
            .toSet();
        if (assignedTemplates.length == 1) {
          _templateId = assignedTemplates.first;
        }
      }

      if (!mounted) return;
      setState(() {
        _labels = labels;
        _activities = activities;
        _templates = templates;
        _loading = false;
      });
    } catch (error) {
      debugPrint('读取条目关联数据失败: $error');
      if (mounted) {
        setState(() => _loading = false);
        _showMessage('读取标签、活动或模板失败');
      }
    }
  }

  List<Map<String, dynamic>> _mapList(dynamic raw) {
    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  List<Tag> get _tagModels => _labels.map(Tag.fromJson).toList();

  List<Tag> get _rootTags {
    final ids = _tagModels.map((tag) => tag.id).toSet();
    return _tagModels
        .where((tag) => tag.parentId == null || !ids.contains(tag.parentId))
        .toList();
  }

  List<Tag> _childrenOf(Tag parent) =>
      _tagModels.where((tag) => tag.parentId == parent.id).toList();

  void _toggleTag(Tag tag, bool selected) {
    setState(() {
      if (selected) {
        _selectedLabelIds.add(tag.id);
        if (tag.parentId case final parentId?) {
          _selectedLabelIds.add(parentId);
        }
      } else {
        final removeIds = <String>{tag.id};
        var changed = true;
        while (changed) {
          changed = false;
          for (final candidate in _tagModels) {
            if (candidate.parentId != null &&
                removeIds.contains(candidate.parentId) &&
                removeIds.add(candidate.id)) {
              changed = true;
            }
          }
        }
        _selectedLabelIds.removeAll(removeIds);
      }
      final assigned = _tagModels
          .where((item) => _selectedLabelIds.contains(item.id))
          .map((item) => item.templateId)
          .whereType<String>()
          .toSet();
      if (assigned.length == 1 &&
          _templates.any((item) => item['id']?.toString() == assigned.first)) {
        _templateId = assigned.first;
      }
    });
  }

  Widget _buildRootTagChip(Tag tag) {
    final selected = _selectedLabelIds.contains(tag.id);
    return FilterChip(
      avatar: Icon(tagIconFromCodePoint(tag.iconCodePoint), size: 18),
      label: Text(tag.name),
      selected: selected,
      onSelected: (checked) => _toggleTag(tag, checked),
    );
  }

  List<Widget> _buildSubcategoryRows(Tag parent, {int depth = 0}) {
    final children = _childrenOf(parent);
    if (children.isEmpty) return const [];
    return [
      Padding(
        padding: EdgeInsets.only(left: 12 + depth * 14, top: 2, bottom: 2),
        child: Wrap(
          spacing: 7,
          runSpacing: 2,
          children: children.map((child) {
            final selected = _selectedLabelIds.contains(child.id);
            return FilterChip(
              avatar: Icon(tagIconFromCodePoint(child.iconCodePoint), size: 16),
              label: Text(child.name),
              selected: selected,
              onSelected: (checked) => _toggleTag(child, checked),
              visualDensity: VisualDensity.compact,
            );
          }).toList(),
        ),
      ),
      for (final child in children.where(
        (candidate) => _selectedLabelIds.contains(candidate.id),
      ))
        ..._buildSubcategoryRows(child, depth: depth + 1),
    ];
  }

  Widget _buildLabelSelector() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 7,
        runSpacing: 2,
        children: _rootTags.map(_buildRootTagChip).toList(),
      ),
      for (final root in _rootTags.where(
        (candidate) => _selectedLabelIds.contains(candidate.id),
      ))
        ..._buildSubcategoryRows(root),
    ],
  );

  List<Activity> get _activityModels =>
      _activities.map(Activity.fromJson).toList();

  EntryTemplate? get _selectedTemplate {
    for (final item in _templates) {
      if (item['id']?.toString() == _templateId) {
        return EntryTemplate.fromStorage(item);
      }
    }
    return null;
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _occurredAt,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
      helpText: '选择记录日期',
      cancelText: '取消',
      confirmText: '下一步',
      locale: const Locale('zh', 'CN'),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_occurredAt),
      helpText: '选择记录时间',
      cancelText: '取消',
      confirmText: '完成',
      hourLabelText: '时',
      minuteLabelText: '分',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (time == null || !mounted) return;
    setState(
      () => _occurredAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      ),
    );
  }

  String _formatOccurredAt() {
    const weekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    final weekday = weekdays[_occurredAt.weekday - 1];
    return '${_occurredAt.year}年${_occurredAt.month}月${_occurredAt.day}日'
        ' $weekday · ${_occurredAt.hour.toString().padLeft(2, '0')}:'
        '${_occurredAt.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _pickImages() async {
    try {
      final picked = await _imagePicker.pickMultiImage(imageQuality: 90);
      if (picked.isEmpty || !mounted) return;
      setState(() => _pendingImages.addAll(picked));
    } catch (error) {
      debugPrint('选择图片失败: $error');
      _showMessage('选择图片失败');
    }
  }

  Future<void> _takePhoto() async {
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 90,
      );
      if (picked != null && mounted) {
        setState(() => _pendingImages.add(picked));
      }
    } catch (error) {
      debugPrint('拍摄照片失败: $error');
      _showMessage('拍照失败，请检查相机权限');
    }
  }

  Future<void> _toggleRecording() async {
    try {
      if (_recording) {
        final path = await _audioRecorder?.stop();
        final reference = path == null
            ? null
            : await AudioStorage.referenceForPath(path);
        if (reference != null && mounted) {
          setState(() => _audioNotes.add(reference));
          _showMessage('录音已添加到记录');
        }
        if (mounted) setState(() => _recording = false);
        return;
      }
      final recorder = AudioRecorder();
      if (!await recorder.hasPermission()) {
        await recorder.dispose();
        if (mounted) _showMessage('需要麦克风权限才能录音');
        return;
      }
      final path = await AudioStorage.newRecordingPath();
      await recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc),
        path: path,
      );
      if (!mounted) {
        await recorder.stop();
        await recorder.dispose();
        return;
      }
      _audioRecorder = recorder;
      setState(() => _recording = true);
    } catch (error) {
      debugPrint('录制语音失败: $error');
      if (mounted) {
        setState(() => _recording = false);
        _showMessage('录音失败，请检查麦克风权限');
      }
    }
  }

  Future<void> _searchPosterApi() async {
    if (_searchingPoster) return;
    try {
      var data = await readStorage();
      if (!mounted) return;
      var config = _readPosterApiConfig(data);
      if (config == null) {
        final configured = await Navigator.push<bool>(
          context,
          MaterialPageRoute(builder: (_) => const PosterApiSettingsPage()),
        );
        if (configured != true || !mounted) return;
        data = await readStorage();
        config = _readPosterApiConfig(data);
      }
      if (config == null) {
        if (!mounted) return;
        _showMessage('请先设置海报 API');
        return;
      }
      final posterConfig = config;
      if (!mounted) return;

      final queryController = TextEditingController(
        text: _titleController.text.trim(),
      );
      final query = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('查找海报'),
          content: TextField(
            controller: queryController,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: '名称',
              border: OutlineInputBorder(),
            ),
            onSubmitted: (value) => Navigator.pop(context, value.trim()),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(context, queryController.text.trim()),
              child: const Text('搜索'),
            ),
          ],
        ),
      );
      queryController.dispose();
      if (query == null || query.trim().isEmpty || !mounted) return;
      setState(() => _searchingPoster = true);
      final results = await PosterApiService.search(posterConfig, query);
      if (!mounted) return;
      if (results.isEmpty) {
        _showMessage('没有找到海报');
        return;
      }
      final selected = await showDialog<PosterResult>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('选择海报'),
          content: SizedBox(
            width: 480,
            height: 440,
            child: ListView.separated(
              itemCount: results.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final result = results[index];
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: SizedBox(
                    width: 48,
                    height: 68,
                    child: InkImage(reference: result.imageUrl),
                  ),
                  title: Text(result.title.isEmpty ? '海报' : result.title),
                  onTap: () => Navigator.pop(context, result),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
          ],
        ),
      );
      if (selected == null) return;
      final existingImage = _images.isNotEmpty || _pendingImages.isNotEmpty;
      final downloadedImage = existingImage
          ? null
          : await ImageStorage.downloadAndSave(selected.imageUrl);
      if (!mounted) return;
      setState(() {
        if (_titleController.text.trim().isEmpty && selected.title.isNotEmpty) {
          _titleController.text = selected.title;
        }
        if (!existingImage) {
          _images.add(downloadedImage!);
        }
      });
      if (existingImage) {
        _showMessage('已保留现有图片');
      }
    } catch (error) {
      debugPrint('搜索海报失败: $error');
      if (mounted) _showMessage('搜索海报失败：$error');
    } finally {
      if (mounted) setState(() => _searchingPoster = false);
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

  void _addImageUrl() {
    final value = _imageUrlController.text.trim();
    final uri = Uri.tryParse(value);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      _showMessage('请输入有效的 http(s) 图片链接');
      return;
    }
    setState(() {
      _images.add(value);
      _imageUrlController.clear();
    });
  }

  Future<void> _createLabel() async {
    final controller = TextEditingController();
    final parentId = _selectedLabelIds.isEmpty ? null : _selectedLabelIds.first;
    var iconCodePoint = Icons.folder_outlined.codePoint;
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(parentId == null ? '新建标签' : '新建子标签'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: controller,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: '标签名称'),
                  onSubmitted: (value) =>
                      Navigator.pop(dialogContext, value.trim()),
                ),
                const SizedBox(height: 10),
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
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, controller.text.trim()),
              child: const Text('创建'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty) return;
    final id = createStableId('label');
    final label = Tag(
      id: id,
      name: name,
      iconCodePoint: iconCodePoint,
      parentId: parentId,
    ).toJson();
    try {
      final data = await readStorage();
      final labels = _mapList(data['tags'])..add(label);
      data['tags'] = labels;
      await writeStorage(data);
      if (!mounted) return;
      setState(() {
        _labels = labels;
        _selectedLabelIds.add(id);
      });
    } catch (error) {
      debugPrint('创建标签失败: $error');
      _showMessage('创建标签失败');
    }
  }

  Future<void> _createActivity() async {
    final result = await showActivityEditorDialog(context);
    if (result == null) return;
    try {
      final coverImage = result.localCover != null
          ? await ImageStorage.savePickedImage(result.localCover!)
          : result.coverImage;
      final activity = Activity(
        id: createStableId('activity'),
        name: result.name,
        description: result.description,
        coverImage: coverImage,
      );
      final data = await readStorage();
      final activities = _mapList(data['activities'])..add(activity.toJson());
      data['activities'] = activities;
      await writeStorage(data);
      if (!mounted) return;
      setState(() {
        _activities = activities;
        _selectedActivityIds.add(activity.id);
      });
    } catch (error) {
      debugPrint('创建主题活动失败: $error');
      _showMessage('创建主题活动失败');
    }
  }

  TextEditingController _controllerFor(String fieldId) {
    return _customTextControllers.putIfAbsent(
      fieldId,
      () =>
          TextEditingController(text: _customValues[fieldId]?.toString() ?? ''),
    );
  }

  String? _validateCustomField(Map<String, dynamic> field, String? value) {
    final normalized = value?.trim() ?? '';
    final required = field['required'] == true;
    final type = field['type']?.toString();
    if (required && normalized.isEmpty) return '此项为必填';
    if (normalized.isNotEmpty && type == 'number') {
      if (num.tryParse(normalized) == null) return '请输入有效数字';
    }
    if (normalized.isNotEmpty && type == 'url') {
      final uri = Uri.tryParse(normalized);
      if (uri == null || !uri.hasScheme) return '请输入完整链接';
    }
    return null;
  }

  Widget _buildCustomField(Map<String, dynamic> field) {
    final id = field['id']?.toString() ?? '';
    final label = field['label']?.toString() ?? '';
    final type = field['type']?.toString() ?? 'text';
    final required = field['required'] == true;
    final options = field['options'] is List
        ? (field['options'] as List).whereType<String>().toList()
        : <String>[];
    final helpText = field['helpText']?.toString() ?? '';
    final value = _customValues[id];
    final decoration = InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
      helperText: helpText.isEmpty ? null : helpText,
    );
    switch (type) {
      case 'boolean':
        return SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(label),
          subtitle: helpText.isEmpty ? null : Text(helpText),
          value: value == true,
          onChanged: (next) => setState(() => _customValues[id] = next),
        );
      case 'singleChoice':
        return DropdownButtonFormField<String>(
          initialValue: options.contains(value) ? value as String : null,
          decoration: decoration,
          items: options
              .map(
                (option) =>
                    DropdownMenuItem(value: option, child: Text(option)),
              )
              .toList(),
          validator: required
              ? (selected) => selected == null ? '此项为必填' : null
              : null,
          onChanged: (selected) => setState(() => _customValues[id] = selected),
        );
      case 'multiChoice':
        final selected = value is List
            ? value.whereType<String>().toSet()
            : <String>{};
        return FormField<Set<String>>(
          initialValue: selected,
          validator: required && selected.isEmpty ? (_) => '至少选择一项' : null,
          builder: (state) => InputDecorator(
            decoration: decoration.copyWith(errorText: state.errorText),
            child: Wrap(
              spacing: 8,
              children: options
                  .map(
                    (option) => FilterChip(
                      label: Text(option),
                      selected: selected.contains(option),
                      onSelected: (checked) {
                        setState(() {
                          if (checked) {
                            selected.add(option);
                          } else {
                            selected.remove(option);
                          }
                          _customValues[id] = selected.toList();
                        });
                        state.didChange(selected);
                      },
                    ),
                  )
                  .toList(),
            ),
          ),
        );
      case 'rating':
        final rating = value is num ? value.toInt() : null;
        return DropdownButtonFormField<int>(
          initialValue: rating != null && rating >= 1 && rating <= 5
              ? rating
              : null,
          decoration: decoration,
          items: List.generate(
            5,
            (index) => DropdownMenuItem(
              value: index + 1,
              child: Text('${'★' * (index + 1)}  ${index + 1}/5'),
            ),
          ),
          validator: required && rating == null ? (_) => '此项为必填' : null,
          onChanged: (selected) => setState(() => _customValues[id] = selected),
        );
      case 'date':
        final dateText = value?.toString() ?? '';
        return TextFormField(
          key: ValueKey('date-$id-$dateText'),
          readOnly: true,
          initialValue: dateText,
          decoration: decoration.copyWith(
            suffixIcon: const Icon(Icons.calendar_month_outlined),
          ),
          validator: required && dateText.isEmpty ? (_) => '此项为必填' : null,
          onTap: () async {
            final initialDate = DateTime.tryParse(dateText) ?? DateTime.now();
            final date = await showDatePicker(
              context: context,
              initialDate: initialDate,
              firstDate: DateTime(1900),
              lastDate: DateTime(2200),
            );
            if (date != null) {
              setState(() {
                _customValues[id] =
                    '${date.year.toString().padLeft(4, '0')}-'
                    '${date.month.toString().padLeft(2, '0')}-'
                    '${date.day.toString().padLeft(2, '0')}';
              });
            }
          },
        );
      default:
        final multiline = type == 'multiline';
        return TextFormField(
          controller: _controllerFor(id),
          decoration: decoration,
          minLines: multiline ? 3 : 1,
          maxLines: multiline ? 6 : 1,
          keyboardType: type == 'number'
              ? const TextInputType.numberWithOptions(decimal: true)
              : type == 'url'
              ? TextInputType.url
              : null,
          validator: (text) => _validateCustomField(field, text),
          onChanged: (text) => _customValues[id] = text,
        );
    }
  }

  Future<void> _saveEntry() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final createdImageRefs = <String>[];
    try {
      final data = await readStorage();
      final entries = _mapList(data['entries']);
      final oldEntry = widget.existingEntry;
      final id = oldEntry?['id']?.toString() ?? createStableId('entry');
      final customFields = Map<String, dynamic>.from(_customValues);
      final template = _selectedTemplate;
      if (template != null) {
        for (final field in template.fields) {
          final fieldId = field['id']?.toString();
          if (field['type'] == 'number' && fieldId != null) {
            final value = customFields[fieldId];
            if (value is String && value.trim().isNotEmpty) {
              customFields[fieldId] = num.tryParse(value.trim()) ?? value;
            }
          }
        }
      }
      final imageRefs = [..._images];
      for (final image in _pendingImages) {
        final reference = await ImageStorage.savePickedImage(image);
        createdImageRefs.add(reference);
        imageRefs.add(reference);
      }
      final entry = <String, dynamic>{
        if (oldEntry != null) ...oldEntry,
        'id': id,
        'title': _titleController.text.trim(),
        'detail': _detailsController.text.trim(),
        'place': _placeController.text.trim(),
        'time': _occurredAt.toIso8601String(),
        'labelIds': _selectedLabelIds.toList(),
        'activityIds': _selectedActivityIds.toList(),
        'templateId': template?.id,
        'customFields': customFields,
        'images': imageRefs,
        'audioNotes': List<String>.from(_audioNotes),
      };
      final entryIndex = entries.indexWhere(
        (item) => item['id']?.toString() == id,
      );
      if (entryIndex >= 0) {
        entries[entryIndex] = entry;
      } else {
        entries.add(entry);
      }
      entries.sort((a, b) {
        final aTime = DateTime.tryParse(a['time']?.toString() ?? '');
        final bTime = DateTime.tryParse(b['time']?.toString() ?? '');
        return (bTime ?? DateTime(1970)).compareTo(aTime ?? DateTime(1970));
      });
      data['entries'] = entries;
      await writeStorage(data);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      for (final reference in createdImageRefs) {
        try {
          await ImageStorage.delete(reference);
        } catch (cleanupError) {
          debugPrint('清理未保存图片失败: $cleanupError');
        }
      }
      debugPrint('保存条目失败: $error');
      _showMessage('保存失败，原有记录未被覆盖');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _buildSelectionSection({
    required String title,
    required String emptyText,
    required String summary,
    required Widget selectionContent,
    required VoidCallback onAdd,
    required String addLabel,
  }) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 4),
        childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        title: Text(title, style: Theme.of(context).textTheme.titleMedium),
        subtitle: Text(
          summary.isEmpty ? '未选择' : summary,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: Text(addLabel),
            ),
          ),
          selectionContent,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final template = _selectedTemplate;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? '编辑记录' : '添加记录'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _saveEntry,
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('保存'),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 36),
                children: [
                  TextFormField(
                    controller: _titleController,
                    autofocus: !_isEditing,
                    decoration: const InputDecoration(
                      labelText: '标题',
                      hintText: '记录一个值得留住的瞬间',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) =>
                        value == null || value.trim().isEmpty ? '请填写标题' : null,
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.schedule_outlined),
                    label: Text(_formatOccurredAt()),
                  ),
                  const SizedBox(height: 14),
                  _buildSelectionSection(
                    title: '内容标签',
                    emptyText: '还没有标签',
                    summary: _tagModels
                        .where((tag) => _selectedLabelIds.contains(tag.id))
                        .map((tag) => tag.name)
                        .join(' · '),
                    onAdd: _createLabel,
                    addLabel: '新建标签',
                    selectionContent: _rootTags.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: const Text('还没有标签'),
                            ),
                          )
                        : _buildLabelSelector(),
                  ),
                  const SizedBox(height: 10),
                  _buildSelectionSection(
                    title: '主题活动',
                    emptyText: '还没有活动',
                    summary: _activityModels
                        .where(
                          (activity) =>
                              _selectedActivityIds.contains(activity.id),
                        )
                        .map((activity) => activity.name)
                        .join(' · '),
                    onAdd: _createActivity,
                    addLabel: '新建活动',
                    selectionContent: _activityModels.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: const Text('还没有活动'),
                            ),
                          )
                        : Wrap(
                            spacing: 7,
                            runSpacing: 2,
                            children: _activityModels.map((activity) {
                              final selected = _selectedActivityIds.contains(
                                activity.id,
                              );
                              return FilterChip(
                                label: Text(activity.name),
                                selected: selected,
                                onSelected: (checked) {
                                  setState(() {
                                    if (checked) {
                                      _selectedActivityIds.add(activity.id);
                                    } else {
                                      _selectedActivityIds.remove(activity.id);
                                    }
                                  });
                                },
                              );
                            }).toList(),
                          ),
                  ),
                  if (_templates.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String?>(
                      initialValue:
                          _templates.any(
                            (item) => item['id']?.toString() == _templateId,
                          )
                          ? _templateId
                          : null,
                      decoration: const InputDecoration(
                        labelText: '记录模板（可选）',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('不使用模板'),
                        ),
                        ..._templates.map(
                          (item) => DropdownMenuItem<String?>(
                            value: item['id']?.toString(),
                            child: Text(item['name']?.toString() ?? '未命名模板'),
                          ),
                        ),
                      ],
                      onChanged: (value) => setState(() => _templateId = value),
                    ),
                  ],
                  if (template != null) ...[
                    const SizedBox(height: 20),
                    Text(
                      template.name,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (template.description.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4, bottom: 12),
                        child: Text(template.description),
                      ),
                    if (template.id == builtinMovieTemplateId) ...[
                      OutlinedButton.icon(
                        onPressed: _searchingPoster ? null : _searchPosterApi,
                        icon: _searchingPoster
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.movie_filter_outlined),
                        label: Text(_searchingPoster ? '正在搜索…' : '搜索海报'),
                      ),
                    ],
                    ...template.fields.map(
                      (field) => Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: _buildCustomField(field),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  TextFormField(
                    controller: _detailsController,
                    decoration: const InputDecoration(
                      labelText: '文字记录',
                      hintText: '写下这段经历的细节、感受或想法',
                      border: OutlineInputBorder(),
                      alignLabelWithHint: true,
                    ),
                    minLines: 4,
                    maxLines: 10,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _placeController,
                    decoration: const InputDecoration(
                      labelText: '地点（选填）',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.place_outlined),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text('图片', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _imageUrlController,
                    decoration: InputDecoration(
                      labelText: '网络图片链接（选填）',
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        tooltip: '添加链接',
                        onPressed: _addImageUrl,
                        icon: const Icon(Icons.add_link),
                      ),
                    ),
                    keyboardType: TextInputType.url,
                    onSubmitted: (_) => _addImageUrl(),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _pickImages,
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    label: const Text('从设备添加图片'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _takePhoto,
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('立即拍照'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _saving ? null : _toggleRecording,
                    icon: Icon(
                      _recording ? Icons.stop_circle_outlined : Icons.mic_none,
                    ),
                    label: Text(_recording ? '停止录音' : '录制语音'),
                  ),
                  if (_audioNotes.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    ..._audioNotes.asMap().entries.map(
                      (entry) => Row(
                        children: [
                          Expanded(
                            child: AudioNotePlayer(reference: entry.value),
                          ),
                          IconButton(
                            tooltip: '移除录音',
                            onPressed: () =>
                                setState(() => _audioNotes.removeAt(entry.key)),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (_images.isNotEmpty || _pendingImages.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ..._images.asMap().entries.map(
                          (entry) => _ImagePreview(
                            image: entry.value,
                            onRemove: () =>
                                setState(() => _images.removeAt(entry.key)),
                          ),
                        ),
                        ..._pendingImages.asMap().entries.map(
                          (entry) => _ImagePreview(
                            image: entry.value.path,
                            onRemove: () => setState(
                              () => _pendingImages.removeAt(entry.key),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 28),
                  FilledButton.icon(
                    onPressed: _saving ? null : _saveEntry,
                    icon: const Icon(Icons.check),
                    label: Text(_saving ? '保存中…' : '保存记录'),
                  ),
                ],
              ),
            ),
    );
  }
}

class _ImagePreview extends StatelessWidget {
  final String image;
  final VoidCallback onRemove;

  const _ImagePreview({required this.image, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    Widget preview;
    if (image.startsWith('local://')) {
      preview = InkImage(reference: image, fit: BoxFit.cover);
    } else if (image.startsWith('http')) {
      preview = Image.network(
        image,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
      );
    } else {
      preview = Image.file(
        File(image),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
      );
    }
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 92,
            height: 92,
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: preview,
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: IconButton.filledTonal(
            visualDensity: VisualDensity.compact,
            onPressed: onRemove,
            icon: const Icon(Icons.close, size: 16),
          ),
        ),
      ],
    );
  }
}
