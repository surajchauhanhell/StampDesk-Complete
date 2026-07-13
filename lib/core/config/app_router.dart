import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/documents/presentation/documents_screen.dart';
import '../../features/export/presentation/export_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/pdf_editor/presentation/pdf_editor_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/shared/providers/app_providers.dart';
import '../../features/stamp/presentation/signature_screen.dart';
import '../../features/stamp/presentation/stamps_screen.dart';
import '../utils/platform_utils.dart';
import '../widgets/responsive_scaffold.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final onboardingComplete = ref.watch(
    settingsControllerProvider.select((settings) => settings.onboardingComplete),
  );

  return GoRouter(
    initialLocation: onboardingComplete ? '/home' : '/onboarding',
    redirect: (context, state) {
      final location = state.uri.path;
      if (!onboardingComplete && location != '/onboarding') {
        return '/onboarding';
      }
      if (onboardingComplete && location == '/onboarding') {
        return '/home';
      }
      if (location == '/') return onboardingComplete ? '/home' : '/onboarding';
      return null;
    },
    routes: [
      GoRoute(
        path: '/onboarding',
        pageBuilder: (context, state) => _fade(state, const OnboardingScreen()),
      ),
      ShellRoute(
        pageBuilder: (context, state, child) {
          return _fade(
            state,
            ResponsiveScaffold(location: state.uri.path, child: child),
          );
        },
        routes: [
          GoRoute(
            path: '/home',
            pageBuilder: (context, state) => _fade(state, const HomeScreen()),
          ),
          GoRoute(
            path: '/documents',
            pageBuilder: (context, state) => _fade(state, const DocumentsScreen()),
          ),
          GoRoute(
            path: '/stamps',
            pageBuilder: (context, state) => _fade(state, const StampsScreen()),
            routes: [
              GoRoute(
                path: 'signature',
                pageBuilder: (context, state) => _slide(state, const SignatureScreen()),
              ),
            ],
          ),
          GoRoute(
            path: '/settings',
            pageBuilder: (context, state) => _fade(state, const SettingsScreen()),
          ),
        ],
      ),
      GoRoute(
        path: '/editor/:id',
        pageBuilder: (context, state) {
          return _slide(
            state,
            PdfEditorScreen(documentId: state.pathParameters['id']!),
          );
        },
        routes: [
          GoRoute(
            path: 'export',
            pageBuilder: (context, state) {
              return _slide(
                state,
                ExportScreen(documentId: state.pathParameters['id']!),
              );
            },
          ),
        ],
      ),
    ],
  );
});

Page<void> _fade(GoRouterState state, Widget child) {
  if (PlatformUtils.isIOS) {
    return CupertinoPage<void>(key: state.pageKey, child: child);
  }
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      return FadeTransition(opacity: animation, child: child);
    },
  );
}

Page<void> _slide(GoRouterState state, Widget child) {
  if (PlatformUtils.isIOS) {
    return CupertinoPage<void>(key: state.pageKey, child: child);
  }
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final tween = Tween(begin: const Offset(0.04, 0), end: Offset.zero)
          .chain(CurveTween(curve: Curves.easeOutCubic));
      return FadeTransition(
        opacity: animation,
        child: SlideTransition(position: animation.drive(tween), child: child),
      );
    },
  );
}
