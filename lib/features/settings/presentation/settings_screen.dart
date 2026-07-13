import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/snackbars.dart';
import '../../../core/widgets/glass_panel.dart';
import '../../shared/providers/app_providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsControllerProvider);
    final scheme = Theme.of(context).colorScheme;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 100),
        children: [
          Text(
            'Profile',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 16),
          GlassPanel(
            child: Row(
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(Icons.lock_rounded, color: scheme.primary),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(AppConstants.appName, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
                      Text('Offline first • No login • Local processing', style: TextStyle(color: scheme.onSurfaceVariant)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GlassPanel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  value: settings.darkMode,
                  onChanged: (value) => ref.read(settingsControllerProvider.notifier).toggleDarkMode(value),
                  secondary: const Icon(Icons.dark_mode_rounded),
                  title: const Text('Dark Mode'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.language_rounded),
                  title: const Text('Language'),
                  trailing: DropdownButton<String>(
                    value: settings.languageCode,
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(value: 'en', child: Text('English')),
                      DropdownMenuItem(value: 'hi', child: Text('Hindi')),
                      DropdownMenuItem(value: 'es', child: Text('Spanish')),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        ref.read(settingsControllerProvider.notifier).update(settings.copyWith(languageCode: value));
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GlassPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Auto Date', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: settings.addCurrentDate,
                  onChanged: (value) => ref.read(settingsControllerProvider.notifier).setDateEnabled(value),
                  title: const Text('Add Current Date'),
                ),
                DropdownButtonFormField<String>(
                  initialValue: settings.dateFormat,
                  decoration: const InputDecoration(labelText: 'Date format'),
                  items: const [
                    DropdownMenuItem(value: 'DD/MM/YYYY', child: Text('DD/MM/YYYY')),
                    DropdownMenuItem(value: 'MM/DD/YYYY', child: Text('MM/DD/YYYY')),
                    DropdownMenuItem(value: 'YYYY-MM-DD', child: Text('YYYY-MM-DD')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      ref.read(settingsControllerProvider.notifier).setDateFormat(value);
                    }
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.format_size_rounded),
                    Expanded(
                      child: Slider(
                        min: 8,
                        max: 28,
                        value: settings.dateFontSize,
                        onChanged: (value) => ref.read(settingsControllerProvider.notifier).setDateFontSize(value),
                      ),
                    ),
                    Text(settings.dateFontSize.toStringAsFixed(0)),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final color in [AppConstants.secondary, AppConstants.primary, AppConstants.success, AppConstants.danger, Colors.black])
                      InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => ref.read(settingsControllerProvider.notifier).setDateColor(color.toARGB32()),
                        child: CircleAvatar(radius: 16, backgroundColor: color),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GlassPanel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.backup_rounded),
                  title: const Text('Backup'),
                  subtitle: const Text('Export app metadata as JSON'),
                  onTap: () => _backup(context, ref),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.restore_rounded),
                  title: const Text('Restore'),
                  subtitle: const Text('Import a StampDesk backup JSON'),
                  onTap: () => _restore(context, ref),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GlassPanel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.info_rounded),
                  title: const Text('About'),
                  subtitle: const Text('Version 1.0.0'),
                  onTap: () => _showText(context, 'About StampDesk', 'StampDesk stamps documents locally on your device. No account, no upload, no server processing.'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.privacy_tip_rounded),
                  title: const Text('Privacy Policy'),
                  onTap: () => _showText(context, 'Privacy Policy', 'StampDesk stores documents, stamps, signatures, and settings locally on this device. The app does not upload files to a server.'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.policy_rounded),
                  title: const Text('Terms'),
                  onTap: () => _showText(context, 'Terms', 'Use StampDesk only on documents you have permission to edit. Review stamped documents before sending or filing them.'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _backup(BuildContext context, WidgetRef ref) async {
    try {
      final json = const JsonEncoder.withIndent('  ').convert(ref.read(localStoreProvider).exportData());
      final file = await ref.read(fileServiceProvider).exportFile('stampdesk_backup.json');
      if (file == null) return;
      await file.writeAsString(json);
      if (context.mounted) showAppSnackBar(context, 'Backup saved to ${file.path}');
    } catch (e) {
      if (context.mounted) showAppSnackBar(context, 'Export failed: $e');
    }
  }

  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      final file = result?.files.first;
      if (file == null) return;
      final bytes = await _readPickedFileBytes(file);
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map<String, dynamic>) throw const FormatException('Backup JSON is invalid');
      await ref.read(localStoreProvider).importData(decoded);
      ref.invalidate(settingsControllerProvider);
      ref.invalidate(stampsControllerProvider);
      ref.invalidate(documentsControllerProvider);
      if (context.mounted) showAppSnackBar(context, 'Backup restored');
    } catch (error) {
      if (context.mounted) showAppSnackBar(context, 'Restore failed: $error');
    }
  }

  Future<List<int>> _readPickedFileBytes(PlatformFile file) async {
    if (file.bytes != null) return file.bytes!;
    if (file.path == null) throw StateError('File bytes and path are null');
    return File(file.path!).readAsBytes();
  }

  void _showText(BuildContext context, String title, String message) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
        ],
      ),
    );
  }
}
