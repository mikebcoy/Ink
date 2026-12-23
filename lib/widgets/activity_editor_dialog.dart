import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'ink_image.dart';

class ActivityEditorResult {
  final String name;
  final String description;
  final String? coverImage;
  final XFile? localCover;

  const ActivityEditorResult({
    required this.name,
    required this.description,
    this.coverImage,
    this.localCover,
  });
}

Future<ActivityEditorResult?> showActivityEditorDialog(
  BuildContext context, {
  Map<String, dynamic>? activity,
}) => showDialog<ActivityEditorResult>(
  context: context,
  builder: (context) => _ActivityEditorDialog(activity: activity),
);

class _ActivityEditorDialog extends StatefulWidget {
  final Map<String, dynamic>? activity;

  const _ActivityEditorDialog({this.activity});

  @override
  State<_ActivityEditorDialog> createState() => _ActivityEditorDialogState();
}

class _ActivityEditorDialogState extends State<_ActivityEditorDialog> {
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _coverUrlController = TextEditingController();
  final _imagePicker = ImagePicker();
  String? _coverImage;
  XFile? _localCover;

  @override
  void initState() {
    super.initState();
    _nameController.text = widget.activity?['name']?.toString() ?? '';
    _descriptionController.text =
        widget.activity?['description']?.toString() ?? '';
    _coverImage = widget.activity?['coverImage']?.toString();
    if (_coverImage != null &&
        (_coverImage!.startsWith('http://') ||
            _coverImage!.startsWith('https://'))) {
      _coverUrlController.text = _coverImage!;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _coverUrlController.dispose();
    super.dispose();
  }

  Future<void> _pickCover() async {
    final picked = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _localCover = picked;
      _coverImage = null;
      _coverUrlController.clear();
    });
  }

  void _save() {
    final name = _nameController.text.trim();
    final imageUrl = _coverUrlController.text.trim();
    if (name.isEmpty) return;
    if (imageUrl.isNotEmpty) {
      final uri = Uri.tryParse(imageUrl);
      if (uri == null ||
          (uri.scheme != 'http' && uri.scheme != 'https') ||
          uri.host.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('图片链接需以 http:// 或 https:// 开头')),
        );
        return;
      }
    }
    Navigator.pop(
      context,
      ActivityEditorResult(
        name: name,
        description: _descriptionController.text.trim(),
        coverImage: imageUrl.isNotEmpty ? imageUrl : _coverImage,
        localCover: _localCover,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.activity == null ? '新建主题活动' : '编辑主题活动'),
    content: SizedBox(
      width: 380,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: '活动名称'),
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _descriptionController,
              minLines: 1,
              maxLines: 3,
              decoration: const InputDecoration(labelText: '说明（选填）'),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '封面（选填）',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                TextButton.icon(
                  onPressed: _pickCover,
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('选图片'),
                ),
                if (_coverImage != null || _localCover != null)
                  IconButton(
                    tooltip: '移除封面',
                    onPressed: () => setState(() {
                      _coverImage = null;
                      _localCover = null;
                      _coverUrlController.clear();
                    }),
                    icon: const Icon(Icons.close),
                  ),
              ],
            ),
            if (_localCover != null || _coverImage != null) ...[
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: double.infinity,
                  height: 140,
                  child: _localCover != null
                      ? Image.file(File(_localCover!.path), fit: BoxFit.cover)
                      : InkImage(reference: _coverImage!, fit: BoxFit.cover),
                ),
              ),
            ],
            const SizedBox(height: 8),
            TextField(
              controller: _coverUrlController,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: '或粘贴图片链接',
                hintText: 'https://…',
              ),
              onChanged: (value) => setState(() {
                _coverImage = value.trim().isEmpty ? null : value.trim();
                if (value.trim().isNotEmpty) _localCover = null;
              }),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('取消'),
      ),
      FilledButton(onPressed: _save, child: const Text('保存')),
    ],
  );
}
