import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:flutter_pcm_sound/flutter_pcm_sound.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:onnxruntime/onnxruntime.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pcm_cache.dart';
import 'piper_config.dart';

/// Immutable playback state exposed for UI highlight synchronization.
class PiperPlaybackState {
  const PiperPlaybackState({this.activeId, this.isSpeaking = false});

  /// The IPA string currently being spoken, or `null` when idle.
  final String? activeId;

  /// Whether audio is currently playing.
  final bool isSpeaking;

  @override
  bool operator ==(Object other) {
    return other is PiperPlaybackState &&
        other.activeId == activeId &&
        other.isSpeaking == isSpeaking;
  }

  @override
  int get hashCode => Object.hash(activeId, isSpeaking);
}

/// Runs one Piper inference session inside a background worker isolate.
///
/// ONNX inference is synchronous native work. Running it on the main isolate
/// (which also drives UI/input) froze the interface for seconds per utterance
/// and triggered Android ANRs ("app is not responding"). The worker isolate
/// owns its own [OrtSession] (native handles cannot cross isolates) and
/// returns synthesized float32 samples to the main isolate, which keeps sole
/// ownership of PCM playback (`FlutterPcmSound` platform channel).
void _piperWorkerMain(List<Object?> args) {
  final SendPort mainPort = args[0] as SendPort;
  final String modelPath = args[1] as String;
  final Map<String, dynamic> configJson =
      (args[2] as Map).cast<String, dynamic>();

  late final PiperModelConfig config;
  late final OrtSession session;
  late final OrtSessionOptions sessionOptions;
  try {
    config = PiperModelConfig.fromJson(configJson);
    OrtEnv.instance.init();
    sessionOptions = OrtSessionOptions()
      ..setIntraOpNumThreads(1)
      ..setInterOpNumThreads(1)
      ..setSessionGraphOptimizationLevel(GraphOptimizationLevel.ortEnableAll);
    session = OrtSession.fromFile(File(modelPath), sessionOptions);
  } catch (error) {
    mainPort.send(<Object?>['error', '$error']);
    return;
  }

  final ReceivePort commands = ReceivePort();
  mainPort.send(<Object?>['ready', commands.sendPort]);

  commands.listen((dynamic message) {
    if (message is! List || message.isEmpty) return;
    if (message.first == 'shutdown') {
      session.release();
      sessionOptions.release();
      OrtEnv.instance.release();
      commands.close();
      Isolate.exit();
    }
    // Request shape: [requestId, ipa, slow]
    final int requestId = message[0] as int;
    final String ipa = message[1] as String;
    final bool slow = message[2] as bool;
    try {
      final ids = config.tokenizeIpa(ipa);
      final samples = _synthesizeWithSession(
        session,
        config,
        ids,
        slow: slow,
      );
      mainPort.send(<Object?>[requestId, samples, null]);
    } catch (error) {
      mainPort.send(<Object?>[requestId, null, '$error']);
    }
  });
}

/// Runs the Piper model for [ids] and returns the raw float32 audio samples.
Float32List _synthesizeWithSession(
  OrtSession session,
  PiperModelConfig config,
  Int64List ids, {
  required bool slow,
}) {
  final effectiveLengthScale =
      slow ? config.lengthScale * 1.35 : config.lengthScale;

  final input =
      OrtValueTensor.createTensorWithDataList(ids, [1, ids.length]);
  final inputLengths = OrtValueTensor.createTensorWithDataList(
    Int64List.fromList([ids.length]),
    [1],
  );
  final scales = OrtValueTensor.createTensorWithDataList(
    Float32List.fromList(
      [config.noiseScale, effectiveLengthScale, config.noiseW],
    ),
    [3],
  );
  final runOptions = OrtRunOptions();

  List<OrtValue?>? outputs;
  try {
    outputs = session.run(runOptions, {
      'input': input,
      'input_lengths': inputLengths,
      'scales': scales,
    });

    final output = outputs.firstOrNull;
    // Output tensor shape is [1, 1, N]; depending on the bundled
    // libonnxruntime version the Dart value arrives nested 2-4 levels
    // deep (List<List<List<List<double>>>> with ORT 1.28). Unwrap any
    // nesting depth down to the flat sample list.
    Object? value = output?.value;
    while (value is List && value.isNotEmpty && value.first is List) {
      value = value.first;
    }
    if (value is List) {
      return Float32List.fromList(
        value.map((sample) => (sample as num).toDouble()).toList(),
      );
    }
    throw StateError('Unexpected Piper output type: ${output?.value.runtimeType}');
  } finally {
    input.release();
    inputLengths.release();
    scales.release();
    runOptions.release();
    outputs?.forEach((output) => output?.release());
  }
}

/// Signature for initializing the platform PCM audio session.
typedef PcmSetupFn = Future<void> Function({
  required int sampleRate,
  required int channelCount,
});

/// Signature for feeding a PCM16 buffer to the platform audio player.
typedef PcmFeedFn = Future<void> Function(PcmArrayInt16 buffer);

/// Signature for releasing the platform PCM audio session.
typedef PcmReleaseFn = Future<void> Function();

/// Offline text-to-speech engine backed by the bundled Piper ONNX model.
///
/// Synthesizes speech directly from IPA strings stored in `words.db` and plays
/// the resulting PCM16 audio without any network access.
///
/// Synthesis runs in a dedicated background isolate (see [_piperWorkerMain])
/// so the UI isolate never blocks on ONNX inference.
class PiperTtsService {
  PiperTtsService._({
    required this.config,
    PcmSetupFn? pcmSetup,
    PcmFeedFn? pcmFeed,
    PcmReleaseFn? pcmRelease,
    Future<Float32List> Function(String ipa, {required bool slow})?
        synthesizer,
  })  : _pcmSetup = pcmSetup ?? FlutterPcmSound.setup,
        _pcmFeed = pcmFeed ?? FlutterPcmSound.feed,
        _pcmRelease = pcmRelease ?? FlutterPcmSound.release,
        _synthesizerOverride = synthesizer;

  /// Creates a [PiperTtsService] with injectable audio/synthesis hooks for
  /// tests without touching platform channels or loading an ONNX model.
  @visibleForTesting
  factory PiperTtsService.forTesting({
    required PiperModelConfig config,
    PcmSetupFn? pcmSetup,
    PcmFeedFn? pcmFeed,
    PcmReleaseFn? pcmRelease,
    Future<Float32List> Function(String ipa, {required bool slow})?
        synthesizer,
  }) {
    return PiperTtsService._(
      config: config,
      pcmSetup: pcmSetup,
      pcmFeed: pcmFeed,
      pcmRelease: pcmRelease,
      synthesizer: synthesizer,
    );
  }

  /// Bundled voice model asset names (verified against `assets/tts/`).
  static const String modelFileName = 'en_US-lessac-medium.onnx';
  static const String configFileName = 'en_US-lessac-medium.onnx.json';
  static const String assetPrefix = 'assets/tts';
  static const int channelCount = 1;

  /// Bump this when the bundled voice model or config changes so future app
  /// updates replace the on-device copies.
  static const int currentModelVersion = 1;

  /// [SharedPreferences] key storing the version of the synced Piper model.
  static const String modelVersionKey = 'piper_model_version';

  /// Silence (ms) prepended to every synthesized clip so the waveform onset is
  /// never clipped by audio-buffer scheduling.
  /// At 22,050 Hz this is 6,615 zero samples.
  static const int leadingSilenceMs = 300;

  /// Silence (ms) appended to every synthesized clip so the final phoneme
  /// decays cleanly instead of being cut off.
  /// At 22,050 Hz this is 6,615 zero samples.
  static const int trailingSilenceMs = 300;

  /// How many finalized PCM clips are kept for instant repeat taps.
  static const int pcmCacheCapacity = 32;

  /// Extra delay (ms) added after the computed clip duration before clearing
  /// [isSpeaking], to account for audio-buffer scheduling latency.
  static const int _playbackTailMs = 50;

  /// How long to wait for the worker isolate to load the ONNX session.
  static const Duration _workerStartTimeout = Duration(seconds: 60);

  final PiperModelConfig config;
  final PcmSetupFn _pcmSetup;
  final PcmFeedFn _pcmFeed;
  final PcmReleaseFn _pcmRelease;
  final Future<Float32List> Function(String ipa, {required bool slow})?
      _synthesizerOverride;

  /// Reactive playback state (see [isSpeaking] and [activeId]).
  final ValueNotifier<PiperPlaybackState> playbackState =
      ValueNotifier(const PiperPlaybackState());

  /// The identifier currently being spoken, or `null` when idle.
  String? get activeId => playbackState.value.activeId;

  /// Whether audio is currently playing.
  bool get isSpeaking => playbackState.value.isSpeaking;

  int _generation = 0;
  bool _disposed = false;
  int? _pcmSetupSampleRate;
  int? _pcmSetupChannelCount;

  Isolate? _workerIsolate;
  SendPort? _workerPort;
  ReceivePort? _replyPort;
  StreamSubscription<dynamic>? _replySubscription;
  Completer<SendPort>? _readyCompleter;
  final Map<int, Completer<Float32List>> _pendingSyntheses =
      <int, Completer<Float32List>>{};
  int _nextRequestId = 0;

  /// Final padded PCM16 clips keyed by `'$ipa|$slow'`, so re-tapping a keycap
  /// replays instantly instead of re-running inference.
  final PcmBufferCache _pcmCache =
      PcmBufferCache(capacity: pcmCacheCapacity);

  /// Copies the bundled voice assets to the app support directory, parses the
  /// model config, and spawns the background synthesis isolate.
  static Future<PiperTtsService> create() async {
    final supportDir = await getApplicationSupportDirectory();
    final (:modelPath, :configPath) = await syncModelAssets(supportDir.path);

    final configJson =
        jsonDecode(await File(configPath).readAsString()) as Map<String, dynamic>;
    final config = PiperModelConfig.fromJson(configJson);

    final service = PiperTtsService._(config: config);
    await service._ensurePcmSetup();
    await service._startWorker(modelPath, configJson);
    return service;
  }

  /// Initializes the PCM audio session once for the current audio parameters.
  ///
  /// Subsequent calls with matching parameters are no-ops until [stop] or
  /// [dispose] releases the session.
  Future<void> _ensurePcmSetup() async {
    if (_pcmSetupSampleRate == config.sampleRate &&
        _pcmSetupChannelCount == channelCount) {
      return;
    }
    await _pcmSetup(
      sampleRate: config.sampleRate,
      channelCount: channelCount,
    );
    _pcmSetupSampleRate = config.sampleRate;
    _pcmSetupChannelCount = channelCount;
  }

  /// Copies the bundled ONNX model and config into [directoryPath] atomically
  /// (via `.tmp` files + rename) when either file is missing or the stored
  /// model version is older than [version].
  ///
  /// Writing to `<path>.tmp` before renaming ensures an interrupted write never
  /// leaves a truncated model or config at the final path.
  static Future<({String modelPath, String configPath})> syncModelAssets(
    String directoryPath, {
    AssetBundle? bundle,
    SharedPreferences? prefs,
    int version = currentModelVersion,
  }) async {
    final modelPath = p.join(directoryPath, modelFileName);
    final configPath = p.join(directoryPath, configFileName);

    final resolvedPrefs = prefs ?? await SharedPreferences.getInstance();
    final storedVersion = resolvedPrefs.getInt(modelVersionKey) ?? 0;
    final versionOutdated = storedVersion < version;

    final modelNeedsCopy = versionOutdated || !await File(modelPath).exists();
    final configNeedsCopy = versionOutdated || !await File(configPath).exists();
    if (!modelNeedsCopy && !configNeedsCopy) {
      return (modelPath: modelPath, configPath: configPath);
    }

    final resolvedBundle = bundle ?? rootBundle;
    if (modelNeedsCopy) {
      await _writeAssetAtomically(
        resolvedBundle,
        '$assetPrefix/$modelFileName',
        modelPath,
      );
    }
    if (configNeedsCopy) {
      await _writeAssetAtomically(
        resolvedBundle,
        '$assetPrefix/$configFileName',
        configPath,
      );
    }
    await resolvedPrefs.setInt(modelVersionKey, version);
    return (modelPath: modelPath, configPath: configPath);
  }

  static Future<void> _writeAssetAtomically(
    AssetBundle bundle,
    String assetPath,
    String filePath,
  ) async {
    final file = File(filePath);
    final data = await bundle.load(assetPath);
    await file.parent.create(recursive: true);
    final tmpFile = File('$filePath.tmp');
    try {
      await tmpFile.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        flush: true,
      );
      await tmpFile.rename(filePath);
    } catch (_) {
      try {
        if (await tmpFile.exists()) {
          await tmpFile.delete();
        }
      } catch (_) {
        // Best-effort cleanup; rethrow the original error.
      }
      rethrow;
    }
  }

  Future<void> _startWorker(
    String modelPath,
    Map<String, dynamic> configJson,
  ) async {
    final replyPort = ReceivePort();
    _replyPort = replyPort;
    final readyCompleter = Completer<SendPort>();
    _readyCompleter = readyCompleter;
    _replySubscription = replyPort.listen(_onWorkerMessage);

    _workerIsolate = await Isolate.spawn(
      _piperWorkerMain,
      <Object?>[replyPort.sendPort, modelPath, configJson],
      debugName: 'piper-tts-worker',
    );

    _workerPort = await readyCompleter.future.timeout(
      _workerStartTimeout,
      onTimeout: () {
        _workerIsolate?.kill(priority: Isolate.immediate);
        _workerIsolate = null;
        _replySubscription?.cancel();
        _replySubscription = null;
        _replyPort?.close();
        _replyPort = null;
        _readyCompleter = null;
        throw TimeoutException(
          'Piper synthesis isolate did not start',
          _workerStartTimeout,
        );
      },
    );
  }

  void _onWorkerMessage(dynamic message) {
    if (message is! List || message.isEmpty) return;
    final kind = message.first;
    if (kind == 'ready') {
      final completer = _readyCompleter;
      _readyCompleter = null;
      if (completer != null && !completer.isCompleted) {
        completer.complete(message[1] as SendPort);
      }
      return;
    }
    if (kind == 'error') {
      final completer = _readyCompleter;
      _readyCompleter = null;
      if (completer != null && !completer.isCompleted) {
        completer.completeError(StateError('${message[1]}'));
      }
      return;
    }
    // Synthesis reply: [requestId, samplesOrNull, errorOrNull]
    final int requestId = kind as int;
    final completer = _pendingSyntheses.remove(requestId);
    if (completer == null || completer.isCompleted) return;
    final error = message[2];
    if (error != null) {
      completer.completeError(StateError('$error'));
    } else {
      completer.complete(message[1] as Float32List);
    }
  }

  /// Tokenizes [ipa] into Piper's input-id sequence, skipping unknown phonemes.
  Int64List tokenizeIpa(String ipa) {
    return config.tokenizeIpa(ipa, onMissing: (phoneme) {
      debugPrint('PiperTtsService: skipping unknown phoneme "$phoneme"');
    });
  }

  /// Synthesizes [ipa] in the background worker isolate.
  Future<Float32List> _synthesizeViaWorker(String ipa, {required bool slow}) {
    if (_disposed) {
      throw StateError('PiperTtsService has been disposed');
    }
    final port = _workerPort;
    if (port == null) {
      throw StateError('Piper synthesis worker is not running');
    }
    final requestId = _nextRequestId++;
    final completer = Completer<Float32List>();
    _pendingSyntheses[requestId] = completer;
    port.send(<Object?>[requestId, ipa, slow]);
    return completer.future;
  }

  /// Synthesizes and plays [ipa], canceling any in-flight audio first.
  ///
  /// The finalized, silence-padded PCM16 clip is memoized, so repeat taps
  /// (same [ipa] and [slow] flag) play immediately without ONNX inference.
  ///
  /// Optional [activeId] identifies this utterance in [playbackState] so
  /// callers can distinguish e.g. full-word playback from a single-chunk tap
  /// even when both share the same IPA string. Defaults to [ipa].
  ///
  /// Returns the real playback length of the clip (padding included), or
  /// `null` when a newer utterance superseded this one before it started.
  Future<Duration?> speakIpa(
    String ipa, {
    bool slow = false,
    String? activeId,
  }) async {
    final generation = ++_generation;
    _setPlayback(activeId: activeId ?? ipa, isSpeaking: true);

    final cacheKey = PcmBufferCache.keyFor(ipa, slow: slow);
    Int16List pcm;
    try {
      await _ensurePcmSetup();

      if (_generation != generation) return null;
      final cached = _pcmCache[cacheKey];
      if (cached != null) {
        pcm = cached;
      } else {
        // Inference runs in the worker isolate; awaiting its reply does not
        // block the UI isolate.
        final synthesizer = _synthesizerOverride;
        final samples = synthesizer != null
            ? await synthesizer(ipa, slow: slow)
            : await _synthesizeViaWorker(ipa, slow: slow);
        if (_generation != generation) return null;

        // Pad with configurable silence so onsets/offsets are never clipped.
        pcm = padPcm16WithSilence(
          float32ToPcm16(samples),
          sampleRate: config.sampleRate,
          leadingSilenceMs: leadingSilenceMs,
          trailingSilenceMs: trailingSilenceMs,
        );
        _pcmCache.put(cacheKey, pcm);
      }

      final bytes = pcm16ToLittleEndianBytes(pcm);

      await _pcmFeed(PcmArrayInt16(bytes: ByteData.sublistView(bytes)));
    } catch (error) {
      debugPrint('PiperTtsService.speakIpa failed for "$ipa": $error');
      // Never leave the UI highlighting a failed utterance; reset the state
      // (guarded so a newer utterance is not clobbered) and surface the error.
      if (_generation == generation) {
        _setPlayback(activeId: null, isSpeaking: false);
      }
      rethrow;
    }

    final clipDuration = pcm16Duration(pcm, config.sampleRate);
    // The clip is a fixed length, so schedule clearing the speaking flag once
    // it has finished playing (guarded so a newer utterance is not cleared).
    final clearAtMs = clipDuration.inMilliseconds + _playbackTailMs;
    Future<void>.delayed(Duration(milliseconds: clearAtMs), () {
      if (!_disposed && _generation == generation) {
        _setPlayback(activeId: null, isSpeaking: false);
      }
    });
    return clipDuration;
  }

  /// Stops playback immediately.
  Future<void> stop() async {
    _generation++;
    _pcmSetupSampleRate = null;
    _pcmSetupChannelCount = null;
    await _pcmRelease();
    if (!_disposed) {
      _setPlayback(activeId: null, isSpeaking: false);
    }
  }

  void _setPlayback({String? activeId, required bool isSpeaking}) {
    playbackState.value =
        PiperPlaybackState(activeId: activeId, isSpeaking: isSpeaking);
  }

  /// Releases the background synthesis isolate and audio resources.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _generation++;
    for (final completer in _pendingSyntheses.values) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('PiperTtsService disposed'));
      }
    }
    _pendingSyntheses.clear();
    _pcmCache.clear();
    final ready = _readyCompleter;
    if (ready != null && !ready.isCompleted) {
      ready.completeError(StateError('PiperTtsService disposed'));
    }
    _readyCompleter = null;
    _workerPort?.send(<Object?>['shutdown']);
    _workerPort = null;

    final isolate = _workerIsolate;
    final sub = _replySubscription;
    final port = _replyPort;
    _workerIsolate = null;
    _replySubscription = null;
    _replyPort = null;

    Future<void>.delayed(const Duration(milliseconds: 500), () {
      isolate?.kill(priority: Isolate.immediate);
      sub?.cancel();
      port?.close();
    });

    _pcmSetupSampleRate = null;
    _pcmSetupChannelCount = null;
    _pcmRelease().ignore();
    playbackState.dispose();
  }
}

/// Initializes and keeps the [PiperTtsService] alive for the app's lifetime.
final piperTtsServiceProvider =
    AsyncNotifierProvider<PiperTtsServiceNotifier, PiperTtsService>(
  PiperTtsServiceNotifier.new,
);

/// Riverpod notifier that owns the singleton [PiperTtsService].
class PiperTtsServiceNotifier extends AsyncNotifier<PiperTtsService> {
  @override
  Future<PiperTtsService> build() async {
    final service = await PiperTtsService.create();
    ref.onDispose(service.dispose);
    return service;
  }
}
