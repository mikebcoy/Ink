import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ink/models/entry_template.dart';
import 'package:ink/services/backup_service.dart';
import 'package:ink/services/storage.dart';

void main() {
  test('backup round-trip preserves records and local image payloads', () {
    final snapshot = {
      'schemaVersion': currentStorageVersion,
      'tags': [
        {
          'id': 'tag-1',
          'name': '电影',
          'coverImage': 'local://images/tag-cover.jpg',
        },
      ],
      'activities': [
        {
          'id': 'activity-1',
          'name': '旅行',
          'coverImage': 'local://images/missing-activity-cover.jpg',
        },
      ],
      'entries': [
        {
          'id': 'entry-1',
          'title': 'Example',
          'labelIds': ['tag-1'],
          'activityIds': ['activity-1'],
          'images': ['local://images/poster.jpg', 'local://images/missing.jpg'],
          'audioNotes': ['local://audio/voice-1.m4a'],
        },
      ],
      'templates': [
        {
          'id': 'template-1',
          'name': '电影',
          'protocol': entryTemplateProtocol,
          'version': entryTemplateVersion,
          'fields': [],
          'presentation': {'layout': 'stacked'},
        },
      ],
      'integrations': {
        'tmdbReadAccessToken': 'private-token',
        'posterApi': {
          'endpoint': 'https://example.test/search?api_key=private-query-key',
          'method': 'GET',
          'parameters': {
            'q': '{query}',
            'access_token': 'private-param-token',
            'key': 'private-generic-key',
          },
          'headers': {
            'Authorization': 'Bearer private-header-token',
            'X-API-Key': 'private-api-key',
            'Accept-Language': 'zh-CN',
          },
          'resultsPath': 'items',
          'imagePath': 'poster',
          'titlePath': 'title',
        },
      },
    };
    final encoded = BackupService.encodeBackup(
      snapshot,
      {
        'poster.jpg': [1, 2, 3],
        'tag-cover.jpg': [7, 8, 9],
      },
      audioFiles: {
        'voice-1.m4a': [4, 5, 6],
      },
    );

    final decoded = BackupService.decodeBackup(encoded);

    expect(decoded.data['entries'], snapshot['entries']);
    expect(decoded.data['tags'], snapshot['tags']);
    expect(decoded.data['activities'], snapshot['activities']);
    expect(decoded.data['templates'], snapshot['templates']);
    final integrations = decoded.data['integrations'] as Map;
    expect(integrations.containsKey('tmdbReadAccessToken'), isFalse);
    final posterApi = integrations['posterApi'] as Map;
    expect(posterApi['endpoint'], 'https://example.test/search');
    expect(posterApi['parameters'], {'q': '{query}'});
    expect(posterApi['headers'], {'Accept-Language': 'zh-CN'});
    expect(decoded.images['poster.jpg'], Uint8List.fromList([1, 2, 3]));
    expect(decoded.images['tag-cover.jpg'], Uint8List.fromList([7, 8, 9]));
    expect(decoded.audioFiles['voice-1.m4a'], Uint8List.fromList([4, 5, 6]));
    expect(decoded.missingAudioCount, 0);
    expect(decoded.missingImageCount, 2);
  });

  test(
    'backup preview counts duplicate IDs without mutating either snapshot',
    () {
      final current = {
        'tags': [
          {'id': 'tag-existing'},
        ],
        'activities': <Map<String, dynamic>>[],
        'entries': [
          {'id': 'entry-existing'},
        ],
        'templates': <Map<String, dynamic>>[],
      };
      final incoming = {
        'tags': [
          {'id': 'tag-existing'},
          {'id': 'tag-new'},
        ],
        'activities': [
          {'id': 'activity-new'},
        ],
        'entries': [
          {'id': 'entry-existing'},
          {'id': 'entry-new'},
        ],
        'templates': [
          {'id': 'template-new'},
        ],
      };
      final bundle = InkBackupBundle(
        data: incoming,
        images: const {},
        missingImageCount: 0,
      );

      final preview = BackupService.previewImport(current, bundle);

      expect(preview.newEntryCount, 1);
      expect(preview.duplicateEntryCount, 1);
      expect(preview.newTagCount, 1);
      expect(preview.newActivityCount, 1);
      expect(preview.newTemplateCount, 1);
      expect((current['entries'] as List).length, 1);
    },
  );

  test('template protocol rejects unsupported field types', () {
    expect(
      () => EntryTemplate.fromJson({
        'protocol': entryTemplateProtocol,
        'version': entryTemplateVersion,
        'id': 'template-1',
        'name': 'Invalid',
        'fields': [
          {'id': 'field-1', 'label': 'Code', 'type': 'script'},
        ],
      }),
      throwsFormatException,
    );
  });
}
