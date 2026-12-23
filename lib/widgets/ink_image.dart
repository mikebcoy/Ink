import 'dart:io';

import 'package:flutter/material.dart';

import '../services/image_storage.dart';

class InkImage extends StatelessWidget {
  final String reference;
  final BoxFit fit;
  final double? width;
  final double? height;

  const InkImage({
    super.key,
    required this.reference,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    if (reference.startsWith(localImagePrefix)) {
      return FutureBuilder<File?>(
        future: ImageStorage.resolve(reference),
        builder: (context, snapshot) {
          final file = snapshot.data;
          if (file == null) return _placeholder(context);
          return Image.file(
            file,
            width: width,
            height: height,
            fit: fit,
            errorBuilder: (_, _, _) => _placeholder(context),
          );
        },
      );
    }

    if (reference.startsWith('http://') || reference.startsWith('https://')) {
      return Image.network(
        reference,
        width: width,
        height: height,
        fit: fit,
        loadingBuilder: (context, child, progress) =>
            progress == null ? child : _placeholder(context, loading: true),
        errorBuilder: (_, _, _) => _placeholder(context),
      );
    }

    if (reference.startsWith('assets/')) {
      return Image.asset(
        reference,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, _, _) => _placeholder(context),
      );
    }

    return FutureBuilder<bool>(
      future: File(reference).exists(),
      builder: (context, snapshot) {
        if (snapshot.data != true) return _placeholder(context);
        return Image.file(
          File(reference),
          width: width,
          height: height,
          fit: fit,
          errorBuilder: (_, _, _) => _placeholder(context),
        );
      },
    );
  }

  Widget _placeholder(BuildContext context, {bool loading = false}) =>
      Container(
        width: width,
        height: height,
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        alignment: Alignment.center,
        child: loading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(
                Icons.image_outlined,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                size: 28,
              ),
      );
}
