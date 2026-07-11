class DocumentRecord {
  const DocumentRecord({
    required this.id,
    required this.name,
    required this.originalPath,
    required this.localPath,
    required this.sourceType,
    required this.pageCount,
    required this.createdAt,
    required this.updatedAt,
    this.exportedPath,
    this.isFavorite = false,
  });

  factory DocumentRecord.fromJson(Map<String, dynamic> json) {
    return DocumentRecord(
      id: json['id'] as String,
      name: json['name'] as String,
      originalPath: json['originalPath'] as String,
      localPath: json['localPath'] as String,
      sourceType: json['sourceType'] as String? ?? 'pdf',
      pageCount: json['pageCount'] as int? ?? 1,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
      exportedPath: json['exportedPath'] as String?,
      isFavorite: json['isFavorite'] as bool? ?? false,
    );
  }

  final String id;
  final String name;
  final String originalPath;
  final String localPath;
  final String sourceType;
  final int pageCount;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? exportedPath;
  final bool isFavorite;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'originalPath': originalPath,
      'localPath': localPath,
      'sourceType': sourceType,
      'pageCount': pageCount,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'exportedPath': exportedPath,
      'isFavorite': isFavorite,
    };
  }

  DocumentRecord copyWith({
    String? id,
    String? name,
    String? originalPath,
    String? localPath,
    String? sourceType,
    int? pageCount,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? exportedPath,
    bool? clearExportedPath,
    bool? isFavorite,
  }) {
    return DocumentRecord(
      id: id ?? this.id,
      name: name ?? this.name,
      originalPath: originalPath ?? this.originalPath,
      localPath: localPath ?? this.localPath,
      sourceType: sourceType ?? this.sourceType,
      pageCount: pageCount ?? this.pageCount,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      exportedPath: clearExportedPath == true ? null : exportedPath ?? this.exportedPath,
      isFavorite: isFavorite ?? this.isFavorite,
    );
  }
}
