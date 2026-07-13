import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'package:window_manager/window_manager.dart';
import 'package:windows_single_instance/windows_single_instance.dart';

import 'core/config/app_bootstrap.dart';
import 'core/config/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/shared/models/document_record.dart';
import 'features/shared/providers/app_providers.dart';

final globalContainer = ProviderContainer();

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  
  if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
    await windowManager.ensureInitialized();
    WindowOptions windowOptions = const WindowOptions(
      size: Size(1200, 800),
      minimumSize: Size(1200, 800),
      center: true,
      title: 'StampDesk',
    );
    windowManager.waitUntilReadyToShow(windowOptions, () async {
      await windowManager.show();
      await windowManager.focus();
    });
  }

  await AppBootstrap.initialize();

  if (Platform.isWindows) {
    await WindowsSingleInstance.ensureSingleInstance(
      args,
      "stampdesk_single_instance",
      onSecondWindow: (newArgs) async {
        if (newArgs.isNotEmpty) {
          await _handleExternalFile(newArgs.first);
        }
      },
    );
  }

  if (args.isNotEmpty && Platform.isWindows) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _handleExternalFile(args.first);
    });
  }

  runApp(UncontrolledProviderScope(
    container: globalContainer,
    child: const StampDeskApp(),
  ));
}

Future<void> _handleExternalFile(String path) async {
  if (!File(path).existsSync()) return;
  
  final documentsController = globalContainer.read(documentsControllerProvider.notifier);
  final document = await documentsController.importFile(path);

  if (document != null) {
     final router = globalContainer.read(routerProvider);
     router.go('/editor/${document.id}');
     await windowManager.show();
     await windowManager.focus();
  }
}

class StampDeskApp extends ConsumerStatefulWidget {
  const StampDeskApp({super.key});

  @override
  ConsumerState<StampDeskApp> createState() => _StampDeskAppState();
}

class _StampDeskAppState extends ConsumerState<StampDeskApp> {
  StreamSubscription? _intentSub;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb && (Platform.isIOS || Platform.isAndroid)) {
      _initSharingIntent();
    }
  }

  void _initSharingIntent() {
    _intentSub = ReceiveSharingIntent.instance.getMediaStream().listen((List<SharedMediaFile> value) {
      if (value.isNotEmpty) {
        _handleExternalFile(value.first.path);
      }
    }, onError: (err) {
      debugPrint("getIntentDataStream error: $err");
    });

    ReceiveSharingIntent.instance.getInitialMedia().then((List<SharedMediaFile> value) {
      if (value.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _handleExternalFile(value.first.path);
        });
      }
    });
  }

  @override
  void dispose() {
    _intentSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final settings = ref.watch(settingsControllerProvider);
    final documents = ref.watch(documentsControllerProvider);
    final recent = documents.toList()..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final recentItems = recent.take(10).map((d) => PlatformMenuItem(
      label: d.name,
      onSelected: () => router.go('/editor/${d.id}'),
    )).toList();

    return MaterialApp.router(
      title: 'StampDesk',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: settings.darkMode ? ThemeMode.dark : ThemeMode.light,
      routerConfig: router,
      builder: (context, child) {
        if (kIsWeb || Platform.isAndroid || Platform.isIOS) return child ?? const SizedBox();
        return PlatformMenuBar(
          menus: <PlatformMenuItem>[
            PlatformMenu(
              label: 'File',
              menus: <PlatformMenuItem>[
                PlatformMenuItem(
                  label: 'Open',
                  shortcut: const SingleActivator(LogicalKeyboardKey.keyO, control: true),
                  onSelected: () async {
                    final doc = await ref.read(fileServiceProvider).pickDocument();
                    if (doc != null) {
                      router.go('/editor/${doc.id}');
                    }
                  },
                ),
                PlatformMenu(
                  label: 'Open Recent',
                  menus: recentItems.isEmpty
                      ? [const PlatformMenuItem(label: 'No recent files')]
                      : recentItems,
                ),
                PlatformMenuItem(
                  label: 'Save',
                  shortcut: const SingleActivator(LogicalKeyboardKey.keyS, control: true),
                  onSelected: () => globalEventController.add('save'),
                ),
                PlatformMenuItem(
                  label: 'Save As',
                  shortcut: const SingleActivator(LogicalKeyboardKey.keyS, control: true, shift: true),
                  onSelected: () => globalEventController.add('save_as'),
                ),
                PlatformMenuItem(
                  label: 'Export',
                  shortcut: const SingleActivator(LogicalKeyboardKey.keyE, control: true),
                  onSelected: () => globalEventController.add('export'),
                ),
                PlatformMenuItem(
                  label: 'Close',
                  shortcut: const SingleActivator(LogicalKeyboardKey.keyW, control: true),
                  onSelected: () => router.go('/documents'),
                ),
                if (PlatformProvidedMenuItem.hasMenu(PlatformProvidedMenuItemType.quit))
                  const PlatformProvidedMenuItem(type: PlatformProvidedMenuItemType.quit),
              ],
            ),
            PlatformMenu(
              label: 'StampDesk',
              menus: <PlatformMenuItem>[
                if (PlatformProvidedMenuItem.hasMenu(PlatformProvidedMenuItemType.about))
                  const PlatformProvidedMenuItem(type: PlatformProvidedMenuItemType.about),
              ],
            ),
          ],
          child: child ?? const SizedBox(),
        );
      },
    );
  }
}
