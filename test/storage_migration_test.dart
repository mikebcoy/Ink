import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ink/services/storage.dart';

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('ink-storage-test-');
  });

  tearDown(() async {
    await directory.delete(recursive: true);
  });

  test(
    'migrates tag indexes while preserving legacy fields and source backup',
    () async {
      final file = File('${directory.path}/inklife.ink');
      final legacy = {
        'tags': [
          {'name': '电影', 'icon': 59648},
          {'name': '阅读', 'icon': 59649},
        ],
        'entries': [
          {
            'id': 'entry-1',
            'title': 'Example',
            'time': '2025-01-02T20:00:00',
            'place': 'Home',
            'detail': 'Legacy note',
            'images': ['old-image.jpg'],
            'tagIndex': 1,
          },
          {'id': 'entry-orphan', 'title': 'Unmapped', 'tagIndex': 9},
        ],
        'theme': {'primary': 0xff6a62e8},
      };
      final original = jsonEncode(legacy);
      await file.writeAsString(original);

      final migrated = await readStorage(file: file);
      final tags = migrated['tags'] as List<dynamic>;
      final entries = migrated['entries'] as List<dynamic>;
      final firstEntry = entries.first as Map<String, dynamic>;
      final orphan = entries.last as Map<String, dynamic>;

      expect(migrated['schemaVersion'], currentStorageVersion);
      expect(tags.map((tag) => (tag as Map)['id']), [
        'legacy-tag-1',
        'legacy-tag-2',
      ]);
      expect(firstEntry['labelIds'], ['legacy-tag-2']);
      expect(firstEntry['title'], 'Example');
      expect(firstEntry['time'], '2025-01-02T20:00:00');
      expect(firstEntry['place'], 'Home');
      expect(firstEntry['detail'], 'Legacy note');
      expect(firstEntry['images'], ['old-image.jpg']);
      expect(firstEntry['activityIds'], isEmpty);
      expect(orphan['labelIds'], isEmpty);
      expect(orphan['tagIndex'], 9);
      expect(migrated['theme'], legacy['theme']);
      expect(await File('${file.path}.pre-v3.bak').readAsString(), original);
    },
  );

  test('does not overwrite malformed or future-version data', () async {
    final malformedFile = File('${directory.path}/malformed.ink');
    const malformed = '{broken json';
    await malformedFile.writeAsString(malformed);

    await expectLater(
      readStorage(file: malformedFile),
      throwsA(isA<FormatException>()),
    );
    expect(await malformedFile.readAsString(), malformed);

    final futureFile = File('${directory.path}/future.ink');
    final future = jsonEncode({
      'schemaVersion': currentStorageVersion + 1,
      'tags': [],
      'entries': [],
    });

    await futureFile.writeAsString(future);

    await expectLater(
      readStorage(file: futureFile),
      throwsA(isA<FormatException>()),
    );
    expect(await futureFile.readAsString(), future);
  });

  test(
    'upgrades v2 storage without losing user templates or old backups',
    () async {
      final file = File('${directory.path}/v2.ink');
      final legacy = {
        'schemaVersion': 2,
        'tags': [
          {'id': 'tag-film', 'name': '电影', 'templateId': 'builtin-movie-v1'},
        ],
        'activities': [],
        'entries': [
          {
            'id': 'entry-film',
            'title': 'Existing film',
            'labelIds': ['tag-film'],
            'activityIds': [],
            'customFields': {'rating': 5},
            'images': ['local://images/existing.jpg'],
          },
        ],
        'templates': [
          {'id': 'user-template', 'name': 'My template', 'fields': []},
        ],
      };
      final original = jsonEncode(legacy);
      await file.writeAsString(original);
      final oldBackup = File('${file.path}.pre-v2.bak');
      await oldBackup.writeAsString('existing v2 backup');

      final migrated = await readStorage(file: file);

      expect(migrated['schemaVersion'], currentStorageVersion);
      expect((migrated['entries'] as List).single['title'], 'Existing film');
      final templates = migrated['templates'] as List;
      expect(templates.any((item) => item['id'] == 'user-template'), isTrue);
      expect(templates.any((item) => item['id'] == 'builtin-movie-v1'), isTrue);
      expect(await File('${file.path}.pre-v3.bak').readAsString(), original);
      expect(await oldBackup.readAsString(), 'existing v2 backup');
    },
  );

  test('writes a versioned snapshot that can be read back', () async {
    final file = File('${directory.path}/new.ink');
    await writeStorage({
      'tags': [
        {'id': 'tag-1', 'name': 'Films', 'parentId': null},
      ],
      'activities': [
        {'id': 'activity-1', 'name': 'Trip'},
      ],
      'entries': [
        {
          'id': 'entry-1',
          'title': 'Example',
          'labelIds': ['tag-1'],
          'activityIds': ['activity-1'],
          'customFields': {'rating': 5},
        },
      ],
      'templates': [],
    }, file: file);

    final loaded = await readStorage(file: file);
    expect(loaded['schemaVersion'], currentStorageVersion);
    expect((loaded['entries'] as List).single['activityIds'], ['activity-1']);
    expect(
      (loaded['templates'] as List).any(
        (template) => template['id'] == 'builtin-music-v1',
      ),
      isTrue,
    );
  });

  test(
    'adds new built-in templates to current data without replacing records',
    () async {
      final file = File('${directory.path}/current.ink');
      final current = {
        'schemaVersion': currentStorageVersion,
        'tags': [
          {'id': 'film', 'name': '电影'},
        ],
        'activities': [],
        'entries': [
          {'id': 'entry-1', 'title': 'Existing'},
        ],
        'templates': [
          {'id': 'user-template', 'name': 'My template', 'fields': []},
        ],
      };
      await file.writeAsString(jsonEncode(current));

      final loaded = await readStorage(file: file);

      expect((loaded['entries'] as List).single['title'], 'Existing');
      final templates = loaded['templates'] as List;
      expect(templates.any((item) => item['id'] == 'user-template'), isTrue);
      expect(
        templates.any((item) => item['id'] == 'builtin-travel-v1'),
        isTrue,
      );
      expect(
        jsonDecode(await file.readAsString())['templates'],
        hasLength(greaterThan(1)),
      );
    },
  );
}
