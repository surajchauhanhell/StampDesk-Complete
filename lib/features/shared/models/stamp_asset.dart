class StampAsset {
  const StampAsset({
    required this.id,
    required this.name,
    required this.category,
    required this.filePath,
    required this.createdAt,
    this.usedAt,
    this.isFavorite = false,
  });

  factory StampAsset.fromJson(Map<String, dynamic> json) {
    return StampAsset(
      id: json['id'] as String,
      name: json['name'] as String,
      category: json['category'] as String? ?? 'Custom',
      filePath: json['filePath'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      usedAt: json['usedAt'] == null ? null : DateTime.parse(json['usedAt'] as String),
      isFavorite: json['isFavorite'] as bool? ?? false,
    );
  }

  final String id;
  final String name;
  final String category;
  final String filePath;
  final DateTime createdAt;
  final DateTime? usedAt;
  final bool isFavorite;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'category': category,
      'filePath': filePath,
      'createdAt': createdAt.toIso8601String(),
      'usedAt': usedAt?.toIso8601String(),
      'isFavorite': isFavorite,
    };
  }

  StampAsset copyWith({
    String? id,
    String? name,
    String? category,
    String? filePath,
    DateTime? createdAt,
    DateTime? usedAt,
    bool? clearUsedAt,
    bool? isFavorite,
  }) {
    return StampAsset(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      filePath: filePath ?? this.filePath,
      createdAt: createdAt ?? this.createdAt,
      usedAt: clearUsedAt == true ? null : usedAt ?? this.usedAt,
      isFavorite: isFavorite ?? this.isFavorite,
    );
  }
}
