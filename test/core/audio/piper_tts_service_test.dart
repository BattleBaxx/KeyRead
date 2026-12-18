// PiperTtsService requires a real ONNX model on disk and FlutterPcmSound
// platform channel — both unavailable in unit tests. Integration tests
// for this class live in integration_test/piper_tts_integration_test.dart
// (not yet written). The dispose() fixes are covered by code review and
// manual verification.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keyread/core/audio/pcm_cache.dart';
import 'package:keyread/core/audio/piper_config.dart';
import 'package:keyread/core/audio/piper_tts_service.dart';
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
  // `tokenizeIpa` lives on the pure-Dart PiperModelConfig so it can be verified
  // against the real bundled model without loading the ONNX runtime. It is
  // delegated to by PiperTtsService.tokenizeIpa.
  late PiperModelConfig config;

  setUpAll(() {
    final file = File('assets/tts/en_US-lessac-medium.onnx.json');
    final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    config = PiperModelConfig.fromJson(json);
  });

  group('PiperModelConfig', () {
    test('parses sample rate and inference scales from the bundled json', () {
      expect(config.sampleRate, 22050);
      expect(config.noiseScale, closeTo(0.667, 1e-9));
      expect(config.lengthScale, closeTo(1.0, 1e-9));
      expect(config.noiseW, closeTo(0.8, 1e-9));
    });

    test('derives BOS/PAD/EOS ids from the phoneme map', () {
      expect(config.bosId, 1); // "^"
      expect(config.padId, 0); // "_"
      expect(config.eosId, 2); // r"$"
    });
  });

  group('tokenizeIpa', () {
    test('wraps phoneme ids with BOS, interleaved PAD, and trailing EOS', () {
      // "hi" -> h = 20, i = 21.
      expect(
        config.tokenizeIpa('hi'),
        Int64List.fromList([1, 0, 20, 0, 21, 0, 2]),
      );
    });

    test('tokenizes a realistic IPA string with stress and vowel length', () {
      // "wˈɪnd" -> w=35, ˈ=120, ɪ=74, n=26, d=17.
      expect(
        config.tokenizeIpa('wˈɪnd'),
        Int64List.fromList([1, 0, 35, 0, 120, 0, 74, 0, 26, 0, 17, 0, 2]),
      );
    });

    test('skips unknown characters and reports them', () {
      final missing = <String>[];
      final ids = config.tokenizeIpa('h€i', onMissing: missing.add);

      expect(missing, ['€']);
      expect(ids, Int64List.fromList([1, 0, 20, 0, 21, 0, 2]));
    });

    test('returns BOS + PAD + EOS for an empty string', () {
      expect(config.tokenizeIpa(''), Int64List.fromList([1, 0, 2]));
    });
  });

  group('float32-to-PCM16 conversion', () {
    test('scales samples to Int16 and clamps out-of-range values', () {
      final pcm = float32ToPcm16(
        Float32List.fromList([0.0, 1.0, -1.0, 0.5, 2.0, -2.0]),
      );

      expect(pcm[0], 0);
      expect(pcm[1], 32767);
      expect(pcm[2], -32767);
      expect(pcm[3], 16384); // 0.5 * 32767 = 16383.5 -> round half away
      expect(pcm[4], 32767); // clamped
      expect(pcm[5], -32767); // clamped
    });

    test('encodes PCM16 as little-endian bytes', () {
      final bytes = pcm16ToLittleEndianBytes(
        Int16List.fromList([1, 0x1234, -2]),
      );

      expect(bytes, [0x01, 0x00, 0x34, 0x12, 0xFE, 0xFF]);
    });
  });

  group('padPcm16WithSilence', () {
    const sampleRate = 22050;
    // 22,050 Hz * 300 ms / 1000 = 6,615 samples of silence per side.
    const expectedPad = 6615;

    test('service defaults are 300 ms of silence on each end', () {
      expect(PiperTtsService.leadingSilenceMs, 300);
      expect(PiperTtsService.trailingSilenceMs, 300);
      expect(
        (sampleRate * PiperTtsService.leadingSilenceMs / 1000).round(),
        expectedPad,
      );
      expect(
        (sampleRate * PiperTtsService.trailingSilenceMs / 1000).round(),
        expectedPad,
      );
    });

    test('prepends and appends the exact zero-sample counts at 22,050 Hz', () {
      final pcm = Int16List.fromList([100, -200, 300, -400]);
      final padded = padPcm16WithSilence(
        pcm,
        sampleRate: sampleRate,
        leadingSilenceMs: PiperTtsService.leadingSilenceMs,
        trailingSilenceMs: PiperTtsService.trailingSilenceMs,
      );

      expect(padded.length, expectedPad * 2 + pcm.length);
      expect(
        padded.sublist(0, expectedPad),
        everyElement(0),
        reason: 'leading silence must be zero samples',
      );
      expect(
        padded.sublist(expectedPad + pcm.length),
        everyElement(0),
        reason: 'trailing silence must be zero samples',
      );
    });

    test('preserves the middle samples untouched and in order', () {
      final pcm = Int16List.fromList([0, 32767, -32768, 1234, -1234]);
      final padded = padPcm16WithSilence(
        pcm,
        sampleRate: sampleRate,
        leadingSilenceMs: PiperTtsService.leadingSilenceMs,
        trailingSilenceMs: PiperTtsService.trailingSilenceMs,
      );

      expect(padded.sublist(expectedPad, expectedPad + pcm.length), pcm);
      // The source buffer is never mutated.
      expect(pcm.length, 5);
      expect(pcm, Int16List.fromList([0, 32767, -32768, 1234, -1234]));
    });

    test('handles an empty clip and zero-length padding', () {
      final paddedZeroPadding = padPcm16WithSilence(
        Int16List.fromList([7, -7]),
        sampleRate: sampleRate,
        leadingSilenceMs: 0,
        trailingSilenceMs: 0,
      );
      expect(paddedZeroPadding, Int16List.fromList([7, -7]));

      final paddedEmptyClip = padPcm16WithSilence(
        Int16List(0),
        sampleRate: sampleRate,
        leadingSilenceMs: 300,
        trailingSilenceMs: 300,
      );
      expect(paddedEmptyClip.length, expectedPad * 2);
      expect(paddedEmptyClip, everyElement(0));
    });

    test('scales the padding with the configured sample rate', () {
      final padded = padPcm16WithSilence(
        Int16List.fromList([1]),
        sampleRate: 16000,
        leadingSilenceMs: 300,
        trailingSilenceMs: 300,
      );

      // 16,000 Hz * 300 ms / 1000 = 4,800 samples per side.
      expect(padded.length, 4800 * 2 + 1);
      expect(padded[4800], 1);
    });
  });

  group('PcmBufferCache (repeat-tap PCM cache)', () {
    test('service cache capacity is 32 entries', () {
      expect(PiperTtsService.pcmCacheCapacity, 32);
    });

    test('keys combine the IPA string and slow flag', () {
      expect(PcmBufferCache.keyFor('ˈwɪnd', slow: false), 'ˈwɪnd|false');
      expect(PcmBufferCache.keyFor('ˈwɪnd', slow: true), 'ˈwɪnd|true');
      expect(
        PcmBufferCache.keyFor('ˈwɪnd', slow: false),
        isNot(PcmBufferCache.keyFor('ˈwɪnd', slow: true)),
      );
    });

    test('returns the cached buffer for a repeat key', () {
      final cache = PcmBufferCache(capacity: PiperTtsService.pcmCacheCapacity);
      final pcm = Int16List.fromList([1, 2, 3]);
      final key = PcmBufferCache.keyFor('ˈwɪnd', slow: false);

      cache.put(key, pcm);

      expect(cache.length, 1);
      expect(cache.containsKey(key), isTrue);
      expect(cache[key], same(pcm));
      // Repeated lookups keep hitting the same buffer.
      expect(cache[key], same(pcm));
      expect(
        cache[PcmBufferCache.keyFor('ˈwɪnd', slow: true)],
        isNull,
        reason: 'slow and normal renders are cached separately',
      );
    });

    test('evicts the least recently used entry beyond the 32-entry cap', () {
      final cache = PcmBufferCache(capacity: PiperTtsService.pcmCacheCapacity);
      for (var i = 0; i < PiperTtsService.pcmCacheCapacity; i++) {
        cache.put('key$i', Int16List.fromList([i]));
      }
      expect(cache.length, 32);

      // Touch the coldest key so it becomes the most recently used.
      expect(cache['key0'], isNotNull);

      // One more insert must evict exactly one entry: the coldest (key1).
      cache.put('key32', Int16List.fromList([32]));

      expect(cache.length, 32);
      expect(cache.containsKey('key0'), isTrue);
      expect(cache.containsKey('key1'), isFalse);
      expect(cache.containsKey('key32'), isTrue);
    });

    test('stays at the cap when the same key is re-inserted', () {
      final cache = PcmBufferCache(capacity: 32);
      for (var i = 0; i < 32; i++) {
        cache.put('key$i', Int16List.fromList([i]));
      }

      cache.put('key31', Int16List.fromList([999]));

      expect(cache.length, 32);
      expect(cache['key31'], Int16List.fromList([999]));
    });

    test('clear drops every cached buffer', () {
      final cache = PcmBufferCache(capacity: 32)
        ..put('a|false', Int16List.fromList([1]))
        ..put('b|false', Int16List.fromList([2]));

      cache.clear();

      expect(cache.length, 0);
      expect(cache['a|false'], isNull);
    });
  });

  group('clip timing helpers', () {
    test('converts sample counts to durations at 22,050 Hz', () {
      expect(pcm16DurationOfSampleCount(22050, 22050), const Duration(seconds: 1));
      expect(
        pcm16DurationOfSampleCount(6615, 22050),
        const Duration(milliseconds: 300),
      );
      expect(pcm16DurationOfSampleCount(0, 22050), Duration.zero);
      expect(pcm16DurationOfSampleCount(-5, 22050), Duration.zero);
      expect(pcm16DurationOfSampleCount(100, 0), Duration.zero);
    });

    test('padded clip duration includes the leading and trailing silence', () {
      final pcm = padPcm16WithSilence(
        Int16List.fromList(List<int>.filled(2205, 1000)),
        sampleRate: 22050,
        leadingSilenceMs: 300,
        trailingSilenceMs: 300,
      );

      // 100 ms of audio + 600 ms of padding.
      expect(pcm16Duration(pcm, 22050), const Duration(milliseconds: 700));
    });
  });

  group('PiperTtsService.syncModelAssets', () {
    const modelAsset =
        '${PiperTtsService.assetPrefix}/${PiperTtsService.modelFileName}';
    const configAsset =
        '${PiperTtsService.assetPrefix}/${PiperTtsService.configFileName}';

    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('piper_tts_sync_test_');
      SharedPreferences.setMockInitialValues({});
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('copies model and config atomically on first launch and records version',
        () async {
      final modelBytes = Uint8List.fromList([10, 20, 30]);
      final configBytes = Uint8List.fromList([40, 50, 60]);
      final bundle = _FakeAssetBundle({
        modelAsset: modelBytes,
        configAsset: configBytes,
      });
      final prefs = await SharedPreferences.getInstance();

      final result = await PiperTtsService.syncModelAssets(
        tempDir.path,
        bundle: bundle,
        prefs: prefs,
      );

      expect(result.modelPath, p.join(tempDir.path, PiperTtsService.modelFileName));
      expect(result.configPath, p.join(tempDir.path, PiperTtsService.configFileName));
      expect(await File(result.modelPath).readAsBytes(), modelBytes);
      expect(await File(result.configPath).readAsBytes(), configBytes);
      expect(await File('${result.modelPath}.tmp').exists(), isFalse);
      expect(await File('${result.configPath}.tmp').exists(), isFalse);
      expect(
        prefs.getInt(PiperTtsService.modelVersionKey),
        PiperTtsService.currentModelVersion,
      );
      expect(bundle.loadedKeys, [modelAsset, configAsset]);
    });

    test('skips copy when both files exist and version is current', () async {
      final modelPath = p.join(tempDir.path, PiperTtsService.modelFileName);
      final configPath = p.join(tempDir.path, PiperTtsService.configFileName);
      await File(modelPath).writeAsBytes([1, 2]);
      await File(configPath).writeAsBytes([3, 4]);
      SharedPreferences.setMockInitialValues({
        PiperTtsService.modelVersionKey: PiperTtsService.currentModelVersion,
      });
      final prefs = await SharedPreferences.getInstance();
      final bundle = _FakeAssetBundle({
        modelAsset: Uint8List.fromList([9, 9]),
        configAsset: Uint8List.fromList([8, 8]),
      });

      await PiperTtsService.syncModelAssets(
        tempDir.path,
        bundle: bundle,
        prefs: prefs,
      );

      expect(await File(modelPath).readAsBytes(), [1, 2]);
      expect(await File(configPath).readAsBytes(), [3, 4]);
      expect(bundle.loadedKeys, isEmpty);
    });

    test('replaces both files atomically when model version is bumped',
        () async {
      final modelPath = p.join(tempDir.path, PiperTtsService.modelFileName);
      final configPath = p.join(tempDir.path, PiperTtsService.configFileName);
      await File(modelPath).writeAsBytes([1]);
      await File(configPath).writeAsBytes([1]);
      SharedPreferences.setMockInitialValues({
        PiperTtsService.modelVersionKey: 1,
      });
      final prefs = await SharedPreferences.getInstance();
      final v2Model = Uint8List.fromList([2, 2, 2]);
      final v2Config = Uint8List.fromList([3, 3, 3]);
      final bundle = _FakeAssetBundle({
        modelAsset: v2Model,
        configAsset: v2Config,
      });

      await PiperTtsService.syncModelAssets(
        tempDir.path,
        bundle: bundle,
        prefs: prefs,
        version: 2,
      );

      expect(await File(modelPath).readAsBytes(), v2Model);
      expect(await File(configPath).readAsBytes(), v2Config);
      expect(await File('$modelPath.tmp').exists(), isFalse);
      expect(await File('$configPath.tmp').exists(), isFalse);
      expect(prefs.getInt(PiperTtsService.modelVersionKey), 2);
    });

    test('restores only a missing file when version is current', () async {
      final modelPath = p.join(tempDir.path, PiperTtsService.modelFileName);
      final configPath = p.join(tempDir.path, PiperTtsService.configFileName);
      await File(modelPath).writeAsBytes([1, 2, 3]);
      SharedPreferences.setMockInitialValues({
        PiperTtsService.modelVersionKey: PiperTtsService.currentModelVersion,
      });
      final prefs = await SharedPreferences.getInstance();
      final bundle = _FakeAssetBundle({
        modelAsset: Uint8List.fromList([9, 9, 9]),
        configAsset: Uint8List.fromList([4, 5, 6]),
      });

      await PiperTtsService.syncModelAssets(
        tempDir.path,
        bundle: bundle,
        prefs: prefs,
      );

      expect(await File(modelPath).readAsBytes(), [1, 2, 3]);
      expect(await File(configPath).readAsBytes(), [4, 5, 6]);
      expect(bundle.loadedKeys, [configAsset]);
    });

    test('overwrites stale .tmp files from an interrupted prior write',
        () async {
      final modelPath = p.join(tempDir.path, PiperTtsService.modelFileName);
      final configPath = p.join(tempDir.path, PiperTtsService.configFileName);
      await File('$modelPath.tmp').writeAsBytes([99]);
      await File('$configPath.tmp').writeAsBytes([99]);
      final prefs = await SharedPreferences.getInstance();
      final bundle = _FakeAssetBundle({
        modelAsset: Uint8List.fromList([7, 7]),
        configAsset: Uint8List.fromList([8, 8]),
      });

      await PiperTtsService.syncModelAssets(
        tempDir.path,
        bundle: bundle,
        prefs: prefs,
      );

      expect(await File(modelPath).readAsBytes(), [7, 7]);
      expect(await File(configPath).readAsBytes(), [8, 8]);
      expect(await File('$modelPath.tmp').exists(), isFalse);
      expect(await File('$configPath.tmp').exists(), isFalse);
      expect(
        prefs.getInt(PiperTtsService.modelVersionKey),
        PiperTtsService.currentModelVersion,
      );
    });

    test('does not bump version when config copy fails mid-upgrade', () async {
      final modelPath = p.join(tempDir.path, PiperTtsService.modelFileName);
      final configPath = p.join(tempDir.path, PiperTtsService.configFileName);
      await File(modelPath).writeAsBytes([1]);
      await File(configPath).writeAsBytes([1]);
      SharedPreferences.setMockInitialValues({
        PiperTtsService.modelVersionKey: 1,
      });
      final prefs = await SharedPreferences.getInstance();
      final bundle = _FakeAssetBundle(
        {modelAsset: Uint8List.fromList([2])},
        failingKeys: {configAsset},
      );

      await expectLater(
        PiperTtsService.syncModelAssets(
          tempDir.path,
          bundle: bundle,
          prefs: prefs,
          version: 2,
        ),
        throwsStateError,
      );

      expect(await File('$configPath.tmp').exists(), isFalse);
      expect(prefs.getInt(PiperTtsService.modelVersionKey), 1);
    });

    test('cleans up .tmp file and does not bump version when rename fails',
        () async {
      final modelPath = p.join(tempDir.path, PiperTtsService.modelFileName);
      await Directory(modelPath).create();
      final prefs = await SharedPreferences.getInstance();
      final bundle = _FakeAssetBundle({
        modelAsset: Uint8List.fromList([1, 2, 3]),
        configAsset: Uint8List.fromList([4, 5, 6]),
      });

      await expectLater(
        PiperTtsService.syncModelAssets(
          tempDir.path,
          bundle: bundle,
          prefs: prefs,
        ),
        throwsA(isA<FileSystemException>()),
      );

      expect(await File('$modelPath.tmp').exists(), isFalse);
      expect(prefs.getInt(PiperTtsService.modelVersionKey), isNull);
    });
  });

  group('PiperTtsService PCM setup lifecycle & activeId (CR-10 / CR-16)', () {
    test('calls pcmSetup once across repeated speakIpa calls until stop()',
        () async {
      var setupCalls = 0;
      var releaseCalls = 0;
      var feedCalls = 0;

      final service = PiperTtsService.forTesting(
        config: config,
        pcmSetup: ({required sampleRate, required channelCount}) async {
          setupCalls++;
          expect(sampleRate, config.sampleRate);
          expect(channelCount, PiperTtsService.channelCount);
        },
        pcmFeed: (_) async => feedCalls++,
        pcmRelease: () async => releaseCalls++,
        synthesizer: (ipa, {required slow}) async => Float32List(100),
      );
      addTearDown(service.dispose);

      await service.speakIpa('hi', activeId: 'chunk_1_0');
      expect(setupCalls, 1);
      expect(feedCalls, 1);
      expect(service.activeId, 'chunk_1_0');

      // Second utterance reuses initialized session without calling setup again.
      await service.speakIpa('hi', activeId: 'word_1');
      expect(setupCalls, 1);
      expect(feedCalls, 2);
      expect(service.activeId, 'word_1');

      // stop() releases the session and resets the setup guard.
      await service.stop();
      expect(releaseCalls, 1);
      expect(service.isSpeaking, isFalse);
      expect(service.activeId, isNull);

      // Next utterance re-runs setup once.
      await service.speakIpa('hi');
      expect(setupCalls, 2);
      expect(service.activeId, 'hi');
    });

    test('retries pcmSetup on next utterance if initial setup fails', () async {
      var setupAttempts = 0;

      final service = PiperTtsService.forTesting(
        config: config,
        pcmSetup: ({required sampleRate, required channelCount}) async {
          setupAttempts++;
          if (setupAttempts == 1) {
            throw StateError('audio session busy');
          }
        },
        pcmFeed: (_) async {},
        pcmRelease: () async {},
        synthesizer: (ipa, {required slow}) async => Float32List(100),
      );
      addTearDown(service.dispose);

      await expectLater(service.speakIpa('hi'), throwsStateError);
      expect(setupAttempts, 1);
      expect(service.isSpeaking, isFalse);

      await service.speakIpa('hi');
      expect(setupAttempts, 2);
    });
  });
}
