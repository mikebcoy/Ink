import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ink/search_page.dart';
import 'package:ink/homepage.dart';
import 'package:ink/entry_detail.dart';
import 'package:ink/models/built_in_templates.dart';

void main() {
  testWidgets('home opens with archive and activity navigation', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: HomePage(
          initialData: {
            'tags': [],
            'activities': [],
            'entries': [],
            'templates': [],
          },
        ),
      ),
    );

    expect(find.text('从一个标签开始'), findsOneWidget);
    expect(find.text('Ink·标签'), findsOneWidget);
    expect(find.text('Ink·活动'), findsNothing);
    expect(find.text('Ink·时间线'), findsNothing);

    await tester.tap(find.byIcon(Icons.event_note_outlined));
    await tester.pumpAndSettle();

    expect(find.text('Ink·活动'), findsOneWidget);
    expect(find.text('把一段经历聚在一起'), findsOneWidget);
    expect(find.text('创建一个主题活动，再把电影、散步、音乐等记录关联进来。'), findsOneWidget);
  });

  testWidgets('activity list shows the section title only once', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: HomePage(
          initialData: {
            'tags': [],
            'activities': [
              {'id': 'outing', 'name': '周末电影局'},
            ],
            'entries': [],
            'templates': [],
          },
        ),
      ),
    );
    await tester.tap(find.byIcon(Icons.event_note_outlined));
    await tester.pumpAndSettle();

    expect(find.text('Ink·活动'), findsOneWidget);
    expect(find.text('周末电影局'), findsOneWidget);
  });

  testWidgets('movie detail uses the immersive full-height poster layout', (
    WidgetTester tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(320, 640));
    await tester.pumpWidget(
      const MaterialApp(
        home: EntryDetailPage(
          entry: {
            'id': 'movie-entry',
            'title': '花样年华',
            'templateId': builtinMovieTemplateId,
            'time': '2025-04-12T18:30:00',
            'images': ['https://example.test/poster.jpg'],
            'details': '一段私人观影记录',
            'customFields': {},
          },
          entryIndex: 0,
        ),
      ),
    );
    await tester.pump();
    expect(find.text('花样年华'), findsOneWidget);
    expect(find.text('我的记录'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('home and search avoid overflows on phone and tablet widths', (
    WidgetTester tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final entries = [
      {
        'id': 'entry-1',
        'title': 'A deliberately long title for narrow screens',
        'detail': 'A longer note to exercise the entry preview layout.',
        'time': '2025-04-12T18:30:00',
        'labelIds': ['tag-film'],
        'activityIds': ['activity-weekend'],
        'images': <String>[],
        'customFields': <String, dynamic>{},
      },
    ];
    final tags = [
      {'id': 'tag-film', 'name': '电影收藏夹名称较长', 'icon': 59648},
    ];
    final activities = [
      {'id': 'activity-weekend', 'name': '周末主题活动'},
    ];

    for (final size in [
      const Size(320, 640),
      const Size(360, 800),
      const Size(768, 1024),
    ]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        MaterialApp(
          home: HomePage(
            initialData: {
              'tags': tags,
              'activities': activities,
              'entries': entries,
              'templates': <Map<String, dynamic>>[],
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        MaterialApp(
          home: SearchPage(
            entries: entries,
            tags: tags,
            activities: activities,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('about screen restores the contact dialog', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: HomePage(
          initialData: {
            'tags': [],
            'activities': [],
            'entries': [],
            'templates': [],
          },
        ),
      ),
    );
    await tester.tap(find.byTooltip('更多'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('关于'));
    await tester.pumpAndSettle();

    expect(find.text('联系建议'), findsOneWidget);
    expect(find.text('邮箱'), findsOneWidget);
    expect(find.text('微信'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'home shows child categories on a separate row for the selected tag',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: HomePage(
            initialData: {
              'tags': [
                {'id': 'films', 'name': '电影', 'icon': 59648},
                {
                  'id': 'drama',
                  'name': '剧情片',
                  'icon': 59648,
                  'parentId': 'films',
                },
                {'id': 'books', 'name': '阅读', 'icon': 59648},
                {
                  'id': 'poetry',
                  'name': '诗歌',
                  'icon': 59648,
                  'parentId': 'books',
                },
              ],
              'activities': [],
              'entries': [],
              'templates': [],
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('剧情片'), findsOneWidget);
      expect(find.text('诗歌'), findsNothing);
      await tester.tap(find.widgetWithText(ChoiceChip, '阅读'));
      await tester.pumpAndSettle();

      expect(find.text('剧情片'), findsNothing);
      expect(find.text('诗歌'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('search matches dates, custom template values, and tag icons', (
    WidgetTester tester,
  ) async {
    final tagIcon = Icons.movie_outlined.codePoint;
    await tester.pumpWidget(
      MaterialApp(
        home: SearchPage(
          entries: [
            {
              'id': 'entry-1',
              'title': '花样年华',
              'templateId': 'movie',
              'time': '2025-04-12T18:30:00',
              'labelIds': ['film'],
              'customFields': {'director': '王家卫'},
            },
          ],
          tags: [
            {'id': 'film', 'name': '电影', 'icon': tagIcon},
          ],
          activities: const [],
          templates: [
            {
              'id': 'movie',
              'fields': [
                {'id': 'director', 'label': '导演', 'type': 'text'},
              ],
            },
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.movie_outlined), findsOneWidget);
    expect(find.widgetWithText(ListTile, '花样年华'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '2025-04');
    await tester.pumpAndSettle();
    expect(find.text('1 条记录'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '王家卫');
    await tester.pumpAndSettle();
    expect(find.text('1 条记录'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '导演');
    await tester.pumpAndSettle();
    expect(find.text('1 条记录'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '2024-01');
    await tester.pumpAndSettle();
    expect(find.text('没有找到匹配内容'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

}
