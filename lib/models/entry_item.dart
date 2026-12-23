class EntryItem {
  final String id;
  final String title;
  final String time;
  final String place;
  final String detail;
  final List<String> images;
  final List<String> labelIds;
  final List<String> activityIds;
  final Map<String, dynamic> customFields;

  const EntryItem({
    required this.id,
    required this.title,
    required this.time,
    required this.place,
    required this.detail,
    required this.images,
    required this.labelIds,
    required this.activityIds,
    required this.customFields,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'time': time,
    'place': place,
    'detail': detail,
    'images': images,
    'labelIds': labelIds,
    'activityIds': activityIds,
    'customFields': customFields,
  };

  static EntryItem fromJson(Map<String, dynamic> json) => EntryItem(
    id: json['id']?.toString() ?? '',
    title: json['title']?.toString() ?? '',
    time: json['time']?.toString() ?? '',
    place: json['place']?.toString() ?? '',
    detail: json['detail']?.toString() ?? '',
    images:
        (json['images'] as List<dynamic>?)
            ?.map((image) => image.toString())
            .toList() ??
        const [],
    labelIds:
        (json['labelIds'] as List<dynamic>?)
            ?.map((id) => id.toString())
            .toList() ??
        const [],
    activityIds:
        (json['activityIds'] as List<dynamic>?)
            ?.map((id) => id.toString())
            .toList() ??
        const [],
    customFields: json['customFields'] is Map
        ? Map<String, dynamic>.from(json['customFields'] as Map)
        : const {},
  );
}
