import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:window_manager/window_manager.dart';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/snackbars.dart';
import '../../../core/widgets/adaptive_scaffold.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/glass_panel.dart';
import '../../shared/models/document_record.dart';
import '../../shared/models/editor_item.dart';
import '../../shared/models/stamp_asset.dart';
import '../../shared/providers/app_providers.dart';

class PdfEditorScreen extends ConsumerStatefulWidget {
  const PdfEditorScreen({super.key, required this.documentId});

  final String documentId;

  @override
  ConsumerState<PdfEditorScreen> createState() => _PdfEditorScreenState();
}

enum EditorTool { none, stamp, text, image, date, signature, shape }

class _PdfEditorScreenState extends ConsumerState<PdfEditorScreen> with WindowListener {
  late final PdfViewerController _pdfController;
  final _undoStack = <List<EditorItem>>[];
  final _redoStack = <List<EditorItem>>[];
  int _pageNumber = 1;
  String? _selectedId;
  EditorTool _currentTool = EditorTool.none;
  EditorItem? _gestureBase;
  Offset? _gestureStart;
  bool _hasUnsavedChanges = false;
  StreamSubscription<String>? _eventSub;

  @override
  void initState() {
    super.initState();
    _pdfController = PdfViewerController();
    windowManager.addListener(this);
    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
      windowManager.setPreventClose(true);
    }
    _eventSub = globalEventController.stream.listen((event) {
      if (!mounted) return;
      if (event == 'save') _handleSave();
      if (event == 'save_as') _handleSaveAs();
      if (event == 'export') context.go('/editor/${widget.documentId}/export');
    });
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    windowManager.removeListener(this);
    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
      windowManager.setPreventClose(false);
      windowManager.setTitle('StampDesk');
    }
    _pdfController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    final document = _document(ref.read(documentsControllerProvider));
    if (document == null) return;
    
    // Save locally
    showAppSnackBar(context, 'Draft saved locally');
    setState(() => _hasUnsavedChanges = false);
    
    // Overwrite original if it exists
    if (document.originalPath != null && File(document.originalPath!).existsSync()) {
      try {
        final path = await ref.read(pdfExportServiceProvider).exportStampedPdf(
          documentRecord: document,
          items: ref.read(editorItemsProvider(document.id)),
          settings: ref.read(settingsControllerProvider),
          fileName: null,
        );
        if (path != null) {
           await File(path).copy(document.originalPath!);
           showAppSnackBar(context, 'Saved to ${document.originalPath}');
        }
      } catch (e) {
        showAppSnackBar(context, 'Save failed: $e');
      }
    } else {
      _handleSaveAs();
    }
  }

  Future<void> _handleSaveAs() async {
    final document = _document(ref.read(documentsControllerProvider));
    if (document == null) return;
    
    try {
      final path = await ref.read(pdfExportServiceProvider).exportStampedPdf(
        documentRecord: document,
        items: ref.read(editorItemsProvider(document.id)),
        settings: ref.read(settingsControllerProvider),
        fileName: document.name,
      );
      if (path != null) {
        showAppSnackBar(context, 'Saved to $path');
        setState(() => _hasUnsavedChanges = false);
      }
    } catch (e) {
      showAppSnackBar(context, 'Save As failed: $e');
    }
  }

  @override
  void onWindowClose() async {
    if (!_hasUnsavedChanges) {
      windowManager.destroy();
      return;
    }
    final shouldClose = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Unsaved Changes'),
        content: const Text('Do you want to save the changes before closing?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, 'cancel'), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, 'no'), child: const Text("Don't Save")),
          FilledButton(onPressed: () => Navigator.pop(context, 'yes'), child: const Text('Save')),
        ],
      ),
    );
    if (shouldClose == 'yes') {
      await _handleSave();
      windowManager.destroy();
    } else if (shouldClose == 'no') {
      windowManager.destroy();
    }
  }

  @override
  Widget build(BuildContext context) {
    final document = _document(ref.watch(documentsControllerProvider));
    if (document == null) {
      if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
        windowManager.setTitle('StampDesk');
      }
      return const AdaptiveScaffold(
        title: Text('PDF Editor'),
        body: EmptyState(
          icon: Icons.error_outline_rounded,
          title: 'Document not found',
          message: 'The local record for this file is missing.',
        ),
      );
    }
    
    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
      windowManager.setTitle('StampDesk - ${document.name}');
    }

    final items = ref.watch(editorItemsProvider(document.id));
    final selected = _selectedItem(items);

    return AdaptiveScaffold(
      leading: IconButton(
        tooltip: 'Back',
        onPressed: () => context.go('/documents'),
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(document.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(
              'Page $_pageNumber of ${document.pageCount}',
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Undo',
            onPressed: _undoStack.isEmpty ? null : () => _undo(document.id),
            icon: const Icon(Icons.undo_rounded),
          ),
          IconButton(
            tooltip: 'Redo',
            onPressed: _redoStack.isEmpty ? null : () => _redo(document.id),
            icon: const Icon(Icons.redo_rounded),
          ),
          IconButton(
            tooltip: 'Save draft',
            onPressed: () => showAppSnackBar(context, 'Draft saved locally'),
            icon: const Icon(Icons.save_rounded),
          ),
          IconButton.filled(
            tooltip: 'Export',
            onPressed: () => context.go('/editor/${document.id}/export'),
            icon: const Icon(Icons.ios_share_rounded),
          ),
          const SizedBox(width: 8),
        ],
        body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 960;
            final viewer = _EditorViewer(
              document: document,
              controller: _pdfController,
              pageNumber: _pageNumber,
              items: items.where((item) => item.pageNumber == _pageNumber).toList(),
              selectedId: _selectedId,
              onPageChanged: (page) => setState(() => _pageNumber = page),
              onSelect: (id) {
                setState(() {
                  _selectedId = id;
                  if (id != null) {
                    final item = items.firstWhere((i) => i.id == id);
                    _currentTool = switch (item.kind) {
                      EditorItemKind.image => item.stampAssetId != null ? EditorTool.stamp : EditorTool.image,
                      EditorItemKind.text => EditorTool.text,
                      EditorItemKind.date => EditorTool.date,
                    };
                  }
                });
              },
              onGestureStart: (item, point) => _beginItemGesture(document.id, item, point),
              onGestureUpdate: (item, details, size) => _updateItemGesture(document.id, item, details, size),
              onLongPress: (item, position) => _showItemMenu(context, document, item, position),
            );

            if (wide) {
              return Row(
                children: [
                  _PageRail(
                    pageCount: document.pageCount,
                    selectedPage: _pageNumber,
                    onSelect: (page) {
                      _pdfController.jumpToPage(page);
                      setState(() => _pageNumber = page);
                    },
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(child: viewer),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    child: _currentTool != EditorTool.none
                        ? Row(
                            children: [
                              const VerticalDivider(width: 1),
                              SizedBox(
                                width: 320,
                                child: _ToolPanel(
                                  document: document,
                                  pageNumber: _pageNumber,
                                  currentTool: _currentTool,
                                  selectedItem: selected,
                                  onClose: () => setState(() {
                                    _currentTool = EditorTool.none;
                                    _selectedId = null;
                                  }),
                                  onAddItem: (item) {
                                    _commit(document.id, [...ref.read(editorItemsProvider(document.id)), item]);
                                    setState(() => _selectedId = item.id);
                                  },
                                  onUpdateItem: (item) => _updateItem(document.id, item, record: false),
                                  onDuplicate: () => selected != null ? _duplicateItem(document.id, selected.id) : null,
                                  onDelete: () => selected != null ? _deleteItem(document.id, selected.id) : null,
                                  onBringForward: () => selected != null ? _bringForward(document.id, selected.id) : null,
                                  onSendBackward: () => selected != null ? _sendBackward(document.id, selected.id) : null,
                                  onCopyAllPages: () => selected != null ? _copyToAllPages(document, selected) : null,
                                ),
                              ),
                            ],
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              );
            }

            return Stack(
              children: [
                Column(
                  children: [
                    Expanded(child: viewer),
                    _PageStrip(
                      pageCount: document.pageCount,
                      selectedPage: _pageNumber,
                      onSelect: (page) {
                        _pdfController.jumpToPage(page);
                        setState(() => _pageNumber = page);
                      },
                    ),
                  ],
                ),
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  left: 0,
                  right: 0,
                  bottom: _currentTool != EditorTool.none ? 0 : -400,
                  child: SizedBox(
                    height: 320,
                    child: _ToolPanel(
                      document: document,
                      pageNumber: _pageNumber,
                      currentTool: _currentTool,
                      selectedItem: selected,
                      compact: true,
                      onClose: () => setState(() {
                        _currentTool = EditorTool.none;
                        _selectedId = null;
                      }),
                      onAddItem: (item) {
                        _commit(document.id, [...ref.read(editorItemsProvider(document.id)), item]);
                        setState(() => _selectedId = item.id);
                      },
                      onUpdateItem: (item) => _updateItem(document.id, item, record: false),
                      onDuplicate: () => selected != null ? _duplicateItem(document.id, selected.id) : null,
                      onDelete: () => selected != null ? _deleteItem(document.id, selected.id) : null,
                      onBringForward: () => selected != null ? _bringForward(document.id, selected.id) : null,
                      onSendBackward: () => selected != null ? _sendBackward(document.id, selected.id) : null,
                      onCopyAllPages: () => selected != null ? _copyToAllPages(document, selected) : null,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
      bottomNavigationBar: _EditorActions(
        currentTool: _currentTool,
        onSelectTool: (tool) {
          setState(() {
            _currentTool = tool;
            _selectedId = null;
          });
        },
        canUndo: _undoStack.isNotEmpty,
        canRedo: _redoStack.isNotEmpty,
        onUndo: () => _undo(document.id),
        onRedo: () => _redo(document.id),
        onSave: () => showAppSnackBar(context, 'Draft saved locally'),
      ),
    );
  }

  DocumentRecord? _document(List<DocumentRecord> documents) {
    for (final document in documents) {
      if (document.id == widget.documentId) return document;
    }
    return null;
  }

  EditorItem? _selectedItem(List<EditorItem> items) {
    final id = _selectedId;
    if (id == null) return null;
    for (final item in items) {
      if (item.id == id) return item;
    }
    return null;
  }

  Future<void> _commit(String documentId, List<EditorItem> next, {bool record = true}) async {
    final current = ref.read(editorItemsProvider(documentId));
    if (record) {
      _undoStack.add(List<EditorItem>.from(current));
      _redoStack.clear();
    }
    await ref.read(editorItemsProvider(documentId).notifier).setItems(next);
    if (mounted) {
      setState(() => _hasUnsavedChanges = true);
    }
  }

  Future<void> _updateItem(String documentId, EditorItem item, {bool record = true}) {
    final items = ref.read(editorItemsProvider(documentId));
    return _commit(
      documentId,
      [for (final current in items) current.id == item.id ? item : current],
      record: record,
    );
  }

  void _beginItemGesture(String documentId, EditorItem item, Offset point) {
    _gestureBase = item;
    _gestureStart = point;
    _undoStack.add(List<EditorItem>.from(ref.read(editorItemsProvider(documentId))));
    _redoStack.clear();
  }

  void _updateItemGesture(String documentId, EditorItem item, ScaleUpdateDetails details, Size size) {
    final base = _gestureBase;
    final start = _gestureStart;
    if (base == null || start == null) return;

    final delta = details.focalPoint - start;
    final width = (base.width * details.scale).clamp(0.06, 0.9).toDouble();
    final height = (base.height * details.scale).clamp(0.04, 0.9).toDouble();
    final updated = base.copyWith(
      x: (base.x + delta.dx / size.width).clamp(0, 1 - width).toDouble(),
      y: (base.y + delta.dy / size.height).clamp(0, 1 - height).toDouble(),
      width: width,
      height: height,
      rotationDegrees: base.rotationDegrees + details.rotation * 180 / math.pi,
    );
    _updateItem(documentId, updated, record: false);
  }

  Future<void> _undo(String documentId) async {
    if (_undoStack.isEmpty) return;
    final current = ref.read(editorItemsProvider(documentId));
    final previous = _undoStack.removeLast();
    _redoStack.add(List<EditorItem>.from(current));
    await ref.read(editorItemsProvider(documentId).notifier).setItems(previous);
    setState(() {});
  }

  Future<void> _redo(String documentId) async {
    if (_redoStack.isEmpty) return;
    final current = ref.read(editorItemsProvider(documentId));
    final next = _redoStack.removeLast();
    _undoStack.add(List<EditorItem>.from(current));
    await ref.read(editorItemsProvider(documentId).notifier).setItems(next);
    setState(() {});
  }

  Future<void> _showItemMenu(BuildContext context, DocumentRecord document, EditorItem item, Offset position) async {
    final selected = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(position.dx, position.dy, position.dx, position.dy),
      items: const [
        PopupMenuItem(value: 'duplicate', child: Text('Duplicate')),
        PopupMenuItem(value: 'forward', child: Text('Bring forward')),
        PopupMenuItem(value: 'backward', child: Text('Send backward')),
        PopupMenuItem(value: 'all', child: Text('Copy to all pages')),
        PopupMenuDivider(),
        PopupMenuItem(value: 'delete', child: Text('Delete')),
      ],
    );
    switch (selected) {
      case 'duplicate':
        await _duplicateItem(document.id, item.id);
      case 'forward':
        await _bringForward(document.id, item.id);
      case 'backward':
        await _sendBackward(document.id, item.id);
      case 'all':
        await _copyToAllPages(document, item);
      case 'delete':
        await _deleteItem(document.id, item.id);
    }
  }

  Future<void> _duplicateItem(String documentId, String id) async {
    final items = ref.read(editorItemsProvider(documentId));
    final item = _findItem(items, id);
    if (item == null) return;
    final copy = item.copyWith(
      id: _newId(),
      x: (item.x + 0.04).clamp(0, 0.92).toDouble(),
      y: (item.y + 0.04).clamp(0, 0.92).toDouble(),
      zIndex: _nextZ(documentId),
    );
    await _commit(documentId, [...items, copy]);
    setState(() => _selectedId = copy.id);
  }

  Future<void> _deleteItem(String documentId, String id) async {
    await _commit(
      documentId,
      ref.read(editorItemsProvider(documentId)).where((item) => item.id != id).toList(),
    );
    setState(() => _selectedId = null);
  }

  Future<void> _bringForward(String documentId, String id) async {
    final item = _findItem(ref.read(editorItemsProvider(documentId)), id);
    if (item == null) return;
    await _updateItem(documentId, item.copyWith(zIndex: _nextZ(documentId)));
  }

  Future<void> _sendBackward(String documentId, String id) async {
    final item = _findItem(ref.read(editorItemsProvider(documentId)), id);
    if (item == null) return;
    await _updateItem(documentId, item.copyWith(zIndex: 0));
  }

  Future<void> _copyToAllPages(DocumentRecord document, EditorItem item) async {
    final without = ref.read(editorItemsProvider(document.id)).where((candidate) => candidate.id != item.id).toList();
    final copies = [
      ...without,
      for (var page = 1; page <= document.pageCount; page++)
        item.copyWith(
          id: '${_newId()}_$page',
          pageNumber: page,
          zIndex: _nextZ(document.id) + page,
        ),
    ];
    await _commit(document.id, copies);
    setState(() => _selectedId = null);
  }

  EditorItem? _findItem(List<EditorItem> items, String id) {
    for (final item in items) {
      if (item.id == id) return item;
    }
    return null;
  }

  int _nextZ(String documentId) {
    final items = ref.read(editorItemsProvider(documentId));
    if (items.isEmpty) return 1;
    return items.map((item) => item.zIndex).reduce(math.max) + 1;
  }

  String _newId() => DateTime.now().microsecondsSinceEpoch.toString();

  String _formatDate(String pattern) {
    final now = DateTime.now();
    return switch (pattern) {
      'MM/DD/YYYY' => DateFormat('MM/dd/yyyy').format(now),
      'YYYY-MM-DD' => DateFormat('yyyy-MM-dd').format(now),
      _ => DateFormat('dd/MM/yyyy').format(now),
    };
  }
}

class _EditorViewer extends StatelessWidget {
  const _EditorViewer({
    required this.document,
    required this.controller,
    required this.pageNumber,
    required this.items,
    required this.selectedId,
    required this.onPageChanged,
    required this.onSelect,
    required this.onGestureStart,
    required this.onGestureUpdate,
    required this.onLongPress,
  });

  final DocumentRecord document;
  final PdfViewerController controller;
  final int pageNumber;
  final List<EditorItem> items;
  final String? selectedId;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<String> onSelect;
  final void Function(EditorItem item, Offset point) onGestureStart;
  final void Function(EditorItem item, ScaleUpdateDetails details, Size size) onGestureUpdate;
  final void Function(EditorItem item, Offset position) onLongPress;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        return Stack(
          fit: StackFit.expand,
          children: [
            SfPdfViewer.file(
              File(document.localPath),
              controller: controller,
              pageLayoutMode: PdfPageLayoutMode.single,
              canShowScrollHead: true,
              enableDoubleTapZooming: true,
              onPageChanged: (details) => onPageChanged(details.newPageNumber),
              onDocumentLoadFailed: (details) {
                showAppSnackBar(context, '${details.error}: ${details.description}');
              },
            ),
            for (final item in items)
              _OverlayItem(
                item: item,
                size: size,
                selected: item.id == selectedId,
                onSelect: () => onSelect(item.id),
                onScaleStart: (details) => onGestureStart(item, details.focalPoint),
                onScaleUpdate: (details) => onGestureUpdate(item, details, size),
                onLongPress: (details) => onLongPress(item, details.globalPosition),
              ),
          ],
        );
      },
    );
  }
}

class _OverlayItem extends StatelessWidget {
  const _OverlayItem({
    required this.item,
    required this.size,
    required this.selected,
    required this.onSelect,
    required this.onScaleStart,
    required this.onScaleUpdate,
    required this.onLongPress,
  });

  final EditorItem item;
  final Size size;
  final bool selected;
  final VoidCallback onSelect;
  final GestureScaleStartCallback onScaleStart;
  final GestureScaleUpdateCallback onScaleUpdate;
  final GestureLongPressStartCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final width = item.width * size.width;
    final height = item.height * size.height;
    return Positioned(
      left: item.x * size.width,
      top: item.y * size.height,
      width: width,
      height: height,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: onSelect,
        onScaleStart: (details) {
          onSelect();
          onScaleStart(details);
        },
        onScaleUpdate: onScaleUpdate,
        onLongPressStart: onLongPress,
        child: Transform.rotate(
          angle: item.rotationDegrees * math.pi / 180,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: selected ? Border.all(color: Theme.of(context).colorScheme.primary, width: 2) : null,
              color: selected ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.06) : Colors.transparent,
            ),
            child: Opacity(
              opacity: item.opacity.clamp(0.05, 1),
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.diagonal3Values(item.flipX ? -1 : 1, item.flipY ? -1 : 1, 1),
                child: _OverlayContent(item: item),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OverlayContent extends StatelessWidget {
  const _OverlayContent({required this.item});

  final EditorItem item;

  @override
  Widget build(BuildContext context) {
    switch (item.kind) {
      case EditorItemKind.image:
        final path = item.filePath;
        if (path == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.all(4),
          child: Image.file(File(path), fit: BoxFit.contain),
        );
      case EditorItemKind.text:
      case EditorItemKind.date:
        return Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              item.label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(item.colorValue),
                fontSize: item.fontSize,
                fontWeight: item.bold ? FontWeight.w800 : FontWeight.w500,
                fontStyle: item.italic ? FontStyle.italic : FontStyle.normal,
                decoration: item.underline ? TextDecoration.underline : TextDecoration.none,
              ),
            ),
          ),
        );
    }
  }
}

class _PageRail extends StatelessWidget {
  const _PageRail({
    required this.pageCount,
    required this.selectedPage,
    required this.onSelect,
  });

  final int pageCount;
  final int selectedPage;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 92,
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: pageCount,
        itemBuilder: (context, index) {
          final page = index + 1;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _PageButton(page: page, selected: page == selectedPage, onTap: () => onSelect(page)),
          );
        },
      ),
    );
  }
}

class _PageStrip extends StatelessWidget {
  const _PageStrip({
    required this.pageCount,
    required this.selectedPage,
    required this.onSelect,
  });

  final int pageCount;
  final int selectedPage;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 76,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        scrollDirection: Axis.horizontal,
        itemCount: pageCount,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final page = index + 1;
          return _PageButton(page: page, selected: page == selectedPage, onTap: () => onSelect(page));
        },
      ),
    );
  }
}

class _PageButton extends StatelessWidget {
  const _PageButton({
    required this.page,
    required this.selected,
    required this.onTap,
  });

  final int page;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 56,
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? scheme.primary : scheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? scheme.primary : scheme.outlineVariant),
        ),
        child: Text(
          '$page',
          style: TextStyle(
            color: selected ? scheme.onPrimary : scheme.onSurface,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}

class _EditorActions extends StatelessWidget {
  const _EditorActions({
    required this.currentTool,
    required this.onSelectTool,
    required this.canUndo,
    required this.canRedo,
    required this.onUndo,
    required this.onRedo,
    required this.onSave,
  });

  final EditorTool currentTool;
  final ValueChanged<EditorTool> onSelectTool;
  final bool canUndo;
  final bool canRedo;
  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: GlassPanel(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _ToolButton(
                icon: Icons.approval_rounded,
                label: 'Stamp',
                selected: currentTool == EditorTool.stamp,
                onPressed: () => onSelectTool(EditorTool.stamp),
              ),
              _ToolButton(
                icon: Icons.text_fields_rounded,
                label: 'Text',
                selected: currentTool == EditorTool.text,
                onPressed: () => onSelectTool(EditorTool.text),
              ),
              _ToolButton(
                icon: Icons.image_rounded,
                label: 'Image',
                selected: currentTool == EditorTool.image,
                onPressed: () => onSelectTool(EditorTool.image),
              ),
              _ToolButton(
                icon: Icons.today_rounded,
                label: 'Date',
                selected: currentTool == EditorTool.date,
                onPressed: () => onSelectTool(EditorTool.date),
              ),
              _ToolButton(
                icon: Icons.draw_rounded,
                label: 'Signature',
                selected: currentTool == EditorTool.signature,
                onPressed: () => onSelectTool(EditorTool.signature),
              ),
              _ToolButton(
                icon: Icons.category_rounded,
                label: 'Shape',
                selected: currentTool == EditorTool.shape,
                onPressed: () => onSelectTool(EditorTool.shape),
              ),
              const SizedBox(width: 8),
              Container(width: 1, height: 24, color: Theme.of(context).colorScheme.outlineVariant),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Undo',
                onPressed: canUndo ? onUndo : null,
                icon: const Icon(Icons.undo_rounded),
              ),
              IconButton(
                tooltip: 'Redo',
                onPressed: canRedo ? onRedo : null,
                icon: const Icon(Icons.redo_rounded),
              ),
              IconButton.filledTonal(
                tooltip: 'Save',
                onPressed: onSave,
                icon: const Icon(Icons.save_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: label,
      child: IconButton(
        onPressed: onPressed,
        style: IconButton.styleFrom(
          backgroundColor: selected ? scheme.primary : null,
          foregroundColor: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
        ),
        icon: Icon(icon),
      ),
    );
  }

}

class _ItemInspector extends StatelessWidget {
  const _ItemInspector({
    required this.item,
    required this.onChanged,
    required this.onDuplicate,
    required this.onDelete,
    required this.onBringForward,
    required this.onSendBackward,
    required this.onCopyAllPages,
    required this.onClose,
    this.compact = false,
  });

  final EditorItem item;
  final ValueChanged<EditorItem> onChanged;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;
  final VoidCallback onBringForward;
  final VoidCallback onSendBackward;
  final VoidCallback onCopyAllPages;
  final VoidCallback onClose;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final body = ListView(
      shrinkWrap: true,
      padding: compact ? const EdgeInsets.fromLTRB(16, 10, 16, 16) : const EdgeInsets.all(18),
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Selected item', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
            ),
            IconButton(tooltip: 'Duplicate', onPressed: onDuplicate, icon: const Icon(Icons.copy_rounded)),
            IconButton(tooltip: 'Delete', onPressed: onDelete, icon: const Icon(Icons.delete_rounded)),
            IconButton(tooltip: 'Close', onPressed: onClose, icon: const Icon(Icons.close_rounded)),
          ],
        ),
        _SliderRow(
          icon: Icons.opacity_rounded,
          label: 'Opacity',
          value: item.opacity,
          min: 0.1,
          max: 1,
          onChanged: (value) => onChanged(item.copyWith(opacity: value)),
        ),
        _SliderRow(
          icon: Icons.open_in_full_rounded,
          label: 'Scale',
          value: item.width,
          min: 0.08,
          max: 0.75,
          onChanged: (value) {
            final ratio = item.height / item.width;
            onChanged(item.copyWith(width: value, height: (value * ratio).clamp(0.04, 0.6).toDouble()));
          },
        ),
        _SliderRow(
          icon: Icons.rotate_right_rounded,
          label: 'Rotate',
          value: item.rotationDegrees,
          min: -180,
          max: 180,
          onChanged: (value) => onChanged(item.copyWith(rotationDegrees: value)),
        ),
        if (item.kind != EditorItemKind.image) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              FilterChip(
                label: const Text('B'),
                selected: item.bold,
                onSelected: (value) => onChanged(item.copyWith(bold: value)),
              ),
              FilterChip(
                label: const Text('I'),
                selected: item.italic,
                onSelected: (value) => onChanged(item.copyWith(italic: value)),
              ),
              FilterChip(
                label: const Text('U'),
                selected: item.underline,
                onSelected: (value) => onChanged(item.copyWith(underline: value)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final color in [AppConstants.primary, AppConstants.secondary, AppConstants.danger, AppConstants.success, Colors.black])
                InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => onChanged(item.copyWith(colorValue: color.toARGB32())),
                  child: CircleAvatar(radius: 16, backgroundColor: color),
                ),
            ],
          ),
        ],
        if (item.kind == EditorItemKind.image) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              FilterChip(
                avatar: const Icon(Icons.flip_rounded, size: 18),
                label: const Text('Flip X'),
                selected: item.flipX,
                onSelected: (value) => onChanged(item.copyWith(flipX: value)),
              ),
              FilterChip(
                avatar: const Icon(Icons.flip_to_back_rounded, size: 18),
                label: const Text('Flip Y'),
                selected: item.flipY,
                onSelected: (value) => onChanged(item.copyWith(flipY: value)),
              ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ActionChip(
              avatar: const Icon(Icons.vertical_align_top_rounded),
              label: const Text('Forward'),
              onPressed: onBringForward,
            ),
            ActionChip(
              avatar: const Icon(Icons.vertical_align_bottom_rounded),
              label: const Text('Backward'),
              onPressed: onSendBackward,
            ),
            ActionChip(
              avatar: const Icon(Icons.copy_all_rounded),
              label: const Text('All pages'),
              onPressed: onCopyAllPages,
            ),
          ],
        ),
      ],
    );

    if (compact) {
      return Material(
        color: Theme.of(context).colorScheme.surface,
        elevation: 10,
        child: SizedBox(height: 278, child: body),
      );
    }
    return body;
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Tooltip(message: label, child: Icon(icon)),
        Expanded(
          child: Slider(
            min: min,
            max: max,
            value: value.clamp(min, max),
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 44,
          child: Text(
            max == 1 ? '${(value * 100).round()}%' : value.toStringAsFixed(0),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }
}

class _ToolPanel extends ConsumerStatefulWidget {
  const _ToolPanel({
    required this.document,
    required this.pageNumber,
    required this.currentTool,
    required this.selectedItem,
    this.compact = false,
    required this.onClose,
    required this.onAddItem,
    required this.onUpdateItem,
    required this.onDuplicate,
    required this.onDelete,
    required this.onBringForward,
    required this.onSendBackward,
    required this.onCopyAllPages,
  });

  final DocumentRecord document;
  final int pageNumber;
  final EditorTool currentTool;
  final EditorItem? selectedItem;
  final bool compact;
  final VoidCallback onClose;
  final ValueChanged<EditorItem> onAddItem;
  final ValueChanged<EditorItem> onUpdateItem;
  final VoidCallback? onDuplicate;
  final VoidCallback? onDelete;
  final VoidCallback? onBringForward;
  final VoidCallback? onSendBackward;
  final VoidCallback? onCopyAllPages;

  @override
  ConsumerState<_ToolPanel> createState() => _ToolPanelState();
}

class _ToolPanelState extends ConsumerState<_ToolPanel> {
  @override
  Widget build(BuildContext context) {
    if (widget.selectedItem != null) {
      return _ItemInspector(
        item: widget.selectedItem!,
        compact: widget.compact,
        onChanged: widget.onUpdateItem,
        onDuplicate: widget.onDuplicate!,
        onDelete: widget.onDelete!,
        onBringForward: widget.onBringForward!,
        onSendBackward: widget.onSendBackward!,
        onCopyAllPages: widget.onCopyAllPages!,
        onClose: widget.onClose,
      );
    }

    Widget child = const SizedBox.shrink();
    String title = '';
    
    switch (widget.currentTool) {
      case EditorTool.stamp:
        title = 'Add Stamp';
        child = _StampPanel(onAdd: widget.onAddItem, pageNumber: widget.pageNumber, documentId: widget.document.id);
        break;
      case EditorTool.text:
        title = 'Add Text';
        child = _TextPanel(onAdd: widget.onAddItem, pageNumber: widget.pageNumber, documentId: widget.document.id);
        break;
      case EditorTool.image:
        title = 'Add Image';
        child = _ImagePanel(onAdd: widget.onAddItem, pageNumber: widget.pageNumber, documentId: widget.document.id);
        break;
      case EditorTool.date:
        title = 'Add Date';
        child = _DatePanel(onAdd: widget.onAddItem, pageNumber: widget.pageNumber, documentId: widget.document.id);
        break;
      case EditorTool.signature:
        title = 'Add Signature';
        child = const _StubPanel(label: 'Signature tool coming soon!', icon: Icons.draw_rounded);
        break;
      case EditorTool.shape:
        title = 'Add Shape';
        child = const _StubPanel(label: 'Shapes coming soon!', icon: Icons.category_rounded);
        break;
      case EditorTool.none:
        return const SizedBox.shrink();
    }

    final body = Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
          child: Row(
            children: [
              Expanded(child: Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold))),
              IconButton(onPressed: widget.onClose, icon: const Icon(Icons.close_rounded)),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(child: child),
      ],
    );

    if (widget.compact) {
      return Material(
        color: Theme.of(context).colorScheme.surface,
        elevation: 10,
        child: body,
      );
    }
    return body;
  }
}

class _StubPanel extends StatelessWidget {
  const _StubPanel({required this.label, required this.icon});
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: Theme.of(context).colorScheme.outline),
          const SizedBox(height: 16),
          Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class _StampPanel extends ConsumerWidget {
  const _StampPanel({required this.onAdd, required this.pageNumber, required this.documentId});
  final ValueChanged<EditorItem> onAdd;
  final int pageNumber;
  final String documentId;

  int _nextZ(WidgetRef ref) {
    final items = ref.read(editorItemsProvider(documentId));
    if (items.isEmpty) return 1;
    return items.map((item) => item.zIndex).reduce(math.max) + 1;
  }
  
  String _newId() => DateTime.now().microsecondsSinceEpoch.toString();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stamps = ref.watch(stampsControllerProvider);
    if (stamps.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.inventory_2_outlined, size: 48),
            const SizedBox(height: 16),
            const Text('No stamps available'),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () async {
                try {
                  final stamp = await ref.read(stampsControllerProvider.notifier).importStamp('Custom');
                  if (context.mounted && stamp != null) showAppSnackBar(context, 'Imported ${stamp.name}');
                } catch (e) {
                  if (context.mounted) showAppSnackBar(context, 'Could not import stamp: $e');
                }
              },
              icon: const Icon(Icons.add_photo_alternate_rounded),
              label: const Text('Import Stamp'),
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
          ),
          itemCount: stamps.length,
          itemBuilder: (context, index) {
            final stamp = stamps[index];
            return InkWell(
              onTap: () async {
                await ref.read(stampsControllerProvider.notifier).markUsed(stamp.id);
                onAdd(EditorItem(
                  id: _newId(),
                  kind: EditorItemKind.image,
                  pageNumber: pageNumber,
                  x: 0.32,
                  y: 0.36,
                  width: 0.28,
                  height: 0.12,
                  zIndex: _nextZ(ref),
                  label: stamp.name,
                  stampAssetId: stamp.id,
                  filePath: stamp.filePath,
                ));
              },
              borderRadius: BorderRadius.circular(16),
              child: GlassPanel(
                padding: const EdgeInsets.all(8),
                child: Column(
                  children: [
                    Expanded(child: Image.file(File(stamp.filePath), fit: BoxFit.contain)),
                    Text(stamp.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.labelSmall),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: () async {
            try {
              final stamp = await ref.read(stampsControllerProvider.notifier).importStamp('Custom');
              if (context.mounted && stamp != null) showAppSnackBar(context, 'Imported ${stamp.name}');
            } catch (e) {
              if (context.mounted) showAppSnackBar(context, 'Could not import stamp: $e');
            }
          },
          icon: const Icon(Icons.add_photo_alternate_rounded),
          label: const Text('Import New Stamp'),
        ),
      ],
    );
  }
}

class _TextPanel extends ConsumerStatefulWidget {
  const _TextPanel({required this.onAdd, required this.pageNumber, required this.documentId});
  final ValueChanged<EditorItem> onAdd;
  final int pageNumber;
  final String documentId;

  @override
  ConsumerState<_TextPanel> createState() => _TextPanelState();
}

class _TextPanelState extends ConsumerState<_TextPanel> {
  final _controller = TextEditingController(text: 'Approved');
  bool _bold = true;
  bool _italic = false;
  bool _underline = false;
  int _colorValue = AppConstants.primary.toARGB32();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
  
  int _nextZ(WidgetRef ref) {
    final items = ref.read(editorItemsProvider(widget.documentId));
    if (items.isEmpty) return 1;
    return items.map((item) => item.zIndex).reduce(math.max) + 1;
  }
  
  String _newId() => DateTime.now().microsecondsSinceEpoch.toString();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _controller,
          decoration: const InputDecoration(labelText: 'Text Content'),
          maxLines: 2,
          minLines: 1,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final text in AppConstants.quickText)
              ActionChip(
                label: Text(text),
                onPressed: () => _controller.text = text,
              ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          children: [
            FilterChip(
              label: const Text('B'),
              selected: _bold,
              onSelected: (v) => setState(() => _bold = v),
            ),
            FilterChip(
              label: const Text('I'),
              selected: _italic,
              onSelected: (v) => setState(() => _italic = v),
            ),
            FilterChip(
              label: const Text('U'),
              selected: _underline,
              onSelected: (v) => setState(() => _underline = v),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          children: [
            for (final color in [AppConstants.primary, AppConstants.secondary, AppConstants.danger, AppConstants.success, Colors.black])
              InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => setState(() => _colorValue = color.toARGB32()),
                child: CircleAvatar(
                  radius: 16,
                  backgroundColor: color,
                  child: _colorValue == color.toARGB32() ? const Icon(Icons.check_rounded, color: Colors.white, size: 16) : null,
                ),
              ),
          ],
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: () {
            if (_controller.text.trim().isEmpty) return;
            widget.onAdd(EditorItem(
              id: _newId(),
              kind: EditorItemKind.text,
              pageNumber: widget.pageNumber,
              x: 0.28,
              y: 0.38,
              width: 0.36,
              height: 0.08,
              zIndex: _nextZ(ref),
              label: _controller.text.trim(),
              fontSize: 18,
              bold: _bold,
              italic: _italic,
              underline: _underline,
              colorValue: _colorValue,
            ));
          },
          icon: const Icon(Icons.add_rounded),
          label: const Text('Apply'),
        ),
      ],
    );
  }
}

class _DatePanel extends ConsumerStatefulWidget {
  const _DatePanel({required this.onAdd, required this.pageNumber, required this.documentId});
  final ValueChanged<EditorItem> onAdd;
  final int pageNumber;
  final String documentId;

  @override
  ConsumerState<_DatePanel> createState() => _DatePanelState();
}

class _DatePanelState extends ConsumerState<_DatePanel> {
  DateTime _date = DateTime.now();

  int _nextZ(WidgetRef ref) {
    final items = ref.read(editorItemsProvider(widget.documentId));
    if (items.isEmpty) return 1;
    return items.map((item) => item.zIndex).reduce(math.max) + 1;
  }
  
  String _newId() => DateTime.now().microsecondsSinceEpoch.toString();

  String _formatDate(String pattern) {
    return switch (pattern) {
      'MM/DD/YYYY' => DateFormat('MM/dd/yyyy').format(_date),
      'YYYY-MM-DD' => DateFormat('yyyy-MM-dd').format(_date),
      _ => DateFormat('dd/MM/yyyy').format(_date),
    };
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsControllerProvider);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Selected Date'),
          subtitle: Text(_formatDate(settings.dateFormat)),
          trailing: IconButton(
            icon: const Icon(Icons.edit_calendar_rounded),
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _date,
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
              );
              if (picked != null) setState(() => _date = picked);
            },
          ),
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: () {
            widget.onAdd(EditorItem(
              id: _newId(),
              kind: EditorItemKind.date,
              pageNumber: widget.pageNumber,
              x: 0.34,
              y: 0.48,
              width: 0.28,
              height: 0.06,
              zIndex: _nextZ(ref),
              label: _formatDate(settings.dateFormat),
              fontSize: settings.dateFontSize,
              colorValue: settings.dateColorValue,
            ));
          },
          icon: const Icon(Icons.add_rounded),
          label: const Text('Apply'),
        ),
      ],
    );
  }
}

class _ImagePanel extends ConsumerWidget {
  const _ImagePanel({required this.onAdd, required this.pageNumber, required this.documentId});
  final ValueChanged<EditorItem> onAdd;
  final int pageNumber;
  final String documentId;

  int _nextZ(WidgetRef ref) {
    final items = ref.read(editorItemsProvider(documentId));
    if (items.isEmpty) return 1;
    return items.map((item) => item.zIndex).reduce(math.max) + 1;
  }
  
  String _newId() => DateTime.now().microsecondsSinceEpoch.toString();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Icon(Icons.image_outlined, size: 64, color: Colors.grey),
        const SizedBox(height: 16),
        const Text(
          'Add a custom image to the document. This is not saved to your stamps collection.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: () async {
            final file = await FilePicker.pickFile(
              type: FileType.custom,
              allowedExtensions: ['png', 'jpg', 'jpeg', 'webp'],
            );
            if (file != null && file.path != null) {
              onAdd(EditorItem(
                id: _newId(),
                kind: EditorItemKind.image,
                pageNumber: pageNumber,
                x: 0.32,
                y: 0.36,
                width: 0.36,
                height: 0.20,
                zIndex: _nextZ(ref),
                label: 'Image',
                filePath: file.path,
              ));
            }
          },
          icon: const Icon(Icons.add_photo_alternate_rounded),
          label: const Text('Pick Image'),
        ),
      ],
    );
  }
}
