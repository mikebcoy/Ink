import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'filereadf.dart';
import 'models/built_in_templates.dart';
import 'models/entry_template.dart';
import 'newink.dart';
import 'services/storage.dart';
import 'widgets/audio_note_player.dart';
import 'widgets/entry_image_viewer.dart';
import 'widgets/ink_image.dart';

class EntryDetailPage extends StatelessWidget {
  final Map<String, dynamic> entry;
  final int entryIndex;

  const EntryDetailPage({
    super.key,
    required this.entry,
    required this.entryIndex,
  });

  @override
  Widget build(BuildContext context) {
    final images = (entry['images'] as List<dynamic>? ?? [])
        .map((image) => image.toString())
        .toList();
    final audioNotes = (entry['audioNotes'] as List<dynamic>? ?? [])
        .whereType<String>()
        .toList();
    final time = formatIsoForDisplay(entry['time']?.toString() ?? '');
    final place = entry['place']?.toString() ?? '';
    final detail =
        entry['details']?.toString() ?? entry['detail']?.toString() ?? '';
    final title = entry['title']?.toString() ?? '(无标题)';
    final customFields = entry['customFields'] is Map
        ? Map<String, dynamic>.from(entry['customFields'] as Map)
        : <String, dynamic>{};
    final isMovie =
        entry['templateId']?.toString() == builtinMovieTemplateId ||
        customFields['tmdb_id'] != null;
    final moviePoster = images.isEmpty ? null : images.first;
    final immersiveMovie = isMovie && moviePoster != null;

    return Scaffold(
      extendBodyBehindAppBar: immersiveMovie,
      appBar: AppBar(
        title: immersiveMovie ? null : const Text('查看记录'),
        backgroundColor: immersiveMovie ? Colors.transparent : null,
        foregroundColor: immersiveMovie ? Colors.white : null,
        surfaceTintColor: immersiveMovie ? Colors.transparent : null,
        elevation: immersiveMovie ? 0 : null,
        systemOverlayStyle: immersiveMovie ? SystemUiOverlayStyle.light : null,
        actions: [
          IconButton(
            tooltip: '编辑记录',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () async {
              final result = await Navigator.of(context).push<bool>(
                MaterialPageRoute(
                  builder: (_) =>
                      NewInkPage(existingEntry: entry, entryIndex: entryIndex),
                ),
              );
              if (result == true && context.mounted) {
                Navigator.pop(context, true);
              }
            },
          ),
          IconButton(
            tooltip: '删除记录',
            icon: Icon(
              Icons.delete_outline,
              color: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => _deleteEntry(context),
          ),
        ],
      ),
      body: immersiveMovie
          ? _buildImmersiveMovieBody(
              context,
              image: moviePoster,
              title: title,
              releaseDate: customFields['release_date']?.toString() ?? '',
              rating: customFields['tmdb_rating']?.toString() ?? '',
              time: time,
              place: place,
              detail: detail,
              images: images,
              audioNotes: audioNotes,
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          children: [
                            if (time.isNotEmpty)
                              _buildInfoChip(
                                context,
                                icon: Icons.schedule_outlined,
                                text: time,
                              ),
                            if (place.isNotEmpty)
                              _buildInfoChip(
                                context,
                                icon: Icons.place_outlined,
                                text: place,
                              ),
                          ],
                        ),
                        if (detail.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          Text(
                            '文字记录',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 8),
                          SelectableText.rich(
                            TextSpan(
                              style: Theme.of(context).textTheme.bodyLarge,
                              children: _parseTextWithLinks(detail),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _buildRelatedFields(context),
                if (images.isNotEmpty && !(isMovie && moviePoster != null)) ...[
                  const SizedBox(height: 8),
                  Text('图片', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: images
                        .map(
                          (reference) => GestureDetector(
                            onTap: () => openEntryImageViewer(
                              context,
                              reference,
                              title: title,
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: SizedBox(
                                width: 112,
                                height: 112,
                                child: InkImage(reference: reference),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
                if (audioNotes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('录音', style: Theme.of(context).textTheme.titleMedium),
                  ...audioNotes.map(
                    (reference) => AudioNotePlayer(reference: reference),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _buildImmersiveMovieBody(
    BuildContext context, {
    required String image,
    required String title,
    required String releaseDate,
    required String rating,
    required String time,
    required String place,
    required String detail,
    required List<String> images,
    required List<String> audioNotes,
  }) {
    final height = MediaQuery.sizeOf(context).height * 0.82;
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: SizedBox(
            height: height,
            child: _buildMovieHero(
              context,
              image: image,
              title: title,
              releaseDate: releaseDate,
              rating: rating,
              time: time,
              place: place,
              height: height,
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              if (detail.isNotEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '我的记录',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        SelectableText.rich(
                          TextSpan(
                            style: Theme.of(context).textTheme.bodyLarge,
                            children: _parseTextWithLinks(detail),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              _buildRelatedFields(context),
              if (images.length > 1) ...[
                const SizedBox(height: 8),
                Text('图片', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: images.skip(1).map((reference) {
                    return GestureDetector(
                      onTap: () => openEntryImageViewer(
                        context,
                        reference,
                        title: title,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                          width: 112,
                          height: 112,
                          child: InkImage(reference: reference),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
              if (audioNotes.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('录音', style: Theme.of(context).textTheme.titleMedium),
                ...audioNotes.map(
                  (reference) => AudioNotePlayer(reference: reference),
                ),
              ],
            ]),
          ),
        ),
      ],
    );
  }

  Widget _buildMovieHero(
    BuildContext context, {
    required String image,
    required String title,
    required String releaseDate,
    required String rating,
    required String time,
    required String place,
    required double height,
  }) {
    final year = releaseDate.length >= 4 ? releaseDate.substring(0, 4) : '';
    final ratingValue = double.tryParse(rating);
    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onTap: () => openEntryImageViewer(context, image, title: title),
            child: InkImage(reference: image, fit: BoxFit.cover),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x66000000),
                  Color(0x08000000),
                  Color(0xE6000000),
                ],
                stops: [0, 0.42, 1],
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 22,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (year.isNotEmpty || ratingValue != null)
                  Wrap(
                    spacing: 12,
                    children: [
                      if (year.isNotEmpty)
                        Text(
                          year,
                          style: const TextStyle(color: Colors.white70),
                        ),
                      if (ratingValue != null)
                        Text(
                          '★ ${ratingValue.toStringAsFixed(1)}',
                          style: const TextStyle(color: Colors.white),
                        ),
                    ],
                  ),
                const SizedBox(height: 8),
                Text(
                  title,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    shadows: const [
                      Shadow(color: Colors.black54, blurRadius: 12),
                    ],
                  ),
                ),
                if (time.isNotEmpty || place.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (time.isNotEmpty)
                        _buildMovieInfoChip(
                          context,
                          Icons.schedule_outlined,
                          time,
                        ),
                      if (place.isNotEmpty)
                        _buildMovieInfoChip(
                          context,
                          Icons.place_outlined,
                          place,
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMovieInfoChip(BuildContext context, IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white70),
          const SizedBox(width: 5),
          Text(text, style: const TextStyle(color: Colors.white, fontSize: 12)),
        ],
      ),
    );
  }

  Future<void> _deleteEntry(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除记录？'),
        content: const Text('此操作不可撤销。'),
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
    if (confirm != true || !context.mounted) return;
    try {
      final data = await readStorage();
      final entries = (data['entries'] as List<dynamic>?) ?? [];
      final id = entry['id']?.toString();
      final index = id == null
          ? entryIndex
          : entries.indexWhere(
              (item) => item is Map && item['id']?.toString() == id,
            );
      if (index >= 0 && index < entries.length) {
        entries.removeAt(index);
        data['entries'] = entries;
        await writeStorage(data);
      }
      if (context.mounted) Navigator.pop(context, true);
    } catch (error) {
      debugPrint('删除记录失败: $error');
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('删除失败，原有数据未更改')));
      }
    }
  }

  Widget _buildRelatedFields(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: fileread(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox.shrink();
        final data = snapshot.data!;
        final labelIds =
            (entry['labelIds'] as List?)?.map((id) => id.toString()).toSet() ??
            <String>{};
        final activityIds =
            (entry['activityIds'] as List?)
                ?.map((id) => id.toString())
                .toSet() ??
            <String>{};
        final labels = (data['tags'] as List? ?? [])
            .whereType<Map>()
            .where((tag) => labelIds.contains(tag['id']?.toString()))
            .map((tag) => tag['name']?.toString() ?? '')
            .where((name) => name.isNotEmpty)
            .toList();
        final activities = (data['activities'] as List? ?? [])
            .whereType<Map>()
            .where(
              (activity) => activityIds.contains(activity['id']?.toString()),
            )
            .map((activity) => activity['name']?.toString() ?? '')
            .where((name) => name.isNotEmpty)
            .toList();
        final rawFields = entry['customFields'];
        final customFields = rawFields is Map
            ? Map<String, dynamic>.from(rawFields)
            : <String, dynamic>{};
        final templateId = entry['templateId']?.toString();
        final templates = (data['templates'] as List? ?? [])
            .whereType<Map>()
            .where((item) => item['id']?.toString() == templateId);
        final fieldLabels = <String, String>{};
        if (templates.isNotEmpty) {
          try {
            for (final field in EntryTemplate.fromStorage(
              Map<String, dynamic>.from(templates.first),
            ).fields) {
              fieldLabels[field['id']?.toString() ?? ''] =
                  field['label']?.toString() ?? '';
            }
          } on FormatException catch (error) {
            debugPrint('读取条目模板失败: $error');
          }
        }
        if (labels.isEmpty && activities.isEmpty && customFields.isEmpty) {
          return const SizedBox.shrink();
        }
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (labels.isNotEmpty) ...[
                  Text('内容标签', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: labels
                        .map((name) => Chip(label: Text(name)))
                        .toList(),
                  ),
                ],
                if (activities.isNotEmpty) ...[
                  Text('主题活动', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: activities
                        .map((name) => Chip(label: Text(name)))
                        .toList(),
                  ),
                ],
                if (customFields.isNotEmpty) ...[
                  Text('自定义字段', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  ...customFields.entries.map(
                    (field) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Text(
                        '${fieldLabels[field.key] ?? field.key}：'
                        '${_formatFieldValue(field.value)}',
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  String _formatFieldValue(dynamic value) {
    if (value is List) return value.join('、');
    if (value == true) return '是';
    if (value == false) return '否';
    return value?.toString() ?? '';
  }

  Widget _buildInfoChip(
    BuildContext context, {
    required IconData icon,
    required String text,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: colorScheme.primary),
          const SizedBox(width: 6),
          Text(text, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }

  List<TextSpan> _parseTextWithLinks(String text) {
    final children = <TextSpan>[];
    final urlRegex = RegExp(
      r'https?:\/\/(?:www\.)?[-a-zA-Z0-9@:%._\+~#=]{1,256}\.[a-zA-Z0-9()]{1,6}\b(?:[-a-zA-Z0-9()@:%_\+.~#?&\/=]*)',
      caseSensitive: false,
    );
    var lastIndex = 0;
    for (final match in urlRegex.allMatches(text)) {
      if (match.start > lastIndex) {
        children.add(TextSpan(text: text.substring(lastIndex, match.start)));
      }
      final url = match.group(0)!;
      children.add(
        TextSpan(
          text: url,
          style: const TextStyle(
            color: Colors.blue,
            decoration: TextDecoration.underline,
          ),
          recognizer: TapGestureRecognizer()
            ..onTap = () async {
              final uri = Uri.parse(url);
              if (await canLaunchUrl(uri)) {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              }
            },
        ),
      );
      lastIndex = match.end;
    }
    if (lastIndex < text.length) {
      children.add(TextSpan(text: text.substring(lastIndex)));
    }
    return children;
  }
}
