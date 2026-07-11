import 'package:flutter/material.dart';

import '../constants/app_constants.dart';

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 64});

  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Hero(
      tag: 'brand-mark',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.28),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppConstants.primary, AppConstants.accent],
          ),
          boxShadow: [
            BoxShadow(
              color: AppConstants.primary.withValues(alpha: 0.26),
              blurRadius: 24,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Icon(
          Icons.approval_rounded,
          color: scheme.onPrimary,
          size: size * 0.52,
        ),
      ),
    );
  }
}
