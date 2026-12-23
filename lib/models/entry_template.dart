const String entryTemplateProtocol = 'ink.template';
const int entryTemplateVersion = 1;

const Set<String> supportedTemplateFieldTypes = {
  'text',
  'multiline',
  'number',
  'date',
  'boolean',
  'singleChoice',
  'multiChoice',
  'rating',
  'url',
};

class EntryTemplate {
  final String id;
  final String name;
  final String description;
  final List<Map<String, dynamic>> fields;
  final String layout;

  const EntryTemplate({
    required this.id,
    required this.name,
    this.description = '',
    this.fields = const [],
    this.layout = 'stacked',
  });

  factory EntryTemplate.fromJson(Map<String, dynamic> json) {
    if (json['protocol'] != entryTemplateProtocol) {
      throw const FormatException('不是 Ink 条目模板。');
    }
    if (json['version'] != entryTemplateVersion) {
      throw FormatException('不支持模板版本 ${json['version']}。');
    }

    final rawFields = json['fields'];
    if (rawFields is! List) {
      throw const FormatException('模板 fields 必须是数组。');
    }

    final fieldIds = <String>{};
    final fields = <Map<String, dynamic>>[];
    for (final rawField in rawFields) {
      if (rawField is! Map) {
        throw const FormatException('模板包含无效字段定义。');
      }
      final field = Map<String, dynamic>.from(rawField);
      final id = field['id']?.toString().trim() ?? '';
      final label = field['label']?.toString().trim() ?? '';
      final type = field['type']?.toString() ?? '';
      if (id.isEmpty ||
          label.isEmpty ||
          !supportedTemplateFieldTypes.contains(type)) {
        throw FormatException('模板字段 "$label" 缺少有效 id、名称或受支持的类型。');
      }
      if (!fieldIds.add(id)) {
        throw FormatException('模板字段 id 重复：$id');
      }
      if ((type == 'singleChoice' || type == 'multiChoice') &&
          (field['options'] is! List || (field['options'] as List).isEmpty)) {
        throw FormatException('选择字段 "$label" 至少需要一个选项。');
      }
      fields.add(field);
    }

    final layout =
        (json['presentation'] as Map?)?['layout']?.toString() ?? 'stacked';
    if (layout != 'stacked' && layout != 'compact') {
      throw FormatException('不支持模板布局：$layout');
    }
    final id = json['id']?.toString().trim() ?? '';
    final name = json['name']?.toString().trim() ?? '';
    if (id.isEmpty || name.isEmpty) {
      throw const FormatException('模板必须包含 id 和 name。');
    }

    return EntryTemplate(
      id: id,
      name: name,
      description: json['description']?.toString() ?? '',
      fields: fields,
      layout: layout,
    );
  }

  factory EntryTemplate.fromStorage(Map<String, dynamic> json) =>
      EntryTemplate.fromJson({
        ...json,
        'protocol': entryTemplateProtocol,
        'version': entryTemplateVersion,
      });

  Map<String, dynamic> toJson() => {
    'protocol': entryTemplateProtocol,
    'version': entryTemplateVersion,
    'id': id,
    'name': name,
    'description': description,
    'fields': fields,
    'presentation': {'layout': layout},
  };
}
