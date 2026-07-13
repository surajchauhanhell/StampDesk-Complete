import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';

import '../../features/shared/repositories/local_store.dart';

class AppBootstrap {
  const AppBootstrap._();

  static Future<void> initialize() async {
    if (kIsWeb) {
      await Hive.initFlutter();
    } else {
      final appDir = await getApplicationSupportDirectory();
      if (!appDir.existsSync()) {
        appDir.createSync(recursive: true);
      }
      Hive.init(appDir.path);
    }
    await LocalStore.open();
  }
}
