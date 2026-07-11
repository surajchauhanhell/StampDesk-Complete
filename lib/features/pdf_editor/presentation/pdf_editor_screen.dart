import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/snackbars.dart';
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

class _PdfEditorScreenState extends ConsumerState<PdfEditorScreen> {
  late final PdfViewerController _pdfController;
  final _undoStack = <List<EditorItem>>[];
  final _redoStack = <List<EditorItem>>[];
  int _pageNumber = 1;
  String? _selectedId;
  EditorItem? _gestureBase;
  Offset? _gestureStart;

  @override
  void initState() {
    super.initState();
    _pdfController = PdfViewerController();
  }

  @override
  void dispose() {
    _pdfController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final document = _document(ref.watch(documentsControllerProvider));
    if (document == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('PDF Editor')),
        body: const EmptyState(
          icon: Icons.error_outline_rounded,
          title: 'Document not found',
          message: 'The local record for this file is missing.',
        ),
      );
    }

    final items = ref.watch(editorItemsProvider(document.id));
    final selected = _selectedItem(items);

    return Scaffold(
      appBar: AppBar(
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
      ),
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
              onSelect: (id) => setState(() => _selectedId = id),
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
                  if (selected != null) ...[
                    const VerticalDivider(width: 1),
                    SizedBox(
                      width: 320,
                      child: _Inspector(
                        item: selected,
                        onChanged: (item) => _updateItem(document.id, item, record: false),
                        onDuplicate: () => _duplicateItem(document.id, selected.id),
                        onDelete: () => _deleteItem(document.id, selected.id),
                        onBringForward: () => _bringForward(document.id, selected.id),
                        onSendBackward: () => _sendBackward(document.id, selected.id),
                        onCopyAllPages: () => _copyToAllPages(document, selected),
                      ),
                    ),
                  ],
                ],
              );
            }

            return Column(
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
            );
          },
        ),
      ),
      bottomNavigationBar: selected == null
          ? _EditorActions(
              onAddStamp: () => _showStampPicker(context, document.id),
              onAddText: () => _showTextDialog(context, document.id),
              onAddDate: () => _addDate(document.id),
              onImportStamp: () => _importStamp(context),
            )
          : SafeArea(
              child: _Inspector(
                item: selected,
                compact: true,
                onChanged: (item) => _updateItem(document.id, item, record: false),
                onDuplicate: () => _duplicateItem(document.id, selected.id),
                onDelete: () => _deleteItem(document.id, selected.id),
                onBringForward: () => _bringForward(document.id, selected.id),
                onSendBackward: () => _sendBackward(document.id, selected.id),
                onCopyAllPages: () => _copyToAllPages(document, selected),
              ),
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

  Future<void> _showStampPicker(BuildContext context, String documentId) async {
    final stamps = ref.read(stampsControllerProvider);
    if (stamps.isEmpty) {
      showAppSnackBar(context, 'Import a stamp first');
      return;
    }
    final stamp = await showModalBottomSheet<StampAsset>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: GridView.builder(
            shrinkWrap: true,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
            ),
            itemCount: stamps.length,
            itemBuilder: (context, index) {
              final stamp = stamps[index];
              return InkWell(
                onTap: () => Navigator.pop(context, stamp),
                borderRadius: BorderRadius.circular(16),
                child: GlassPanel(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    children: [
                      Expanded(child: Image.file(File(stamp.filePath), fit: BoxFit.contain)),
                      Text(stamp.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    if (stamp == null) return;
    await ref.read(stampsControllerProvider.notifier).markUsed(stamp.id);
    final item = EditorItem(
      id: _newId(),
      kind: EditorItemKind.image,
      pageNumber: _pageNumber,
      x: 0.32,
      y: 0.36,
      width: 0.28,
      height: 0.12,
      zIndex: _nextZ(documentId),
      label: stamp.name,
      stampAssetId: stamp.id,
      filePath: stamp.filePath,
    );
    await _commit(documentId, [...ref.read(editorItemsProvider(documentId)), item]);
    setState(() => _selectedId = item.id);
  }

  Future<void> _showTextDialog(BuildContext context, String documentId) async {
    final controller = TextEditingController(text: 'Approved');
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add text'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: controller,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Text'),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                for (final text in AppConstants.quickText)
                  ActionChip(
                    label: Text(text),
                    onPressed: () => controller.text = text,
                  ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('Add')),
        ],
      ),
    );
    controller.dispose();
    if (result == null || result.trim().isEmpty) return;
    final item = EditorItem(
      id: _newId(),
      kind: EditorItemKind.text,
      pageNumber: _pageNumber,
      x: 0.28,
      y: 0.38,
      width: 0.36,
      height: 0.08,
      zIndex: _nextZ(documentId),
      label: result.trim(),
      fontSize: 18,
      bold: true,
      colorValue: AppConstants.primary.toARGB32(),
    );
    await _commit(documentId, [...ref.read(editorItemsProvider(documentId)), item]);
    setState(() => _selectedId = item.id);
  }

  Future<void> _addDate(String documentId) async {
    final settings = ref.read(settingsControllerProvider);
    if (!settings.addCurrentDate) {
      showAppSnackBar(context, 'Turn on current date in Settings first');
      return;
    }
    final item = EditorItem(
      id: _newId(),
      kind: EditorItemKind.date,
      pageNumber: _pageNumber,
      x: 0.34,
      y: 0.48,
      width: 0.28,
      height: 0.06,
      zIndex: _nextZ(documentId),
      label: _formatDate(settings.dateFormat),
      fontSize: settings.dateFontSize,
      colorValue: settings.dateColorValue,
    );
    await _commit(documentId, [...ref.read(editorItemsProvider(documentId)), item]);
    setState(() => _selectedId = item.id);
  }

  Future<void> _importStamp(BuildContext context) async {
    try {
      final stamp = await ref.read(stampsControllerProvider.notifier).importStamp('Custom');
      if (context.mounted && stamp != null) showAppSnackBar(context, 'Imported ${stamp.name}');
    } catch (error) {
      if (context.mounted) showAppSnackBar(context, 'Could not import stamp: $error');
    }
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
    required this.onAddStamp,
    required this.onAddText,
    required this.onAddDate,
    required this.onImportStamp,
  });

  final VoidCallback onAddStamp;
  final VoidCallback onAddText;
  final VoidCallback onAddDate;
  final VoidCallback onImportStamp;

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
              _ToolButton(icon: Icons.approval_rounded, label: 'Stamp', onPressed: onAddStamp),
              _ToolButton(icon: Icons.text_fields_rounded, label: 'Text', onPressed: onAddText),
              _ToolButton(icon: Icons.today_rounded, label: 'Date', onPressed: onAddDate),
              _ToolButton(icon: Icons.add_photo_alternate_rounded, label: 'Import', onPressed: onImportStamp),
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
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: IconButton.filledTonal(
        onPressed: onPressed,
        icon: Icon(icon),
      ),
    );
  }
}

class _Inspector extends StatelessWidget {
  const _Inspector({
    required this.item,
    required this.onChanged,
    required this.onDuplicate,
    required this.onDelete,
    required this.onBringForward,
    required this.onSendBackward,
    required this.onCopyAllPages,
    this.compact = false,
  });

  final EditorItem item;
  final ValueChanged<EditorItem> onChanged;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;
  final VoidCallback onBringForward;
  final VoidCallback onSendBackward;
  final VoidCallback onCopyAllPages;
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
