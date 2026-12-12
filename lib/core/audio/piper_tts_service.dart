import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_pcm_sound/flutter_pcm_sound.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:onnxruntime/onnxruntime.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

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

/// Offline text-to-speech engine backed by the bundled Piper ONNX model.
///
/// Synthesizes speech directly from IPA strings stored in `words.db` and plays
/// the resulting PCM16 audio without any network access.
class PiperTtsService {
  PiperTtsService._({
    required this.config,
    required this._session,
    required this._sessionOptions,
  });

  /// Bundled voice model asset names (verified against `assets/tts/`).
  static const String modelFileName = 'en_US-lessac-medium.onnx';
  static const String configFileName = 'en_US-lessac-medium.onnx.json';
  static const String assetPrefix = 'assets/tts';
  static const int channelCount = 1;

  /// Extra delay (ms) added after the computed clip duration before clearing
  /// [isSpeaking], to account for audio-buffer scheduling latency.
  static const int _playbackTailMs = 50;

  final PiperModelConfig config;
  final OrtSession _session;
  final OrtSessionOptions _sessionOptions;

  /// Reactive playback state (see [isSpeaking] and [activeId]).
  final ValueNotifier<PiperPlaybackState> playbackState =
      ValueNotifier(const PiperPlaybackState());

  /// The IPA string currently being spoken, or `null` when idle.
  String? get activeId => playbackState.value.activeId;

  /// Whether audio is currently playing.
  bool get isSpeaking => playbackState.value.isSpeaking;

  int _generation = 0;

  /// Copies the bundled voice assets to the app support directory, parses the
  /// model config, and initializes a single ONNX session.
  static Future<PiperTtsService> create() async {
    final supportDir = await getApplicationSupportDirectory();
    final modelPath = p.join(supportDir.path, modelFileName);
    final configPath = p.join(supportDir.path, configFileName);

    await _copyAssetIfMissing('$assetPrefix/$modelFileName', modelPath);
    await _copyAssetIfMissing('$assetPrefix/$configFileName', configPath);

    final configJson =
        jsonDecode(await File(configPath).readAsString()) as Map<String, dynamic>;
    final config = PiperModelConfig.fromJson(configJson);

    OrtEnv.instance.init();
    final sessionOptions = OrtSessionOptions()
      ..setIntraOpNumThreads(1)
      ..setInterOpNumThreads(1)
      ..setSessionGraphOptimizationLevel(GraphOptimizationLevel.ortEnableAll);
    final session = OrtSession.fromFile(File(modelPath), sessionOptions);

    await FlutterPcmSound.setup(
      sampleRate: config.sampleRate,
      channelCount: channelCount,
    );

    return PiperTtsService._(
      config: config,
      session: session,
      sessionOptions: sessionOptions,
    );
  }

  static Future<void> _copyAssetIfMissing(String assetPath, String filePath) async {
    final file = File(filePath);
    if (await file.exists()) return;

    final data = await rootBundle.load(assetPath);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      flush: true,
    );
  }

  /// Tokenizes [ipa] into Piper's input-id sequence, skipping unknown phonemes.
  Int64List tokenizeIpa(String ipa) {
    return config.tokenizeIpa(ipa, onMissing: (phoneme) {
      debugPrint('PiperTtsService: skipping unknown phoneme "$phoneme"');
    });
  }

  /// Synthesizes and plays [ipa], canceling any in-flight audio first.
  Future<void> speakIpa(String ipa, {bool slow = false}) async {
    final generation = ++_generation;
    _setPlayback(activeId: ipa, isSpeaking: true);

    Float32List samples;
    try {
      // Re-arming the PCM stream clears the queue and drops any in-flight
      // audio, so rapid keycap taps stay responsive.
      await FlutterPcmSound.setup(
        sampleRate: config.sampleRate,
        channelCount: channelCount,
      );

      final ids = tokenizeIpa(ipa);
      samples = _synthesize(ids, slow: slow);
      final pcm = float32ToPcm16(samples);
      final bytes = pcm16ToLittleEndianBytes(pcm);

      await FlutterPcmSound.feed(PcmArrayInt16(bytes: ByteData.sublistView(bytes)));
    } catch (error) {
      // Never leave the UI highlighting a failed utterance; reset the state
      // (guarded so a newer utterance is not clobbered) and surface the error.
      if (_generation == generation) {
        _setPlayback(activeId: null, isSpeaking: false);
      }
      rethrow;
    }

    // The clip is a fixed length, so schedule clearing the speaking flag once
    // it has finished playing (guarded so a newer utterance is not cleared).
    final durationMs =
        (samples.length / config.sampleRate * 1000).round() + _playbackTailMs;
    Future<void>.delayed(Duration(milliseconds: durationMs), () {
      if (_generation == generation) {
        _setPlayback(activeId: null, isSpeaking: false);
      }
    });
  }

  /// Stops playback immediately.
  Future<void> stop() async {
    _generation++;
    await FlutterPcmSound.release();
    _setPlayback(activeId: null, isSpeaking: false);
  }

  /// Runs the Piper model and returns the raw float32 audio samples.
  Float32List _synthesize(Int64List ids, {required bool slow}) {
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
      outputs = _session.run(runOptions, {
        'input': input,
        'input_lengths': inputLengths,
        'scales': scales,
      });

      final output = outputs.firstOrNull;
      final value = output?.value;
      if (value is List<double>) {
        return Float32List.fromList(value);
      }
      if (value is List<List<double>>) {
        return Float32List.fromList(value.first);
      }
      throw StateError('Unexpected Piper output type: ${value.runtimeType}');
    } finally {
      input.release();
      inputLengths.release();
      scales.release();
      runOptions.release();
      outputs?.forEach((output) => output?.release());
    }
  }

  void _setPlayback({String? activeId, required bool isSpeaking}) {
    playbackState.value =
        PiperPlaybackState(activeId: activeId, isSpeaking: isSpeaking);
  }

  /// Releases the ONNX session and audio resources.
  void dispose() {
    _generation++;
    playbackState.dispose();
    _session.release();
    _sessionOptions.release();
    OrtEnv.instance.release();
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
