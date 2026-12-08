// Speech-to-text for spoken destinations (Vision feature 3, FR6).
// When recognition is not available (common on emulators), the UI falls
// back to a text field.

import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

class VoiceService {
  final SpeechToText _stt = SpeechToText();
  bool _initialised = false;
  bool available = false;

  final ValueNotifier<bool> listening = ValueNotifier(false);

  Future<bool> init() async {
    if (_initialised) return available;
    _initialised = true;
    try {
      available = await _stt.initialize(
        onStatus: (s) => listening.value = s == 'listening',
        onError: (e) => listening.value = false,
      );
    } catch (e) {
      debugPrint('Speech recognition unavailable: $e');
      available = false;
    }
    return available;
  }

  /// Listens once. [onPartial] gets live text; [onFinal] gets the result.
  Future<void> listen({
    required void Function(String text) onPartial,
    required void Function(String text) onFinal,
    required void Function(String error) onError,
  }) async {
    if (!await init()) {
      onError('Speech recognition is not available on this device.');
      return;
    }
    try {
      await _stt.listen(
        onResult: (SpeechRecognitionResult r) {
          if (r.finalResult) {
            listening.value = false;
            onFinal(r.recognizedWords);
          } else {
            onPartial(r.recognizedWords);
          }
        },
        listenOptions: SpeechListenOptions(
          listenFor: const Duration(seconds: 8),
          pauseFor: const Duration(seconds: 3),
          partialResults: true,
          cancelOnError: true,
        ),
      );
      listening.value = true;
    } catch (e) {
      listening.value = false;
      onError('Could not start listening: $e');
    }
  }

  Future<void> stop() async {
    try {
      await _stt.stop();
    } catch (_) {}
    listening.value = false;
  }
}
