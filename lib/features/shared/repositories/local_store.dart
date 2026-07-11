import 'package:hive/hive.dart';

import '../models/app_settings.dart';
import '../models/document_record.dart';
import '../models/editor_item.dart';
import '../models/stamp_asset.dart';

class LocalStore {
  LocalStore._();

  static final instance = LocalStore._();

  static const stampsBoxName = 'stampdesk_stamps';
  static const documentsBoxName = 'stampdesk_documents';
  static const editorBoxName = 'stampdesk_editor_drafts';
  static const settingsBoxName = 'stampdesk_settings';
  static const settingsKey = 'settings';

  static late Box<dynamic> _stampsBox;
  static late Box<dynamic> _documentsBox;
  static late Box<dynamic> _editorBox;
  static late Box<dynamic> _settingsBox;

  static Future<void> open() async {
    _stampsBox = await Hive.openBox<dynamic>(stampsBoxName);
    _documentsBox = await Hive.openBox<dynamic>(documentsBoxName);
    _editorBox = await Hive.openBox<dynamic>(editorBoxName);
    _settingsBox = await Hive.openBox<dynamic>(settingsBoxName);
  }

  List<StampAsset> getStamps() {
    final stamps = _stampsBox.values
        .whereType<Map<dynamic, dynamic>>()
        .map((json) => StampAsset.fromJson(_stringMap(json)))
        .toList();
    stamps.sort((a, b) {
      final favorite = b.isFavorite.toString().compareTo(a.isFavorite.toString());
      if (favorite != 0) return favorite;
      return (b.usedAt ?? b.createdAt).compareTo(a.usedAt ?? a.createdAt);
    });
    return stamps;
  }

  Future<void> saveStamp(StampAsset stamp) => _stampsBox.put(stamp.id, stamp.toJson());

  Future<void> deleteStamp(String id) => _stampsBox.delete(id);

  StampAsset? getStamp(String id) {
    final value = _stampsBox.get(id);
    if (value is! Map<dynamic, dynamic>) return null;
    return StampAsset.fromJson(_stringMap(value));
  }

  List<DocumentRecord> getDocuments() {
    final documents = _documentsBox.values
        .whereType<Map<dynamic, dynamic>>()
        .map((json) => DocumentRecord.fromJson(_stringMap(json)))
        .toList();
    documents.sort((a, b) {
      final favorite = b.isFavorite.toString().compareTo(a.isFavorite.toString());
      if (favorite != 0) return favorite;
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return documents;
  }

  DocumentRecord? getDocument(String id) {
    final value = _documentsBox.get(id);
    if (value is! Map<dynamic, dynamic>) return null;
    return DocumentRecord.fromJson(_stringMap(value));
  }

  Future<void> saveDocument(DocumentRecord document) {
    return _documentsBox.put(document.id, document.toJson());
  }

  Future<void> deleteDocument(String id) => _documentsBox.delete(id);

  List<EditorItem> getEditorItems(String documentId) {
    final value = _editorBox.get(documentId);
    if (value is! List) return const [];
    return value
        .whereType<Map<dynamic, dynamic>>()
        .map((json) => EditorItem.fromJson(_stringMap(json)))
        .toList()
      ..sort((a, b) => a.zIndex.compareTo(b.zIndex));
  }

  Future<void> saveEditorItems(String documentId, List<EditorItem> items) {
    return _editorBox.put(documentId, items.map((item) => item.toJson()).toList());
  }

  Future<void> deleteEditorItems(String documentId) => _editorBox.delete(documentId);

  AppSettings getSettings() {
    final value = _settingsBox.get(settingsKey);
    if (value is! Map<dynamic, dynamic>) {
      return AppSettings.defaults();
    }
    return AppSettings.fromJson(_stringMap(value));
  }

  Future<void> saveSettings(AppSettings settings) {
    return _settingsBox.put(settingsKey, settings.toJson());
  }

  Map<String, dynamic> exportData() {
    return {
      'version': 1,
      'settings': getSettings().toJson(),
      'stamps': _stampsBox.values.whereType<Map<dynamic, dynamic>>().map(_stringMap).toList(),
      'documents': _documentsBox.values.whereType<Map<dynamic, dynamic>>().map(_stringMap).toList(),
      'editorDrafts': _editorBox.toMap().map(
            (key, value) => MapEntry(
              key.toString(),
              value is List
                  ? value.whereType<Map<dynamic, dynamic>>().map(_stringMap).toList()
                  : <Map<String, dynamic>>[],
            ),
          ),
    };
  }

  Future<void> importData(Map<String, dynamic> data) async {
    final settings = data['settings'];
    if (settings is Map) {
      await saveSettings(AppSettings.fromJson(_stringMap(settings)));
    }

    final stamps = data['stamps'];
    if (stamps is List) {
      for (final value in stamps.whereType<Map>()) {
        final stamp = StampAsset.fromJson(_stringMap(value));
        await saveStamp(stamp);
      }
    }

    final documents = data['documents'];
    if (documents is List) {
      for (final value in documents.whereType<Map>()) {
        final document = DocumentRecord.fromJson(_stringMap(value));
        await saveDocument(document);
      }
    }

    final editorDrafts = data['editorDrafts'];
    if (editorDrafts is Map) {
      for (final entry in editorDrafts.entries) {
        final value = entry.value;
        if (value is List) {
          final items = value
              .whereType<Map>()
              .map((json) => EditorItem.fromJson(_stringMap(json)).toJson())
              .toList();
          await _editorBox.put(entry.key.toString(), items);
        }
      }
    }
  }

  static Map<String, dynamic> _stringMap(Map<dynamic, dynamic> input) {
    return input.map((key, value) => MapEntry(key.toString(), value));
  }
}
