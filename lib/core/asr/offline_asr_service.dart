import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import '../../data/repositories/words_repository.dart';
import '../audio/piper_tts_service.dart';
import 'pcm_conversion.dart';
import 'transcript_resolver.dart';

/// Explicit microphone permission states surfaced to the Voice Search UI.
enum MicrophonePermissionState { unknown, granted, denied, permanentlyDenied }

/// Maps a [PermissionStatus] onto the app's [MicrophonePermissionState].
///
/// OS-level restrictions that the user cannot change in-app are treated as
/// permanently denied; limited/provisional grants (iOS-only) count as granted.
MicrophonePermissionState microphonePermissionStateFromStatus(
  PermissionStatus status,
) {
  switch (status) {
    case PermissionStatus.granted:
    case PermissionStatus.limited:
    case PermissionStatus.provisional:
      return MicrophonePermissionState.granted;
    case PermissionStatus.permanentlyDenied:
    case PermissionStatus.restricted:
      return MicrophonePermissionState.permanentlyDenied;
    case PermissionStatus.denied:
      return MicrophonePermissionState.denied;
  }
}

/// Immutable listening state exposed for the Voice Search overlay.
class AsrSessionState {
  const AsrSessionState({
    this.permission = MicrophonePermissionState.unknown,
    this.isListening = false,
    this.partialText = '',
    this.errorMessage,
  });

  /// Last known microphone permission state.
  final MicrophonePermissionState permission;

  /// Whether audio is currently being captured and decoded.
  final bool isListening;

  /// Live partial transcript (or the final transcript once listening stops).
  final String partialText;

  /// Human-readable failure reason, or `null` when healthy.
  final String? errorMessage;

  @override
  bool operator ==(Object other) {
    return other is AsrSessionState &&
        other.permission == permission &&
        other.isListening == isListening &&
        other.partialText == partialText &&
        other.errorMessage == errorMessage;
  }

  @override
  int get hashCode =>
      Object.hash(permission, isListening, partialText, errorMessage);
}

/// Requests microphone permission; injectable so tests can avoid the plugin.
typedef MicrophonePermissionRequester = Future<MicrophonePermissionState>
    Function();

/// Stops any in-flight audio playback before the microphone opens.
///
/// Injected by the provider layer so speech-to-text never captures the tail of
/// a word, phonics chunk, or meaning that TTS is still speaking.
typedef PlaybackStopper = Future<void> Function();

/// Offline streaming speech-to-text backed by the bundled sherpa-onnx
/// streaming Zipformer int8 model.
///
/// Captures 16 kHz 16-bit mono PCM via `record`, feeds normalized float32
/// chunks into an [sherpa.OnlineRecognizer], and emits live partial
/// transcripts. Endpoint detection auto-stops after trailing silence;
/// [stopListening] stops manually. All inference runs on-device.
class OfflineAsrService {
  OfflineAsrService({
    required this._recognizer,
    required WordsRepository wordsRepository,
    this._recorder,
    MicrophonePermissionRequester? permissionRequester,
    this._stopPlayback,
  })  : resolver = TranscriptResolver(wordsRepository),
        _requestPermission =
            permissionRequester ?? _requestMicrophonePermission;

  /// Bundled ASR model asset names (verified against `assets/asr/`).
  static const String assetPrefix = 'assets/asr';
  static const String encoderFileName = 'encoder-epoch-99-avg-1.int8.onnx';
  static const String decoderFileName = 'decoder-epoch-99-avg-1.int8.onnx';
  static const String joinerFileName = 'joiner-epoch-99-avg-1.int8.onnx';
  static const String tokensFileName = 'tokens.txt';

  /// Capture/decoding sample rate in Hz (matches the bundled model).
  static const int sampleRate = 16000;

  final sherpa.OnlineRecognizer _recognizer;
  final MicrophonePermissionRequester _requestPermission;

  /// Stops TTS playback before capture starts (may be `null` in tests).
  final PlaybackStopper? _stopPlayback;

  /// Resolves final transcripts against the phonics database.
  final TranscriptResolver resolver;

  /// Reactive session state (permission, listening flag, partial text, errors).
  final ValueNotifier<AsrSessionState> sessionState =
      ValueNotifier(const AsrSessionState());

  final StreamController<String> _partialController =
      StreamController<String>.broadcast();
  final StreamController<String> _finalController =
      StreamController<String>.broadcast();

  /// Live partial transcripts emitted while listening.
  Stream<String> get partialTranscripts => _partialController.stream;

  /// Final raw transcripts emitted when an utterance ends, whether by
  /// endpoint detection or by [stopListening].
  Stream<String> get finalTranscripts => _finalController.stream;

  // Created lazily so constructing the service never touches platform code.
  AudioRecorder? _recorder;
  sherpa.OnlineStream? _stream;
  StreamSubscription<Uint8List>? _audioSubscription;
  int _generation = 0;
  bool _stopping = false;
  bool _disposed = false;
  String _lastFinalText = '';

  /// Copies the bundled model assets to the app support directory on first
  /// run and initializes the streaming recognizer.
  static Future<OfflineAsrService> create({
    required WordsRepository wordsRepository,
    PlaybackStopper? stopPlayback,
  }) async {
    final supportDir = await getApplicationSupportDirectory();
    final encoderPath = p.join(supportDir.path, encoderFileName);
    final decoderPath = p.join(supportDir.path, decoderFileName);
    final joinerPath = p.join(supportDir.path, joinerFileName);
    final tokensPath = p.join(supportDir.path, tokensFileName);

    await _copyAssetIfMissing('$assetPrefix/$encoderFileName', encoderPath);
    await _copyAssetIfMissing('$assetPrefix/$decoderFileName', decoderPath);
    await _copyAssetIfMissing('$assetPrefix/$joinerFileName', joinerPath);
    await _copyAssetIfMissing('$assetPrefix/$tokensFileName', tokensPath);

    sherpa.initBindings();
    final config = sherpa.OnlineRecognizerConfig(
      feat: const sherpa.FeatureConfig(sampleRate: sampleRate, featureDim: 80),
      model: sherpa.OnlineModelConfig(
        transducer: sherpa.OnlineTransducerModelConfig(
          encoder: encoderPath,
          decoder: decoderPath,
          joiner: joinerPath,
        ),
        tokens: tokensPath,
        numThreads: 2,
        provider: 'cpu',
        // NOTE: do NOT set modelType to 'zipformer2' for the bundled
        // 2023-02-17 streaming Zipformer (encoder-epoch-99-avg-1.int8.onnx).
        // Its ONNX metadata declares model_type=zipformer and lacks the
        // 'query_head_dims' entry Zipformer2 requires; forcing 'zipformer2'
        // made the native recognizer exit the process (255) on creation.
        // Empty modelType lets sherpa-onnx auto-detect from the metadata.
        modelType: '',
        debug: false,
      ),
      enableEndpoint: true,
      // Rule 2: endpoint after 1.2 s of trailing silence once something was
      // decoded; rule 1: 2.4 s of silence even with no hypothesis yet.
      rule1MinTrailingSilence: 2.4,
      rule2MinTrailingSilence: 1.2,
      rule3MinUtteranceLength: 20,
    );
    final recognizer = sherpa.OnlineRecognizer(config);

    return OfflineAsrService(
      recognizer: recognizer,
      wordsRepository: wordsRepository,
      stopPlayback: stopPlayback,
    );
  }

  static Future<void> _copyAssetIfMissing(
    String assetPath,
    String filePath,
  ) async {
    final file = File(filePath);
    if (await file.exists()) return;

    final data = await rootBundle.load(assetPath);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      flush: true,
    );
  }

  /// Requests microphone permission and starts streaming recognition.
  ///
  /// Never throws on a permission refusal: inspect [sessionState] for the
  /// explicit [MicrophonePermissionState] instead. A no-op when already
  /// listening or disposed.
  Future<void> startListening() async {
    if (_disposed || sessionState.value.isListening) return;
    final generation = ++_generation;

    final permission = await _requestPermission();
    if (_disposed || generation != _generation) return;
    if (permission != MicrophonePermissionState.granted) {
      sessionState.value = AsrSessionState(permission: permission);
      return;
    }

    // Hard-stop any TTS still speaking (word, chunk, or meaning) so its tail
    // cannot bleed into the microphone and be decoded as part of the query.
    try {
      await _stopPlayback?.call();
    } catch (error) {
      // Blocked audio teardown must never prevent voice search from running.
      debugPrint('OfflineAsrService: stopping TTS playback failed: $error');
    }
    if (_disposed || generation != _generation) return;

    try {
      _stream = _recognizer.createStream();
      final recorder = _recorder ??= AudioRecorder();
      final audioStream = await recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: sampleRate,
          numChannels: 1,
        ),
      );
      if (_disposed || generation != _generation) {
        // A stop/dispose landed while capture was starting; undo everything.
        _stream?.free();
        _stream = null;
        await recorder.stop();
        return;
      }

      // _stream already set above.
      sessionState.value = AsrSessionState(
        permission: permission,
        isListening: true,
      );
      _audioSubscription = audioStream.listen(
        (chunk) => _onAudioChunk(chunk, generation),
        onError: (Object error) {
          unawaited(_failListening(error, generation));
        },
        onDone: () {
          // The platform ended capture on its own (e.g. audio route change).
          if (generation == _generation && sessionState.value.isListening) {
            unawaited(stopListening());
          }
        },
        cancelOnError: true,
      );
    } catch (error) {
      unawaited(_failListening(error, generation));
    }
  }

  /// Stops listening manually and returns the final raw transcript.
  ///
  /// Safe to call when idle (returns the last final transcript) and while an
  /// endpoint-triggered stop is already in progress.
  Future<String> stopListening() async {
    if (_stopping || !sessionState.value.isListening) return _lastFinalText;
    _stopping = true;
    try {
      return await _stopCapture();
    } finally {
      _stopping = false;
    }
  }

  /// Decodes one PCM16 chunk, emits partials, and auto-stops on endpoint.
  void _onAudioChunk(Uint8List chunk, int generation) {
    if (_disposed || generation != _generation) return;
    final stream = _stream;
    if (stream == null) return;

    try {
      final samples = pcm16BytesToFloat32(chunk);
      if (samples.isEmpty) return;
      stream.acceptWaveform(samples: samples, sampleRate: sampleRate);
      while (_recognizer.isReady(stream)) {
        _recognizer.decode(stream);
      }

      final text = _recognizer.getResult(stream).text;
      if (text != sessionState.value.partialText) {
        sessionState.value = AsrSessionState(
          permission: sessionState.value.permission,
          isListening: true,
          partialText: text,
        );
        _partialController.add(text);
      }

      if (_recognizer.isEndpoint(stream)) {
        if (text.trim().isEmpty) {
          // Silence before any speech: keep listening from a clean slate.
          _recognizer.reset(stream);
        } else {
          // Utterance finished: auto-stop and emit the final transcript.
          unawaited(stopListening());
        }
      }
    } catch (error) {
      unawaited(_failListening(error, generation));
    }
  }

  /// Tears down capture and returns the final decoded transcript.
  ///
  /// Pass [emitFinal] as `false` on the error path to suppress broadcasting
  /// the partial text as a completed utterance via [_finalController].
  Future<String> _stopCapture({bool emitFinal = true}) async {
    // Invalidate in-flight chunk callbacks before awaiting anything.
    _generation++;
    final stream = _stream;
    _stream = null;
    final subscription = _audioSubscription;
    _audioSubscription = null;
    await subscription?.cancel();
    try {
      await _recorder?.stop();
    } catch (error) {
      // The recorder may already be stopped (platform-initiated end of
      // capture); teardown must still complete.
      debugPrint('OfflineAsrService: recorder stop failed: $error');
    }

    var finalText = sessionState.value.partialText;
    if (stream != null) {
      try {
        // Drain audio still buffered in the recognizer before reading the
        // final hypothesis.
        while (_recognizer.isReady(stream)) {
          _recognizer.decode(stream);
        }
        finalText = _recognizer.getResult(stream).text;
      } finally {
        stream.free();
      }
    }

    _lastFinalText = finalText;
    if (!_disposed) {
      sessionState.value = AsrSessionState(
        permission: sessionState.value.permission,
        isListening: false,
        partialText: finalText,
      );
      if (emitFinal) {
        _finalController.add(finalText);
      }
    }
    return finalText;
  }

  /// Resets state after a capture/decoding failure without crashing.
  Future<void> _failListening(Object error, int generation) async {
    if (_disposed || generation != _generation) return;
    debugPrint('OfflineAsrService: $error');
    await _stopCapture(emitFinal: false);
    if (!_disposed && !sessionState.value.isListening) {
      sessionState.value = AsrSessionState(
        permission: sessionState.value.permission,
        errorMessage: 'Voice search hit a problem. Please try again.',
      );
    }
  }

  static Future<MicrophonePermissionState>
      _requestMicrophonePermission() async {
    final status = await Permission.microphone.request();
    return microphonePermissionStateFromStatus(status);
  }

  /// Releases the recognizer, recorder, and stream resources.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _generation++;
    _audioSubscription?.cancel();
    _audioSubscription = null;
    _stream?.free();
    _stream = null;
    // AudioRecorder.dispose stops any active capture before releasing.
    unawaited(_recorder?.dispose());
    _recognizer.free();
    sessionState.dispose();
    _partialController.close();
    _finalController.close();
  }
}

/// Initializes and keeps the [OfflineAsrService] alive for the app's lifetime.
final offlineAsrServiceProvider =
    AsyncNotifierProvider<OfflineAsrServiceNotifier, OfflineAsrService>(
  OfflineAsrServiceNotifier.new,
);

/// Riverpod notifier that owns the singleton [OfflineAsrService].
class OfflineAsrServiceNotifier extends AsyncNotifier<OfflineAsrService> {
  @override
  Future<OfflineAsrService> build() async {
    final repository = await ref.watch(wordsRepositoryProvider.future);
    final service = await OfflineAsrService.create(
      wordsRepository: repository,
      // Resolved lazily at listen time (not during build) so ASR startup never
      // waits on TTS/ONNX initialization. A TTS service that is still loading
      // or failed to start simply has nothing to stop.
      stopPlayback: () async {
        final tts = ref.read(piperTtsServiceProvider).value;
        await tts?.stop();
      },
    );
    ref.onDispose(service.dispose);
    return service;
  }
}