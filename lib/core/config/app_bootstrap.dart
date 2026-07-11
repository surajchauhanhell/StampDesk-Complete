import 'package:hive_flutter/hive_flutter.dart';

import '../../features/shared/repositories/local_store.dart';

class AppBootstrap {
  const AppBootstrap._();

  static Future<void> initialize() async {
    await Hive.initFlutter();
    await LocalStore.open();
  }
}
