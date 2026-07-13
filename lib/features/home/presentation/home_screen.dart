import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:desktop_drop/desktop_drop.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/snackbars.dart';
import '../../../core/widgets/brand_mark.dart';
import '../../../core/widgets/glass_panel.dart';
import '../../shared/models/document_record.dart';
import '../../shared/providers/app_providers.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final documents = ref.watch(documentsControllerProvider);
    final stamps = ref.watch(stampsControllerProvider);
    final recentDocuments = documents.toList()..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final displayDocuments = recentDocuments.take(20).toList();
    final recentStamps = stamps.take(6).toList();
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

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
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
        children: [
          Row(
            children: [
              const BrandMark(size: 64),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(AppConstants.appName, style: textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900)),
                    Text(AppConstants.tagline, style: textTheme.titleSmall?.copyWith(color: scheme.onSurfaceVariant)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          LayoutBuilder(
            builder: (context, constraints) {
              final twoColumns = constraints.maxWidth >= 620;
              return GridView.count(
                crossAxisCount: twoColumns ? 2 : 1,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: twoColumns ? 3.9 : 4.7,
                children: [
                  _HomeAction(
                    icon: Icons.picture_as_pdf_rounded,
                    title: 'Open PDF',
                    color: AppConstants.primary,
                    onTap: () => _importPdf(context, ref),
                  ),
                  _HomeAction(
                    icon: Icons.article_rounded,
                    title: 'Open DOCX',
                    color: AppConstants.secondary,
                    onTap: () => _importDocx(context, ref),
                  ),
                  _HomeAction(
                    icon: Icons.image_rounded,
                    title: 'Open Image',
                    color: AppConstants.primary, // or another color if you prefer, maybe AppConstants.accent but it's used
                    onTap: () => _importImage(context, ref),
                  ),
                  _HomeAction(
                    icon: Icons.approval_rounded,
                    title: 'My Stamps',
                    color: AppConstants.accent,
                    onTap: () => context.go('/stamps'),
                  ),
                  _HomeAction(
                    icon: Icons.schedule_rounded,
                    title: 'Recent Files',
                    color: AppConstants.success,
                    onTap: () => context.go('/documents'),
                  ),
                  _HomeAction(
                    icon: Icons.settings_rounded,
                    title: 'Settings',
                    color: AppConstants.warning,
                    onTap: () => context.go('/settings'),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 26),
          _SectionHeader(
            title: 'Recent Files',
            action: TextButton(
              onPressed: () => context.go('/documents'),
              child: const Text('View all'),
            ),
          ),
          const SizedBox(height: 12),
          if (displayDocuments.isEmpty)
            const GlassPanel(
              child: Text('Open a PDF or DOCX to see it here.'),
            )
          else
            ...displayDocuments.map(
              (document) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _DocumentTile(document: document),
              ),
            ),
          const SizedBox(height: 18),
          _SectionHeader(
            title: 'Stamp Library',
            action: TextButton(
              onPressed: () => context.go('/stamps'),
              child: const Text('Manage'),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 96,
            child: recentStamps.isEmpty
                ? const GlassPanel(child: Text('Import a transparent PNG stamp to build your library.'))
                : ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemBuilder: (context, index) {
                      final stamp = recentStamps[index];
                      return GlassPanel(
                        padding: const EdgeInsets.all(10),
                        child: SizedBox(
                          width: 92,
                          child: Column(
                            children: [
                              Expanded(child: Image.file(File(stamp.filePath), fit: BoxFit.contain)),
                              const SizedBox(height: 6),
                              Text(stamp.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                            ],
                          ),
                        ),
                      );
                    },
                    separatorBuilder: (context, index) => const SizedBox(width: 10),
                    itemCount: recentStamps.length,
                  ),
          ),
        ],
      ),
      ),
    );
  }

  Future<void> _importPdf(BuildContext context, WidgetRef ref) async {
    try {
      final document = await ref.read(documentsControllerProvider.notifier).importPdf();
      if (!context.mounted || document == null) return;
      context.go('/editor/${document.id}');
    } catch (error) {
      if (context.mounted) showAppSnackBar(context, 'Could not open PDF: $error');
    }
  }

  Future<void> _importDocx(BuildContext context, WidgetRef ref) async {
    try {
      final document = await ref.read(documentsControllerProvider.notifier).importDocx();
      if (!context.mounted || document == null) return;
      context.go('/editor/${document.id}');
    } catch (error) {
      if (context.mounted) showAppSnackBar(context, 'Could not convert DOCX: $error');
    }
  }

  Future<void> _importImage(BuildContext context, WidgetRef ref) async {
    try {
      final document = await ref.read(documentsControllerProvider.notifier).importImage();
      if (!context.mounted || document == null) return;
      context.go('/editor/${document.id}');
    } catch (error) {
      if (context.mounted) showAppSnackBar(context, 'Could not open image: $error');
    }
  }
}

class _HomeAction extends StatelessWidget {
  const _HomeAction({
    required this.icon,
    required this.title,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppConstants.radius),
      onTap: onTap,
      child: GlassPanel(
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            ),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.action});

  final String title;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900))),
        action,
      ],
    );
  }
}

class _DocumentTile extends StatelessWidget {
  const _DocumentTile({required this.document});

  final DocumentRecord document;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: () => context.go('/editor/${document.id}'),
      borderRadius: BorderRadius.circular(AppConstants.radius),
      child: GlassPanel(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(
              document.sourceType == 'docx' 
                  ? Icons.article_rounded 
                  : document.sourceType == 'image'
                      ? Icons.image_rounded
                      : Icons.picture_as_pdf_rounded,
              color: scheme.primary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(document.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text('${document.pageCount} page${document.pageCount == 1 ? '' : 's'}', style: TextStyle(color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
      ),
    );
  }
}
