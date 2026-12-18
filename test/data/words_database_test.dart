import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/data/database/words_database.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAssetBundle extends CachingAssetBundle {
  _FakeAssetBundle(this.assets, {this.failingKeys = const {}});

  final Map<String, Uint8List> assets;
  final Set<String> failingKeys;
  final List<String> loadedKeys = [];

  @override
  Future<ByteData> load(String key) async {
    loadedKeys.add(key);
    if (failingKeys.contains(key)) {
      throw StateError('Simulated asset load failure for $key');
    }
    final bytes = assets[key];
    if (bytes == null) {
      throw StateError('Unexpected asset key: $key');
    }
    return ByteData.sublistView(bytes);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late String dbPath;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('words_database_test_');
    dbPath = p.join(tempDir.path, WordsDatabase.fileName);
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('WordsDatabase.syncAsset', () {
    test('copies bundled asset atomically on first launch and records version',
        () async {
      final expectedBytes = Uint8List.fromList([1, 2, 3, 4, 5]);
      final bundle = _FakeAssetBundle({WordsDatabase.assetPath: expectedBytes});
      final prefs = await SharedPreferences.getInstance();

      final wordsDb = WordsDatabase();
      await wordsDb.syncAsset(dbPath, bundle: bundle, prefs: prefs);

      expect(await File(dbPath).readAsBytes(), expectedBytes);
      expect(await File('$dbPath.tmp').exists(), isFalse);
      expect(prefs.getInt(WordsDatabase.versionKey), WordsDatabase.currentVersion);
      expect(bundle.loadedKeys, [WordsDatabase.assetPath]);
    });

    test('skips copy when on-device file exists and version is current',
        () async {
      final existingBytes = Uint8List.fromList([9, 9, 9]);
      await File(dbPath).writeAsBytes(existingBytes);
      SharedPreferences.setMockInitialValues({
        WordsDatabase.versionKey: WordsDatabase.currentVersion,
      });
      final prefs = await SharedPreferences.getInstance();
      final bundle = _FakeAssetBundle({
        WordsDatabase.assetPath: Uint8List.fromList([1, 2, 3]),
      });

      final wordsDb = WordsDatabase();
      await wordsDb.syncAsset(dbPath, bundle: bundle, prefs: prefs);

      expect(await File(dbPath).readAsBytes(), existingBytes);
      expect(bundle.loadedKeys, isEmpty);
    });

    test('replaces existing file atomically when version is bumped', () async {
      await File(dbPath).writeAsBytes([1, 1, 1]);
      SharedPreferences.setMockInitialValues({WordsDatabase.versionKey: 1});
      final prefs = await SharedPreferences.getInstance();
      final v2Bytes = Uint8List.fromList([2, 2, 2, 2]);
      final bundle = _FakeAssetBundle({WordsDatabase.assetPath: v2Bytes});

      final wordsDb = WordsDatabase();
      await wordsDb.syncAsset(dbPath, bundle: bundle, prefs: prefs, version: 2);

      expect(await File(dbPath).readAsBytes(), v2Bytes);
      expect(await File('$dbPath.tmp').exists(), isFalse);
      expect(prefs.getInt(WordsDatabase.versionKey), 2);
    });

    test('recovers when file is missing even if stored version is current',
        () async {
      SharedPreferences.setMockInitialValues({
        WordsDatabase.versionKey: WordsDatabase.currentVersion,
      });
      final prefs = await SharedPreferences.getInstance();
      final expectedBytes = Uint8List.fromList([4, 5, 6]);
      final bundle = _FakeAssetBundle({WordsDatabase.assetPath: expectedBytes});

      final wordsDb = WordsDatabase();
      await wordsDb.syncAsset(dbPath, bundle: bundle, prefs: prefs);

      expect(await File(dbPath).readAsBytes(), expectedBytes);
      expect(await File('$dbPath.tmp').exists(), isFalse);
    });

    test('overwrites stale .tmp file left from an interrupted prior write',
        () async {
      await File('$dbPath.tmp').writeAsBytes([99, 99, 99]);
      final prefs = await SharedPreferences.getInstance();
      final expectedBytes = Uint8List.fromList([7, 8, 9]);
      final bundle = _FakeAssetBundle({WordsDatabase.assetPath: expectedBytes});

      final wordsDb = WordsDatabase();
      await wordsDb.syncAsset(dbPath, bundle: bundle, prefs: prefs);

      expect(await File(dbPath).readAsBytes(), expectedBytes);
      expect(await File('$dbPath.tmp').exists(), isFalse);
      expect(prefs.getInt(WordsDatabase.versionKey), WordsDatabase.currentVersion);
    });

    test('preserves existing file and version when asset load fails', () async {
      final v1Bytes = Uint8List.fromList([1, 2, 3]);
      await File(dbPath).writeAsBytes(v1Bytes);
      SharedPreferences.setMockInitialValues({WordsDatabase.versionKey: 1});
      final prefs = await SharedPreferences.getInstance();
      final bundle = _FakeAssetBundle(
        const {},
        failingKeys: {WordsDatabase.assetPath},
      );

      final wordsDb = WordsDatabase();
      await expectLater(
        wordsDb.syncAsset(dbPath, bundle: bundle, prefs: prefs, version: 2),
        throwsStateError,
      );

      expect(await File(dbPath).readAsBytes(), v1Bytes);
      expect(await File('$dbPath.tmp').exists(), isFalse);
      expect(prefs.getInt(WordsDatabase.versionKey), 1);
    });

    test('cleans up .tmp file and does not bump version when rename fails',
        () async {
      // Create a directory at dbPath so writing to dbPath.tmp succeeds, then
      // renaming dbPath.tmp over dbPath throws a FileSystemException.
      await Directory(dbPath).create();
      final prefs = await SharedPreferences.getInstance();
      final bundle = _FakeAssetBundle({
        WordsDatabase.assetPath: Uint8List.fromList([1, 2, 3]),
      });

      final wordsDb = WordsDatabase();
      await expectLater(
        wordsDb.syncAsset(dbPath, bundle: bundle, prefs: prefs),
        throwsA(isA<FileSystemException>()),
      );

      expect(await File('$dbPath.tmp').exists(), isFalse);
      expect(prefs.getInt(WordsDatabase.versionKey), isNull);
    });
  });
}
