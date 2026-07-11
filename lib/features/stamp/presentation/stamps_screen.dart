import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/snackbars.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/glass_panel.dart';
import '../../shared/models/stamp_asset.dart';
import '../../shared/providers/app_providers.dart';

class StampsScreen extends ConsumerStatefulWidget {
  const StampsScreen({super.key});

  @override
  ConsumerState<StampsScreen> createState() => _StampsScreenState();
}

class _StampsScreenState extends ConsumerState<StampsScreen> {
  final _searchController = TextEditingController();
  String _category = 'All';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stamps = ref.watch(stampsControllerProvider);
    final filtered = _filtered(stamps);
    final categories = ['All', ...AppConstants.categories];

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 100),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Stamps',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'Draw signature',
                onPressed: () => context.go('/stamps/signature'),
                icon: const Icon(Icons.gesture_rounded),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Import stamp',
                onPressed: () => _importStamp(context),
                icon: const Icon(Icons.add_photo_alternate_rounded),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search_rounded),
              hintText: 'Search stamps',
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: categories.length,
              separatorBuilder: (context, index) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final category = categories[index];
                return ChoiceChip(
                  label: Text(category),
                  selected: category == _category,
                  onSelected: (_) => setState(() => _category = category),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          if (filtered.isEmpty)
            EmptyState(
              icon: Icons.approval_rounded,
              title: 'Your stamp shelf is empty',
              message: 'Import PNG, transparent PNG, JPG, or draw a signature.',
              action: FilledButton.icon(
                icon: const Icon(Icons.add_photo_alternate_rounded),
                label: const Text('Import stamp'),
                onPressed: () => _importStamp(context),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final count = width >= 1000 ? 5 : width >= 720 ? 4 : width >= 520 ? 3 : 2;
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: count,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 0.86,
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final stamp = filtered[index];
                    return _StampCard(
                      stamp: stamp,
                      onFavorite: () => ref.read(stampsControllerProvider.notifier).toggleFavorite(stamp.id),
                      onDelete: () => _deleteStamp(context, stamp),
                    );
                  },
                );
              },
            ),
        ],
      ),
    );
  }

  List<StampAsset> _filtered(List<StampAsset> stamps) {
    final query = _searchController.text.trim().toLowerCase();
    return stamps.where((stamp) {
      final matchesSearch = stamp.name.toLowerCase().contains(query);
      final matchesCategory = _category == 'All' || stamp.category == _category;
      return matchesSearch && matchesCategory;
    }).toList();
  }

  Future<void> _importStamp(BuildContext context) async {
    final category = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Choose category', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final category in AppConstants.categories)
                    ActionChip(
                      label: Text(category),
                      onPressed: () => Navigator.pop(context, category),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (category == null) return;

    try {
      final stamp = await ref.read(stampsControllerProvider.notifier).importStamp(category);
      if (context.mounted && stamp != null) showAppSnackBar(context, 'Imported ${stamp.name}');
    } catch (error) {
      if (context.mounted) showAppSnackBar(context, 'Could not import stamp: $error');
    }
  }

  Future<void> _deleteStamp(BuildContext context, StampAsset stamp) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete stamp?'),
        content: Text('This removes "${stamp.name}" from the local library.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton.tonal(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(stampsControllerProvider.notifier).delete(stamp.id);
    }
  }
}

class _StampCard extends StatelessWidget {
  const _StampCard({
    required this.stamp,
    required this.onFavorite,
    required this.onDelete,
  });

  final StampAsset stamp;
  final VoidCallback onFavorite;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GlassPanel(
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.38),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Image.file(File(stamp.filePath), fit: BoxFit.contain),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            stamp.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  stamp.category,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ),
              IconButton(
                tooltip: stamp.isFavorite ? 'Unfavorite' : 'Favorite',
                onPressed: onFavorite,
                icon: Icon(stamp.isFavorite ? Icons.star_rounded : Icons.star_border_rounded),
              ),
              IconButton(
                tooltip: 'Delete',
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
