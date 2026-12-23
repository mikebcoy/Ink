import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'filereadf.dart';
import 'models/entry_template.dart';
import 'services/storage.dart';
import 'utils/id_utils.dart';

class TemplateManagerPage extends StatefulWidget {
  final List<Map<String, dynamic>> templates;

  const TemplateManagerPage({super.key, required this.templates});

  @override
  State<TemplateManagerPage> createState() => _TemplateManagerPageState();
}

class _TemplateManagerPageState extends State<TemplateManagerPage> {
  late List<Map<String, dynamic>> _templates;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _templates = widget.templates
        .map((template) => Map<String, dynamic>.from(template))
        .toList();
    _reload();
  }

  Future<void> _reload() async {
    try {
      final data = await fileread();
      if (!mounted) return;
      setState(() {
        final raw = data['templates'];
        _templates = raw is List
            ? raw
                  .whereType<Map>()
                  .map((item) => Map<String, dynamic>.from(item))
                  .toList()
            : [];
      });
    } catch (error) {
      debugPrint('读取模板失败: $error');
      if (mounted) _showMessage('读取模板失败');
    }
  }

  Future<void> _save() async {
    final data = await readStorage();
    data['templates'] = _templates;
    await writeStorage(data);
    _changed = true;
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _createTemplate() async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(builder: (_) => const TemplateEditorPage()),
    );
    if (result == null) return;
    _templates.add(result);
    try {
      await _save();
      if (!mounted) return;
      setState(() {});
      _showMessage('模板已保存');
    } catch (error) {
      _templates.removeWhere((item) => item['id'] == result['id']);
      debugPrint('保存模板失败: $error');
      _showMessage('保存模板失败');
    }
  }

  Future<void> _editTemplate(Map<String, dynamic> template) async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(builder: (_) => TemplateEditorPage(template: template)),
    );
    if (result == null) return;
    final index = _templates.indexWhere(
      (item) => item['id']?.toString() == template['id']?.toString(),
    );
    if (index < 0) return;
    final old = _templates[index];
    _templates[index] = result;
    try {
      await _save();
      if (!mounted) return;
      setState(() {});
      _showMessage('模板已更新');
    } catch (error) {
      _templates[index] = old;
      debugPrint('更新模板失败: $error');
      _showMessage('更新模板失败');
    }
  }

  Future<void> _importTemplate() async {
    final controller = TextEditingController();
    final importedJson = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('导入 JSON 模板'),
        content: SizedBox(
          width: 520,
          child: TextField(
            controller: controller,
            minLines: 8,
            maxLines: 14,
            decoration: const InputDecoration(
              hintText: '粘贴 ink.template JSON',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('校验并导入'),
          ),
        ],
      ),
    );
    if (!mounted) {
      controller.dispose();
      return;
    }
    controller.dispose();
    if (importedJson == null || importedJson.trim().isEmpty) return;

    try {
      final decoded = jsonDecode(importedJson);
      if (decoded is! Map) {
        throw const FormatException('模板 JSON 须为对象。');
      }
      var template = EntryTemplate.fromJson(
        Map<String, dynamic>.from(decoded),
      ).toJson();
      final duplicateIndex = _templates.indexWhere(
        (item) => item['id']?.toString() == template['id']?.toString(),
      );
      if (duplicateIndex >= 0) {
        final replace = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('模板 ID 已存在'),
            content: const Text('保留已有模板，还是将此导入模板作为一个新副本？已有模板不会被静默覆盖。'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('保留已有'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('导入为副本'),
              ),
            ],
          ),
        );
        if (!mounted) return;
        if (replace != true) return;
        template = {
          ...template,
          'id': createStableId('template'),
          'name': '${template['name']}（副本）',
        };
      }
      _templates.add(template);
      try {
        await _save();
      } catch (_) {
        _templates.removeWhere(
          (item) => item['id']?.toString() == template['id']?.toString(),
        );
        rethrow;
      }
      if (!mounted) return;
      setState(() {});
      _showMessage('模板已导入');
    } catch (error) {
      debugPrint('导入模板失败: $error');
      if (mounted) _showMessage('模板格式无效：$error');
    }
  }

  Future<void> _shareTemplate(Map<String, dynamic> storageTemplate) async {
    try {
      final template = EntryTemplate.fromStorage(storageTemplate);
      await SharePlus.instance.share(
        ShareParams(
          text: const JsonEncoder.withIndent('  ').convert(template.toJson()),
          subject: '${template.name} · Ink 模板',
        ),
      );
    } catch (error) {
      debugPrint('分享模板失败: $error');
      _showMessage('分享模板失败');
    }
  }

  Future<void> _deleteTemplate(Map<String, dynamic> template) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除模板？'),
        content: const Text('已有记录中的自定义字段值会保留，但删除后无法再通过此模板编辑。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除模板'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final index = _templates.indexOf(template);
    if (index < 0) return;
    final removed = _templates.removeAt(index);
    try {
      await _save();
      if (!mounted) return;
      setState(() {});
    } catch (error) {
      _templates.insert(index, removed);
      debugPrint('删除模板失败: $error');
      _showMessage('删除模板失败');
    }
  }

  void _close() => Navigator.of(context).pop(_changed);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('条目模板'),
        leading: IconButton(
          tooltip: '完成',
          onPressed: _close,
          icon: const Icon(Icons.check),
        ),
        actions: [
          IconButton(
            tooltip: '导入 JSON',
            onPressed: _importTemplate,
            icon: const Icon(Icons.data_object),
          ),
        ],
      ),
      body: _templates.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.dashboard_customize_outlined, size: 48),
                    const SizedBox(height: 12),
                    Text(
                      '为你的记录定义专属字段',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      '模板使用可读的声明式 JSON；不会运行外部代码。你可以创建模板或粘贴别人分享的模板。',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: _createTemplate,
                      icon: const Icon(Icons.add),
                      label: const Text('创建模板'),
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
                  child: Text(
                    '模板只定义字段和展示方式，可附加到标签；条目里的已保存内容不会因模板变更而删除。',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                ..._templates.map((storageTemplate) {
                  final template = EntryTemplate.fromStorage(storageTemplate);
                  return Card(
                    child: ListTile(
                      leading: const Icon(Icons.dashboard_customize_outlined),
                      title: Text(template.name),
                      subtitle: Text(
                        '${template.fields.length} 个自定义字段'
                        '${template.description.isEmpty ? '' : ' · ${template.description}'}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => _editTemplate(storageTemplate),
                      trailing: PopupMenuButton<String>(
                        onSelected: (action) {
                          if (action == 'edit') _editTemplate(storageTemplate);
                          if (action == 'share') {
                            _shareTemplate(storageTemplate);
                          }
                          if (action == 'delete') {
                            _deleteTemplate(storageTemplate);
                          }
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(value: 'edit', child: Text('编辑')),
                          PopupMenuItem(value: 'share', child: Text('分享 JSON')),
                          PopupMenuItem(value: 'delete', child: Text('删除')),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _createTemplate,
                  icon: const Icon(Icons.add),
                  label: const Text('创建模板'),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: _createTemplate,
        tooltip: '创建模板',
        child: const Icon(Icons.add),
      ),
    );
  }
}

class TemplateEditorPage extends StatefulWidget {
  final Map<String, dynamic>? template;

  const TemplateEditorPage({super.key, this.template});

  @override
  State<TemplateEditorPage> createState() => _TemplateEditorPageState();
}

class _TemplateEditorPageState extends State<TemplateEditorPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late List<Map<String, dynamic>> _fields;
  late String _layout;

  static const Map<String, String> _typeLabels = {
    'text': '短文本',
    'multiline': '多行文本',
    'number': '数字',
    'date': '日期',
    'boolean': '是 / 否',
    'singleChoice': '单选',
    'multiChoice': '多选',
    'rating': '评分',
    'url': '链接',
  };

  @override
  void initState() {
    super.initState();
    final original = widget.template == null
        ? null
        : EntryTemplate.fromStorage(widget.template!);
    _nameController = TextEditingController(text: original?.name ?? '');
    _descriptionController = TextEditingController(
      text: original?.description ?? '',
    );
    _fields =
        original?.fields
            .map((field) => Map<String, dynamic>.from(field))
            .toList() ??
        [];
    _layout = original?.layout ?? 'stacked';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _addField() async {
    final labelController = TextEditingController();
    final optionsController = TextEditingController();
    String type = 'text';
    bool required = false;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('添加自定义字段'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: labelController,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: '字段名称'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: type,
                  decoration: const InputDecoration(labelText: '字段类型'),
                  items: _typeLabels.entries
                      .map(
                        (entry) => DropdownMenuItem(
                          value: entry.key,
                          child: Text(entry.value),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) setDialogState(() => type = value);
                  },
                ),
                if (type == 'singleChoice' || type == 'multiChoice')
                  TextField(
                    controller: optionsController,
                    decoration: const InputDecoration(labelText: '选项（用逗号分隔）'),
                  ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: required,
                  title: const Text('必填'),
                  onChanged: (value) =>
                      setDialogState(() => required = value ?? false),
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
              onPressed: () {
                final options = optionsController.text
                    .split(',')
                    .map((option) => option.trim())
                    .where((option) => option.isNotEmpty)
                    .toList();
                final choicesValid =
                    type != 'singleChoice' && type != 'multiChoice' ||
                    options.isNotEmpty;
                Navigator.pop(
                  dialogContext,
                  labelController.text.trim().isNotEmpty && choicesValid,
                );
              },
              child: const Text('添加'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      final options = optionsController.text
          .split(',')
          .map((option) => option.trim())
          .where((option) => option.isNotEmpty)
          .toList();
      final id = 'field-${createStableId('value')}';
      setState(() {
        _fields.add({
          'id': id,
          'label': labelController.text.trim(),
          'type': type,
          'required': required,
          if (options.isNotEmpty) 'options': options,
        });
      });
    }
    labelController.dispose();
    optionsController.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final template = EntryTemplate(
      id: widget.template?['id']?.toString() ?? createStableId('template'),
      name: _nameController.text.trim(),
      description: _descriptionController.text.trim(),
      fields: _fields,
      layout: _layout,
    );
    Navigator.of(context).pop(template.toJson());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.template == null ? '新建模板' : '编辑模板'),
        actions: [TextButton(onPressed: _save, child: const Text('保存'))],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
          children: [
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: '模板名称',
                border: OutlineInputBorder(),
              ),
              validator: (value) =>
                  value == null || value.trim().isEmpty ? '请填写模板名称' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descriptionController,
              decoration: const InputDecoration(
                labelText: '说明（选填）',
                border: OutlineInputBorder(),
              ),
              minLines: 2,
              maxLines: 4,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _layout,
              decoration: const InputDecoration(labelText: '展示布局'),
              items: const [
                DropdownMenuItem(value: 'stacked', child: Text('舒展')),
                DropdownMenuItem(value: 'compact', child: Text('紧凑')),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _layout = value);
              },
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '自定义字段',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                TextButton.icon(
                  onPressed: _addField,
                  icon: const Icon(Icons.add),
                  label: const Text('添加字段'),
                ),
              ],
            ),
            if (_fields.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('尚无自定义字段；你也可以先保存模板，稍后再补充。'),
              ),
            ..._fields.asMap().entries.map((entry) {
              final index = entry.key;
              final field = entry.value;
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.drag_handle),
                  title: Text(field['label']?.toString() ?? ''),
                  subtitle: Text(
                    '${_typeLabels[field['type']] ?? field['type']}'
                    '${field['required'] == true ? ' · 必填' : ''}',
                  ),
                  trailing: IconButton(
                    tooltip: '移除字段',
                    onPressed: () => setState(() => _fields.removeAt(index)),
                    icon: const Icon(Icons.close),
                  ),
                ),
              );
            }),
            const SizedBox(height: 20),
            const Text('模板协议 ink.template v1：仅保存字段、选项、校验和展示提示，不会执行模板代码。'),
          ],
        ),
      ),
    );
  }
}
