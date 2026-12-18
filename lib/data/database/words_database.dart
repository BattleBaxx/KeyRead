import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

/// Manages the bundled, strictly read-only phonics database.
///
/// On first launch (or after a database version bump) the bundled asset at
/// [assetPath] is copied into the app's databases directory and opened with
/// `readOnly: true`. The on-device copy is never written to after that, so
/// user state always lives in [UserDatabase]'s `user_data.db`.
class WordsDatabase {
  /// File name used on disk (`<databasesPath>/words.db`).
  static const String fileName = 'words.db';

  /// Asset path of the bundled database.
  static const String assetPath = 'assets/db/words.db';

  /// Bump this when [assetPath] changes so future app updates replace the
  /// on-device copy without touching `user_data.db`.
  static const int currentVersion = 1;

  static const String _versionKey = 'words_db_version';

  Future<Database>? _openFuture;

  /// Opens (and on first launch provisions) the read-only words database.
  ///
  /// Concurrent callers all await the same [Future], preventing duplicate
  /// database instances from being opened and leaked.
  Future<Database> open() => _openFuture ??= _open();

  Future<Database> _open() async {
    final databasesPath = await getDatabasesPath();
    final dbPath = p.join(databasesPath, fileName);
    await _syncAsset(dbPath);

    return openDatabase(
      dbPath,
      options: OpenDatabaseOptions(readOnly: true),
    );
  }

  /// Copies the bundled asset to [dbPath] when the on-device copy is missing
  /// or belongs to a version older than [currentVersion].
  Future<void> _syncAsset(String dbPath) async {
    final prefs = await SharedPreferences.getInstance();
    final storedVersion = prefs.getInt(_versionKey) ?? 0;
    final file = File(dbPath);
    final needsCopy = storedVersion < currentVersion || !await file.exists();
    if (!needsCopy) return;

    final data = await rootBundle.load(assetPath);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      flush: true,
    );
    await prefs.setInt(_versionKey, currentVersion);
  }

  /// Closes the underlying database if it is open.
  Future<void> close() async {
    final future = _openFuture;
    _openFuture = null;
    if (future == null) return;
    final database = await future;
    await database.close();
  }
}
