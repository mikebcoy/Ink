class Activity {
  final String id;
  final String name;
  final String description;
  final String? startAt;
  final String? endAt;
  final String? coverImage;
  final String? createdAt;
  final String? updatedAt;

  const Activity({
    required this.id,
    required this.name,
    this.description = '',
    this.startAt,
    this.endAt,
    this.coverImage,
    this.createdAt,
    this.updatedAt,
  });

  factory Activity.fromJson(Map<String, dynamic> json) => Activity(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    description: json['description']?.toString() ?? '',
    startAt: json['startAt']?.toString(),
    endAt: json['endAt']?.toString(),
    coverImage: json['coverImage']?.toString(),
    createdAt: json['createdAt']?.toString(),
    updatedAt: json['updatedAt']?.toString(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    if (startAt != null) 'startAt': startAt,
    if (endAt != null) 'endAt': endAt,
    if (coverImage != null) 'coverImage': coverImage,
    if (createdAt != null) 'createdAt': createdAt,
    if (updatedAt != null) 'updatedAt': updatedAt,
  };
}
