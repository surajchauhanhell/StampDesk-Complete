import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/file_service.dart';
import '../../../core/services/pdf_export_service.dart';
import '../models/app_settings.dart';
import '../models/document_record.dart';
import '../models/editor_item.dart';
import '../models/stamp_asset.dart';
import '../repositories/local_store.dart';

final globalEventController = StreamController<String>.broadcast();

final localStoreProvider = Provider<LocalStore>((ref) => LocalStore.instance);
final fileServiceProvider = Provider<FileService>((ref) => FileService());
final pdfExportServiceProvider = Provider<PdfExportService>((ref) {
  return PdfExportService(ref.watch(fileServiceProvider));
});

final settingsControllerProvider = NotifierProvider<SettingsController, AppSettings>(
  SettingsController.new,
);

class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.read(localStoreProvider).getSettings();

  Future<void> update(AppSettings settings) async {
    state = settings;
    await ref.read(localStoreProvider).saveSettings(settings);
  }

  Future<void> completeOnboarding() => update(state.copyWith(onboardingComplete: true));

  Future<void> toggleDarkMode(bool value) => update(state.copyWith(darkMode: value));

  Future<void> setDateEnabled(bool value) => update(state.copyWith(addCurrentDate: value));

  Future<void> setDateFormat(String value) => update(state.copyWith(dateFormat: value));

  Future<void> setDateFontSize(double value) => update(state.copyWith(dateFontSize: value));

  Future<void> setDateColor(int value) => update(state.copyWith(dateColorValue: value));
}

final stampsControllerProvider = NotifierProvider<StampsController, List<StampAsset>>(
  StampsController.new,
);

class StampsController extends Notifier<List<StampAsset>> {
  @override
  List<StampAsset> build() => ref.read(localStoreProvider).getStamps();

  Future<StampAsset?> importStamp(String category) async {
    final stamp = await ref.read(fileServiceProvider).pickStampImage(category: category);
    if (stamp == null) return null;
    await ref.read(localStoreProvider).saveStamp(stamp);
    state = ref.read(localStoreProvider).getStamps();
    return stamp;
  }

  Future<void> saveSignature(StampAsset stamp) async {
    await ref.read(localStoreProvider).saveStamp(stamp);
    state = ref.read(localStoreProvider).getStamps();
  }

  Future<void> delete(String id) async {
    final stamp = ref.read(localStoreProvider).getStamp(id);
    await ref.read(localStoreProvider).deleteStamp(id);
    if (stamp != null && File(stamp.filePath).existsSync()) {
      await File(stamp.filePath).delete();
    }
    state = ref.read(localStoreProvider).getStamps();
  }

  Future<void> toggleFavorite(String id) async {
    final stamp = ref.read(localStoreProvider).getStamp(id);
    if (stamp == null) return;
    await ref.read(localStoreProvider).saveStamp(stamp.copyWith(isFavorite: !stamp.isFavorite));
    state = ref.read(localStoreProvider).getStamps();
  }

  Future<void> markUsed(String id) async {
    final stamp = ref.read(localStoreProvider).getStamp(id);
    if (stamp == null) return;
    await ref.read(localStoreProvider).saveStamp(stamp.copyWith(usedAt: DateTime.now()));
    state = ref.read(localStoreProvider).getStamps();
  }
}

final documentsControllerProvider = NotifierProvider<DocumentsController, List<DocumentRecord>>(
  DocumentsController.new,
);

class DocumentsController extends Notifier<List<DocumentRecord>> {
  @override
  List<DocumentRecord> build() => ref.read(localStoreProvider).getDocuments();

  Future<DocumentRecord?> importPdf() async {
    final record = await ref.read(fileServiceProvider).pickPdf();
    if (record == null) return null;
    await ref.read(localStoreProvider).saveDocument(record);
    state = ref.read(localStoreProvider).getDocuments();
    return record;
  }

  Future<DocumentRecord?> importDocx() async {
    final record = await ref.read(fileServiceProvider).pickDocx();
    if (record == null) return null;
    await ref.read(localStoreProvider).saveDocument(record);
    state = ref.read(localStoreProvider).getDocuments();
    return record;
  }

  Future<DocumentRecord?> importImage() async {
    final record = await ref.read(fileServiceProvider).pickImage();
    if (record == null) return null;
    await ref.read(localStoreProvider).saveDocument(record);
    state = ref.read(localStoreProvider).getDocuments();
    return record;
  }

  Future<DocumentRecord?> importFile(String path) async {
    final record = await ref.read(fileServiceProvider).importFile(path);
    if (record == null) return null;
    await ref.read(localStoreProvider).saveDocument(record);
    state = ref.read(localStoreProvider).getDocuments();
    return record;
  }

  Future<DocumentRecord?> duplicate(DocumentRecord source) async {
    final record = await ref.read(fileServiceProvider).duplicateDocument(source);
    await ref.read(localStoreProvider).saveDocument(record);
    final items = ref.read(localStoreProvider).getEditorItems(source.id);
    await ref.read(localStoreProvider).saveEditorItems(record.id, items);
    state = ref.read(localStoreProvider).getDocuments();
    return record;
  }

  Future<void> delete(String id) async {
    final document = ref.read(localStoreProvider).getDocument(id);
    await ref.read(localStoreProvider).deleteDocument(id);
    await ref.read(localStoreProvider).deleteEditorItems(id);
    if (document != null && File(document.localPath).existsSync()) {
      await File(document.localPath).delete();
    }
    state = ref.read(localStoreProvider).getDocuments();
  }

  Future<void> rename(String id, String name) async {
    final document = ref.read(localStoreProvider).getDocument(id);
    if (document == null) return;
    await ref.read(localStoreProvider).saveDocument(
          document.copyWith(name: name.trim(), updatedAt: DateTime.now()),
        );
    state = ref.read(localStoreProvider).getDocuments();
  }

  Future<void> toggleFavorite(String id) async {
    final document = ref.read(localStoreProvider).getDocument(id);
    if (document == null) return;
    await ref.read(localStoreProvider).saveDocument(
          document.copyWith(isFavorite: !document.isFavorite, updatedAt: DateTime.now()),
        );
    state = ref.read(localStoreProvider).getDocuments();
  }

  Future<void> markExported(String id, String path) async {
    final document = ref.read(localStoreProvider).getDocument(id);
    if (document == null) return;
    await ref.read(localStoreProvider).saveDocument(
          document.copyWith(exportedPath: path, updatedAt: DateTime.now()),
        );
    state = ref.read(localStoreProvider).getDocuments();
  }
}

final editorItemsProvider = NotifierProvider.family<EditorItemsController, List<EditorItem>, String>(
  EditorItemsController.new,
);

class EditorItemsController extends Notifier<List<EditorItem>> {
  EditorItemsController(this.documentId);

  final String documentId;

  @override
  List<EditorItem> build() => ref.read(localStoreProvider).getEditorItems(documentId);

  Future<void> setItems(List<EditorItem> items) async {
    state = items..sort((a, b) => a.zIndex.compareTo(b.zIndex));
    await ref.read(localStoreProvider).saveEditorItems(documentId, state);
  }

  Future<void> add(EditorItem item) => setItems([...state, item]);

  Future<void> updateItem(EditorItem item) {
    return setItems([for (final current in state) current.id == item.id ? item : current]);
  }

  Future<void> delete(String id) {
    return setItems(state.where((item) => item.id != id).toList());
  }

  Future<void> duplicate(String id) async {
    final item = state.where((candidate) => candidate.id == id).firstOrNull;
    if (item == null) return;
    final copy = item.copyWith(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      x: (item.x + 0.04).clamp(0, 0.92),
      y: (item.y + 0.04).clamp(0, 0.92),
      zIndex: _nextZ(),
    );
    await add(copy);
  }

  Future<void> copyToAllPages(EditorItem item, int pageCount) async {
    final copies = [
      ...state.where((candidate) => candidate.id != item.id),
      for (var page = 1; page <= pageCount; page++)
        item.copyWith(
          id: '${item.id}_p$page',
          pageNumber: page,
          zIndex: _nextZ() + page,
        ),
    ];
    await setItems(copies);
  }

  Future<void> bringForward(String id) async {
    final item = state.where((candidate) => candidate.id == id).firstOrNull;
    if (item == null) return;
    await updateItem(item.copyWith(zIndex: _nextZ()));
  }

  Future<void> sendBackward(String id) async {
    final item = state.where((candidate) => candidate.id == id).firstOrNull;
    if (item == null) return;
    await updateItem(item.copyWith(zIndex: 0));
  }

  int _nextZ() {
    if (state.isEmpty) return 1;
    return state.map((item) => item.zIndex).reduce((a, b) => a > b ? a : b) + 1;
  }
}
