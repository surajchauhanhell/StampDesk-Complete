import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/snackbars.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/glass_panel.dart';
import '../../shared/models/document_record.dart';
import '../../shared/providers/app_providers.dart';

class DocumentsScreen extends ConsumerStatefulWidget {
  const DocumentsScreen({super.key});

  @override
  ConsumerState<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends ConsumerState<DocumentsScreen> {
  final _searchController = TextEditingController();
  String _sort = 'Recent';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final documents = ref.watch(documentsControllerProvider);
    final filtered = _filtered(documents);

    return SafeArea(
      child: DropTarget(
        onDragDone: (detail) async {
          if (detail.files.isEmpty) return;
          for (final file in detail.files) {
            final document = await ref.read(documentsControllerProvider.notifier).importFile(file.path);
            if (context.mounted && document != null) {
              context.go('/editor/${document.id}');
              break;
            }
          }
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 100),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Documents',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'Open PDF',
                onPressed: () => _importPdf(context),
                icon: const Icon(Icons.picture_as_pdf_rounded),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Open DOCX',
                onPressed: () => _importDocx(context),
                icon: const Icon(Icons.article_rounded),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'Open Image',
                onPressed: () => _importImage(context),
                icon: const Icon(Icons.image_rounded),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search_rounded),
                    hintText: 'Search files',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              PopupMenuButton<String>(
                tooltip: 'Sort',
                initialValue: _sort,
                onSelected: (value) => setState(() => _sort = value),
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'Recent', child: Text('Recent')),
                  PopupMenuItem(value: 'Name', child: Text('Name')),
                  PopupMenuItem(value: 'Favorites', child: Text('Favorites')),
                ],
                child: const SizedBox.square(
                  dimension: 54,
                  child: Icon(Icons.sort_rounded),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (filtered.isEmpty)
            EmptyState(
              icon: Icons.description_rounded,
              title: 'No documents yet',
              message: 'Open a PDF or DOCX to create a local working copy.',
              action: FilledButton.icon(
                icon: const Icon(Icons.add_rounded),
                label: const Text('Open PDF'),
                onPressed: () => _importPdf(context),
              ),
            )
          else
            ...filtered.map(
              (document) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _DocumentCard(
                  document: document,
                  onOpen: () => context.go('/editor/${document.id}'),
                  onRename: () => _rename(context, document),
                  onDuplicate: () => _duplicate(context, document),
                  onDelete: () => _delete(context, document),
                  onFavorite: () => ref.read(documentsControllerProvider.notifier).toggleFavorite(document.id),
                  onShare: document.exportedPath == null ? null : () => _shareExport(context, document),
                ),
              ),
            ),
        ],
      ),
      ),
    );
  }

  List<DocumentRecord> _filtered(List<DocumentRecord> documents) {
    final query = _searchController.text.trim().toLowerCase();
    var items = documents.where((document) => document.name.toLowerCase().contains(query)).toList();
    switch (_sort) {
      case 'Name':
        items.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      case 'Favorites':
        items.sort((a, b) => b.isFavorite.toString().compareTo(a.isFavorite.toString()));
      default:
        items.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    }
    return items;
  }

  Future<void> _importPdf(BuildContext context) async {
    try {
      final document = await ref.read(documentsControllerProvider.notifier).importPdf();
      if (context.mounted && document != null) context.go('/editor/${document.id}');
    } catch (error) {
      if (context.mounted) showAppSnackBar(context, 'Could not open PDF: $error');
    }
  }

  Future<void> _importDocx(BuildContext context) async {
    try {
      final document = await ref.read(documentsControllerProvider.notifier).importDocx();
      if (context.mounted && document != null) context.go('/editor/${document.id}');
    } catch (error) {
      if (context.mounted) showAppSnackBar(context, 'Could not convert DOCX: $error');
    }
  }

  Future<void> _importImage(BuildContext context) async {
    try {
      final document = await ref.read(documentsControllerProvider.notifier).importImage();
      if (context.mounted && document != null) context.go('/editor/${document.id}');
    } catch (error) {
      if (context.mounted) showAppSnackBar(context, 'Could not open image: $error');
    }
  }

  Future<void> _rename(BuildContext context, DocumentRecord document) async {
    final controller = TextEditingController(text: document.name);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rename file'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'File name'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('Save')),
        ],
      ),
    );
    controller.dispose();
    if (result == null || result.trim().isEmpty) return;
    await ref.read(documentsControllerProvider.notifier).rename(document.id, result);
  }

  Future<void> _duplicate(BuildContext context, DocumentRecord document) async {
    try {
      final copy = await ref.read(documentsControllerProvider.notifier).duplicate(document);
      if (context.mounted && copy != null) showAppSnackBar(context, 'Duplicated ${copy.name}');
    } catch (error) {
      if (context.mounted) showAppSnackBar(context, 'Could not duplicate file: $error');
    }
  }

  Future<void> _delete(BuildContext context, DocumentRecord document) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete document?'),
        content: Text('This removes "${document.name}" and its local stamp draft.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton.tonal(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(documentsControllerProvider.notifier).delete(document.id);
  }

  Future<void> _shareExport(BuildContext context, DocumentRecord document) async {
    final path = document.exportedPath;
    if (path == null || !File(path).existsSync()) {
      showAppSnackBar(context, 'Export the file again before sharing.');
      return;
    }
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(path)],
        subject: document.name,
        text: 'Stamped with StampDesk',
      ),
    );
  }
}

class _DocumentCard extends StatelessWidget {
  const _DocumentCard({
    required this.document,
    required this.onOpen,
    required this.onRename,
    required this.onDuplicate,
    required this.onDelete,
    required this.onFavorite,
    required this.onShare,
  });

  final DocumentRecord document;
  final VoidCallback onOpen;
  final VoidCallback onRename;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;
  final VoidCallback onFavorite;
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final date = DateFormat('MMM d, yyyy').format(document.updatedAt);
    return InkWell(
      borderRadius: BorderRadius.circular(AppConstants.radius),
      onTap: onOpen,
      child: GlassPanel(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                document.sourceType == 'docx' 
                    ? Icons.article_rounded 
                    : document.sourceType == 'image'
                        ? Icons.image_rounded
                        : Icons.picture_as_pdf_rounded,
                color: scheme.primary,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          document.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                      if (document.isFavorite) Icon(Icons.star_rounded, size: 18, color: scheme.primary),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${document.pageCount} page${document.pageCount == 1 ? '' : 's'} • $date',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                  if (document.exportedPath != null)
                    Text('Exported', style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Document actions',
              onSelected: (value) {
                switch (value) {
                  case 'open':
                    onOpen();
                  case 'rename':
                    onRename();
                  case 'duplicate':
                    onDuplicate();
                  case 'favorite':
                    onFavorite();
                  case 'share':
                    onShare?.call();
                  case 'delete':
                    onDelete();
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(value: 'open', child: ListTile(leading: Icon(Icons.open_in_new_rounded), title: Text('Open'))),
                const PopupMenuItem(value: 'rename', child: ListTile(leading: Icon(Icons.edit_rounded), title: Text('Rename'))),
                const PopupMenuItem(value: 'duplicate', child: ListTile(leading: Icon(Icons.copy_rounded), title: Text('Duplicate'))),
                PopupMenuItem(
                  value: 'favorite',
                  child: ListTile(
                    leading: Icon(document.isFavorite ? Icons.star_rounded : Icons.star_border_rounded),
                    title: Text(document.isFavorite ? 'Unfavorite' : 'Favorite'),
                  ),
                ),
                if (onShare != null) const PopupMenuItem(value: 'share', child: ListTile(leading: Icon(Icons.ios_share_rounded), title: Text('Share export'))),
                const PopupMenuDivider(),
                const PopupMenuItem(value: 'delete', child: ListTile(leading: Icon(Icons.delete_rounded), title: Text('Delete'))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
