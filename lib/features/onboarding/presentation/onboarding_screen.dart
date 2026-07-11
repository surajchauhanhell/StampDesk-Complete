import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/brand_mark.dart';
import '../../../core/widgets/glass_panel.dart';
import '../../shared/providers/app_providers.dart';

class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 780;
            return CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.all(24),
                  sliver: SliverFillRemaining(
                    hasScrollBody: false,
                    child: Column(
                      crossAxisAlignment: wide ? CrossAxisAlignment.center : CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 18),
                        const Center(child: BrandMark(size: 84)),
                        const SizedBox(height: 22),
                        Center(
                          child: Column(
                            children: [
                              Text(
                                AppConstants.appName,
                                style: textTheme.displaySmall?.copyWith(
                                  fontWeight: FontWeight.w900,
                                  color: scheme.onSurface,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                AppConstants.tagline,
                                style: textTheme.titleMedium?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 32),
                        GridView.count(
                          crossAxisCount: wide ? 3 : 1,
                          crossAxisSpacing: 16,
                          mainAxisSpacing: 16,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          childAspectRatio: wide ? 1.05 : 3.4,
                          children: const [
                            _OnboardingCard(
                              icon: Icons.picture_as_pdf_rounded,
                              title: 'Open files offline',
                              message: 'Import PDF or DOCX files and keep working without an account or upload.',
                            ),
                            _OnboardingCard(
                              icon: Icons.approval_rounded,
                              title: 'Stamp naturally',
                              message: 'Drag, resize, rotate, duplicate, layer, and align stamps on each page.',
                            ),
                            _OnboardingCard(
                              icon: Icons.ios_share_rounded,
                              title: 'Export and share',
                              message: 'Create high-quality stamped PDFs and send them through your device share sheet.',
                            ),
                          ],
                        ),
                        const Spacer(),
                        const SizedBox(height: 28),
                        Center(
                          child: FilledButton.icon(
                            icon: const Icon(Icons.arrow_forward_rounded),
                            label: const Text('Start stamping'),
                            onPressed: () async {
                              await ref.read(settingsControllerProvider.notifier).completeOnboarding();
                              if (context.mounted) context.go('/home');
                            },
                          ),
                        ),
                        const SizedBox(height: 18),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _OnboardingCard extends StatelessWidget {
  const _OnboardingCard({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GlassPanel(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: scheme.primary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(message, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
