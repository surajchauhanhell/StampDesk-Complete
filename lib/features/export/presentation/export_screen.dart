import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/utils/snackbars.dart';
import '../../../core/widgets/adaptive_scaffold.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/glass_panel.dart';
import '../../shared/models/document_record.dart';
import '../../shared/providers/app_providers.dart';

class ExportScreen extends ConsumerStatefulWidget {
  const ExportScreen({super.key, required this.documentId});

  final String documentId;

  @override
  ConsumerState<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends ConsumerState<ExportScreen> {
  final _fileNameController = TextEditingController();
  bool _compressed = false;
  bool _exporting = false;
  String? _exportedPath;

  @override
  void dispose() {
    _fileNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final document = _document(ref.watch(documentsControllerProvider));
    if (document == null) {
      return const AdaptiveScaffold(
        title: Text('Export'),
        body: EmptyState(
          icon: Icons.error_outline_rounded,
          title: 'Document not found',
          message: 'The local file record is missing.',
        ),
      );
    }
    if (_fileNameController.text.isEmpty) {
      _fileNameController.text = '${document.name}_stamped.pdf';
    }

    final items = ref.watch(editorItemsProvider(document.id));
    final scheme = Theme.of(context).colorScheme;

    return AdaptiveScaffold(
      title: const Text('Export PDF'),
      leading: IconButton(
        tooltip: 'Back',
        onPressed: () => context.go('/editor/${document.id}'),
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            GlassPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(document.name, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
                  const SizedBox(height: 8),
                  Text(
                    '${document.pageCount} page${document.pageCount == 1 ? '' : 's'} • ${items.length} overlay${items.length == 1 ? '' : 's'}',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            GlassPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('File name', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _fileNameController,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.drive_file_rename_outline_rounded),
                      hintText: 'Stamped document name',
                    ),
                  ),
                  const SizedBox(height: 16),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _compressed,
                    onChanged: (value) => setState(() => _compressed = value),
                    title: const Text('Compressed PDF'),
                    subtitle: const Text('Smaller file size for messaging and email'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              icon: _exporting
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.file_download_done_rounded),
              label: Text(_exporting ? 'Exporting...' : 'Export PDF'),
              onPressed: _exporting ? null : () => _export(context, document),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              icon: const Icon(Icons.ios_share_rounded),
              label: const Text('Share'),
              onPressed: _exportedPath == null ? null : () => _share(context),
            ),
            if (_exportedPath != null) ...[
              const SizedBox(height: 16),
              GlassPanel(
                child: Row(
                  children: [
                    Icon(Icons.check_circle_rounded, color: scheme.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _exportedPath!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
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

  Future<void> _export(BuildContext context, DocumentRecord document) async {
    setState(() => _exporting = true);
    try {
      final path = await ref.read(pdfExportServiceProvider).exportStampedPdf(
            documentRecord: document,
            items: ref.read(editorItemsProvider(document.id)),
            settings: ref.read(settingsControllerProvider),
            fileName: _fileNameController.text,
            compressed: _compressed,
          );
      if (path == null) {
        if (mounted) setState(() => _exporting = false);
        return; // User canceled the native dialog
      }
      await ref.read(documentsControllerProvider.notifier).markExported(document.id, path);
      if (!context.mounted) return;
      setState(() => _exportedPath = path);
      if (Platform.isIOS || Platform.isAndroid) {
        _share(context);
      } else {
        showAppSnackBar(context, 'Exported to $path');
      }
    } catch (error) {
      if (context.mounted) showAppSnackBar(context, 'Export failed: $error');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _share(BuildContext context) async {
    final path = _exportedPath;
    if (path == null || !File(path).existsSync()) {
      showAppSnackBar(context, 'Export the PDF before sharing.');
      return;
    }
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(path)],
        subject: _fileNameController.text,
        text: 'Stamped with StampDesk',
      ),
    );
  }
}
