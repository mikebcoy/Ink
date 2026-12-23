import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../services/image_storage.dart';

Future<void> openEntryImageViewer(
  BuildContext context,
  String reference, {
  String? title,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => _EntryImageViewer(reference: reference, title: title),
  ),
);

class _EntryImageViewer extends StatefulWidget {
  final String reference;
  final String? title;

  const _EntryImageViewer({required this.reference, this.title});

  @override
  State<_EntryImageViewer> createState() => _EntryImageViewerState();
}

class _EntryImageViewerState extends State<_EntryImageViewer> {
  bool _saving = false;

  Future<void> _saveImage() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final bytes = await ImageStorage.readBytes(widget.reference);
      if (!mounted) return;
      final uri = Uri.tryParse(widget.reference);
      final name = uri != null && uri.pathSegments.isNotEmpty
          ? uri.pathSegments.last
          : 'ink-image.jpg';
      final path = await FilePicker.saveFile(
        dialogTitle: '保存图片',
        fileName: name.isEmpty ? 'ink-image.jpg' : name,
        type: FileType.image,
        bytes: Uint8List.fromList(bytes),
      );
      if (path != null && mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('图片已保存')));
      }
    } catch (error) {
      debugPrint('保存图片失败: $error');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('图片保存失败')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      title: Text(widget.title ?? '图片'),
      actions: [
        IconButton(
          tooltip: '保存图片',
          onPressed: _saving ? null : _saveImage,
          icon: _saving
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.download_outlined),
        ),
      ],
    ),
    body: Center(
      child: InteractiveViewer(
        minScale: 0.6,
        maxScale: 5,
        child: FutureBuilder<List<int>>(
          future: ImageStorage.readBytes(widget.reference),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Icon(
                Icons.broken_image_outlined,
                color: Colors.white70,
                size: 56,
              );
            }
            if (!snapshot.hasData) {
              return const CircularProgressIndicator(color: Colors.white);
            }
            return Image.memory(
              Uint8List.fromList(snapshot.data!),
              fit: BoxFit.contain,
              width: MediaQuery.sizeOf(context).width,
              height: MediaQuery.sizeOf(context).height,
            );
          },
        ),
      ),
    ),
  );
}
