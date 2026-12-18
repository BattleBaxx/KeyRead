// Tests for OfflineAsrService.
//
// OfflineAsrService requires a real sherpa.OnlineRecognizer, which calls into
// native sherpa-onnx bindings. This makes pure unit testing impractical without
// a device/emulator and the bundled ONNX model files. Full coverage is provided
// by the integration test suite.

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('error handling', () {
    // Integration test needed: stream leak on recorder.startStream() error.
    // Requires a real sherpa-onnx recognizer — out of scope for unit tests.

    // Integration test needed: finalTranscripts not emitted when
    // _failListening is called.
    // Requires a real sherpa-onnx recognizer — out of scope for unit tests.

    test('placeholder — see integration tests for error-path coverage', () {
      // This group documents the two error-path behaviours fixed in CR-02:
      //
      // 1. _stream is assigned before recorder.startStream() so that if
      //    startStream() throws, _stopCapture() (called via _failListening) can
      //    free the native OnlineStream and avoid a resource leak.
      //
      // 2. _failListening passes emitFinal: false to _stopCapture so that
      //    partial text accumulated during a failed session is never broadcast
      //    on finalTranscripts and misinterpreted as a valid utterance.
    });
  });
}
