import 'entry_template.dart';

const String builtinMovieTemplateId = 'builtin-movie-v1';
const String builtinBookTemplateId = 'builtin-book-v1';
const String builtinMediaTemplateId = 'builtin-media-v1';
const String builtinMusicTemplateId = 'builtin-music-v1';
const String builtinTravelTemplateId = 'builtin-travel-v1';
const String builtinFoodTemplateId = 'builtin-food-v1';
const String builtinPodcastTemplateId = 'builtin-podcast-v1';

const List<EntryTemplate> builtInTemplates = [
  EntryTemplate(
    id: builtinMovieTemplateId,
    name: '电影',
    description: '添加海报、观影信息和个人感受。',
    fields: [
      {'id': 'original_title', 'label': '原始片名', 'type': 'text'},
      {'id': 'release_date', 'label': '上映日期', 'type': 'date'},
      {'id': 'external_rating', 'label': '评分', 'type': 'number'},
      {'id': 'summary', 'label': '简介', 'type': 'multiline'},
      {'id': 'watched_on', 'label': '观看日期', 'type': 'date'},
      {'id': 'personal_rating', 'label': '我的评分', 'type': 'rating'},
      {'id': 'review', 'label': '观后感', 'type': 'multiline'},
    ],
  ),
  EntryTemplate(
    id: builtinBookTemplateId,
    name: '书籍',
    description: '记录作者、阅读进度和读后感。',
    fields: [
      {'id': 'author', 'label': '作者', 'type': 'text'},
      {'id': 'translator', 'label': '译者', 'type': 'text'},
      {'id': 'publisher', 'label': '出版社', 'type': 'text'},
      {'id': 'isbn', 'label': 'ISBN', 'type': 'text'},
      {'id': 'page_count', 'label': '页数', 'type': 'number'},
      {'id': 'started_on', 'label': '开始阅读', 'type': 'date'},
      {'id': 'finished_on', 'label': '读完日期', 'type': 'date'},
      {'id': 'personal_rating', 'label': '我的评分', 'type': 'rating'},
      {'id': 'review', 'label': '读后感', 'type': 'multiline'},
    ],
  ),
  EntryTemplate(
    id: builtinMediaTemplateId,
    name: '游戏 / 软件',
    description: '记录平台、版本、游玩或使用体验。',
    fields: [
      {'id': 'developer', 'label': '开发者', 'type': 'text'},
      {'id': 'platform', 'label': '平台 / 设备', 'type': 'text'},
      {'id': 'version', 'label': '版本', 'type': 'text'},
      {'id': 'started_on', 'label': '开始使用', 'type': 'date'},
      {'id': 'finished_on', 'label': '完成日期', 'type': 'date'},
      {'id': 'personal_rating', 'label': '我的评分', 'type': 'rating'},
      {'id': 'review', 'label': '使用感受', 'type': 'multiline'},
    ],
  ),
  EntryTemplate(
    id: builtinMusicTemplateId,
    name: '音乐',
    description: '记录歌曲、专辑、现场与聆听感受。',
    fields: [
      {'id': 'artist', 'label': '艺术家 / 乐队', 'type': 'text'},
      {'id': 'album', 'label': '专辑', 'type': 'text'},
      {'id': 'track', 'label': '曲目', 'type': 'text'},
      {'id': 'genre', 'label': '风格', 'type': 'text'},
      {'id': 'listened_on', 'label': '聆听日期', 'type': 'date'},
      {'id': 'personal_rating', 'label': '我的评分', 'type': 'rating'},
      {'id': 'review', 'label': '聆听笔记', 'type': 'multiline'},
    ],
  ),
  EntryTemplate(
    id: builtinTravelTemplateId,
    name: '旅行',
    description: '整理行程、地点和旅途见闻。',
    fields: [
      {'id': 'destination', 'label': '目的地', 'type': 'text'},
      {'id': 'companions', 'label': '同行者', 'type': 'text'},
      {'id': 'started_on', 'label': '出发日期', 'type': 'date'},
      {'id': 'finished_on', 'label': '结束日期', 'type': 'date'},
      {'id': 'highlights', 'label': '行程亮点', 'type': 'multiline'},
      {'id': 'review', 'label': '旅途记录', 'type': 'multiline'},
    ],
  ),
  EntryTemplate(
    id: builtinFoodTemplateId,
    name: '餐饮',
    description: '记录餐厅、菜品和用餐体验。',
    fields: [
      {'id': 'restaurant', 'label': '餐厅', 'type': 'text'},
      {'id': 'dish', 'label': '菜品', 'type': 'text'},
      {'id': 'cuisine', 'label': '菜系', 'type': 'text'},
      {'id': 'price', 'label': '人均消费', 'type': 'number'},
      {'id': 'personal_rating', 'label': '我的评分', 'type': 'rating'},
      {'id': 'review', 'label': '用餐感受', 'type': 'multiline'},
    ],
  ),
  EntryTemplate(
    id: builtinPodcastTemplateId,
    name: '播客',
    description: '保存节目、主播和值得回听的内容。',
    fields: [
      {'id': 'podcast', 'label': '节目名称', 'type': 'text'},
      {'id': 'host', 'label': '主播', 'type': 'text'},
      {'id': 'episode', 'label': '单集 / 主题', 'type': 'text'},
      {'id': 'duration', 'label': '时长（分钟）', 'type': 'number'},
      {'id': 'listened_on', 'label': '收听日期', 'type': 'date'},
      {'id': 'notes', 'label': '摘录与笔记', 'type': 'multiline'},
    ],
  ),
];

List<Map<String, dynamic>> defaultTemplateData() =>
    builtInTemplates.map((template) => template.toJson()).toList();
