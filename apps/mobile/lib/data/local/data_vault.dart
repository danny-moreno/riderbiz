import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// ADR-003 §15 y §26.1 (05-12-2026): the workday data is kept encrypted on
/// the phone. The key lives in the Android Keystore (DataVault.kt); the
/// databases use SQLite3 Multiple Ciphers (MIT licence) and the workday
/// preferences are sealed with AES-GCM. Diagnostics carry results only.
class DataVault {
  const DataVault._();

  static const _channel = MethodChannel('riderbiz/vault');
  static const prefix = 'rbv1:';
  static Future<String?>? _key;

  /// Only on the phone: tests and other platforms keep plain storage.
  static bool get available =>
      !kIsWeb && Platform.isAndroid && Platform.environment['FLUTTER_TEST'] != 'true';

  static Future<String?> databaseKey() => _key ??= () async {
    try {
      final key = await _channel.invokeMethod<String>('databaseKey');
      return key != null && RegExp(r'^[0-9a-f]{64}$').hasMatch(key) ? key : null;
    } catch (_) {
      debugPrint('REAL_FLOW stage=vault key=error');
      return null;
    }
  }();

  static Future<String> seal(String text) async =>
      (await _channel.invokeMethod<String>('seal', {'text': text}))!;

  static Future<String> open(String text) async =>
      (await _channel.invokeMethod<String>('open', {'text': text}))!;
}

/// Whether [file] is a plain SQLite database that must be encrypted now.
Future<bool> _plainDatabase(File file) async {
  if (!await file.exists() || await file.length() < 16) return false;
  final raf = await file.open();
  try {
    final head = await raf.read(16);
    return String.fromCharCodes(head.take(15)) == 'SQLite format 3';
  } finally {
    await raf.close();
  }
}

/// The drift executor of [name], encrypted on the phone. A database left
/// plain by an earlier version is encrypted in place the first time.
QueryExecutor riderbizDatabaseExecutor(String name) {
  if (!DataVault.available) return driftDatabase(name: name);
  return LazyDatabase(() async {
    final key = await DataVault.databaseKey();
    if (key == null) return driftDatabase(name: name);
    final file = File('${(await getApplicationDocumentsDirectory()).path}/$name.sqlite');
    final plain = await _plainDatabase(file);
    debugPrint('REAL_FLOW stage=vault db=$name encrypt_now=$plain');
    return driftDatabase(name: name, native: DriftNativeOptions(setup: (db) {
      db.execute(plain ? "PRAGMA hexrekey='$key';" : "PRAGMA hexkey='$key';");
      db.select('SELECT count(*) FROM sqlite_master;');
    }));
  });
}
