enum EditorItemKind { image, text, date }

class EditorItem {
  const EditorItem({
    required this.id,
    required this.kind,
    required this.pageNumber,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.zIndex,
    this.label = '',
    this.stampAssetId,
    this.filePath,
    this.rotationDegrees = 0,
    this.opacity = 1,
    this.colorValue = 0xFF2D3748,
    this.fontSize = 18,
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.flipX = false,
    this.flipY = false,
  });

  factory EditorItem.fromJson(Map<String, dynamic> json) {
    return EditorItem(
      id: json['id'] as String,
      kind: EditorItemKind.values.byName(json['kind'] as String),
      pageNumber: json['pageNumber'] as int? ?? 1,
      x: (json['x'] as num?)?.toDouble() ?? 0.18,
      y: (json['y'] as num?)?.toDouble() ?? 0.18,
      width: (json['width'] as num?)?.toDouble() ?? 0.28,
      height: (json['height'] as num?)?.toDouble() ?? 0.12,
      zIndex: json['zIndex'] as int? ?? 0,
      label: json['label'] as String? ?? '',
      stampAssetId: json['stampAssetId'] as String?,
      filePath: json['filePath'] as String?,
      rotationDegrees: (json['rotationDegrees'] as num?)?.toDouble() ?? 0,
      opacity: (json['opacity'] as num?)?.toDouble() ?? 1,
      colorValue: json['colorValue'] as int? ?? 0xFF2D3748,
      fontSize: (json['fontSize'] as num?)?.toDouble() ?? 18,
      bold: json['bold'] as bool? ?? false,
      italic: json['italic'] as bool? ?? false,
      underline: json['underline'] as bool? ?? false,
      flipX: json['flipX'] as bool? ?? false,
      flipY: json['flipY'] as bool? ?? false,
    );
  }

  final String id;
  final EditorItemKind kind;
  final int pageNumber;
  final double x;
  final double y;
  final double width;
  final double height;
  final int zIndex;
  final String label;
  final String? stampAssetId;
  final String? filePath;
  final double rotationDegrees;
  final double opacity;
  final int colorValue;
  final double fontSize;
  final bool bold;
  final bool italic;
  final bool underline;
  final bool flipX;
  final bool flipY;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'kind': kind.name,
      'pageNumber': pageNumber,
      'x': x,
      'y': y,
      'width': width,
      'height': height,
      'zIndex': zIndex,
      'label': label,
      'stampAssetId': stampAssetId,
      'filePath': filePath,
      'rotationDegrees': rotationDegrees,
      'opacity': opacity,
      'colorValue': colorValue,
      'fontSize': fontSize,
      'bold': bold,
      'italic': italic,
      'underline': underline,
      'flipX': flipX,
      'flipY': flipY,
    };
  }

  EditorItem copyWith({
    String? id,
    EditorItemKind? kind,
    int? pageNumber,
    double? x,
    double? y,
    double? width,
    double? height,
    int? zIndex,
    String? label,
    String? stampAssetId,
    String? filePath,
    double? rotationDegrees,
    double? opacity,
    int? colorValue,
    double? fontSize,
    bool? bold,
    bool? italic,
    bool? underline,
    bool? flipX,
    bool? flipY,
  }) {
    return EditorItem(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      pageNumber: pageNumber ?? this.pageNumber,
      x: x ?? this.x,
      y: y ?? this.y,
      width: width ?? this.width,
      height: height ?? this.height,
      zIndex: zIndex ?? this.zIndex,
      label: label ?? this.label,
      stampAssetId: stampAssetId ?? this.stampAssetId,
      filePath: filePath ?? this.filePath,
      rotationDegrees: rotationDegrees ?? this.rotationDegrees,
      opacity: opacity ?? this.opacity,
      colorValue: colorValue ?? this.colorValue,
      fontSize: fontSize ?? this.fontSize,
      bold: bold ?? this.bold,
      italic: italic ?? this.italic,
      underline: underline ?? this.underline,
      flipX: flipX ?? this.flipX,
      flipY: flipY ?? this.flipY,
    );
  }
}
