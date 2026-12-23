class Tag {
  final String id;
  final String name;
  final int iconCodePoint;
  final String? parentId;
  final String? templateId;

  const Tag({
    required this.id,
    required this.name,
    required this.iconCodePoint,
    this.parentId,
    this.templateId,
  });

  factory Tag.fromJson(Map<String, dynamic> json) {
    final icon = json['icon'];
    return Tag(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      iconCodePoint: icon is int
          ? icon
          : int.tryParse(icon?.toString() ?? '') ?? 0xe88a,
      parentId: json['parentId']?.toString(),
      templateId: json['templateId']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'icon': iconCodePoint,
    'parentId': parentId,
    if (templateId != null) 'templateId': templateId,
  };
}
