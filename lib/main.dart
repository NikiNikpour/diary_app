import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3_flutter_libs/sqlite3_flutter_libs.dart';
import 'package:synchronized/synchronized.dart';

import 'app/app.dart';
import 'app/router/diary_router.dart';
import 'app/theme/diary_theme.dart';
import 'core/database/app_database.dart';
import 'core/providers/diary_providers.dart';
import 'core/storage/photo_store.dart';
import 'features/backup/data/diary_backup.dart';
import 'features/categories/data/local_categories.dart';
import 'features/memories/data/local_memories.dart';
import 'features/security/data/pin_service.dart';
import 'features/settings/data/preferences.dart';
import 'shared/widgets/diary_widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppDatabase? opened;
  try {
    final prefs = DiaryPreferences(await SharedPreferences.getInstance());
    final pin = PinService(SecureCredentials(const FlutterSecureStorage(
      aOptions: AndroidOptions(encryptedSharedPreferences: true),
    )));
    var enabled = false;
    var initializationError = false;
    try {
      enabled = await pin.enabled();
    } catch (_) {
      initializationError = true;
    }
    final data = await getApplicationSupportDirectory();
    await data.create(recursive: true);
    if (Platform.isAndroid) await applyWorkaroundToOpenSqlite3OnOldAndroidVersions();
    final db = AppDatabase(NativeDatabase.createInBackground(File(p.join(data.path, 'diary.sqlite'))));
    opened = db;
    final storage = PhotoStore(data);
    final lock = Lock();
    final referenced = await db.select(db.memoryImages).get();
    await storage.reconcile(referenced.map((row) => row.relativePath).toSet());
    final gate = DiaryGate(
      onboarded: prefs.onboarded,
      enabled: enabled,
      initializationError: initializationError,
    );
    runApp(ProviderScope(
      overrides: [
        photoStore.overrideWithValue(storage),
        preferences.overrideWithValue(prefs),
        pinService.overrideWithValue(pin),
        memoryRepository.overrideWithValue(LocalMemories(db, storage, lock)),
        categoryRepository.overrideWithValue(LocalCategories(db, lock)),
        backupService.overrideWithValue(DiaryBackup(db, storage, lock)),
      ],
      child: DiaryApp(gate: gate, pin: pin),
    ));
  } catch (_) {
    await opened?.close();
    runApp(MaterialApp(
      locale: const Locale('fa'),
      supportedLocales: const [Locale('fa')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: diaryTheme(),
      home: const Scaffold(body: ErrorState()),
    ));
  }
}
