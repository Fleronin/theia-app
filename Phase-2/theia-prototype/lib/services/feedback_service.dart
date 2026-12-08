// Audio + vibration feedback (Vision feature 2, WRS NFR4 / FS5).
//
// Speech goes through a queue so instructions do not cut each other off.
// Every vibration is mirrored to [visualCue] so the on-screen overlay can
// show it on the emulator, which has no vibrator.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:vibration/vibration.dart';

import '../models/models.dart';

class VisualCue {
  final CueType cue;
  final String patternName;
  final bool pulseOn; // true while a "buzz" segment is playing
  const VisualCue(this.cue, this.patternName, this.pulseOn);
}

class FeedbackService {
  FeedbackService(this._settings);

  final UserSettings Function() _settings;
  final FlutterTts _tts = FlutterTts();
  final List<String> _queue = [];
  bool _speaking = false;
  bool _ttsReady = false;
  int _cueToken = 0;

  /// Last spoken text, shown as a caption on screen.
  final ValueNotifier<String> caption = ValueNotifier('');

  /// Current vibration cue for the emulator overlay (null = idle).
  final ValueNotifier<VisualCue?> visualCue = ValueNotifier(null);

  Future<void> init() async {
    try {
      await _tts.setLanguage('en-US');
      await _tts.awaitSpeakCompletion(true);
      _ttsReady = true;
    } catch (e) {
      debugPrint('TTS unavailable: $e');
    }
  }

  /// Queue text to be spoken after anything already queued.
  void say(String text) {
    caption.value = text;
    if (!_settings().speechOn) return;
    _queue.add(text);
    _pump();
  }

  /// Interrupt current speech and speak immediately.
  Future<void> sayNow(String text) async {
    caption.value = text;
    _queue.clear();
    if (!_settings().speechOn || !_ttsReady) return;
    try {
      await _tts.stop();
      _speaking = false;
      _queue.add(text);
      _pump();
    } catch (_) {}
  }

  Future<void> stopSpeech() async {
    _queue.clear();
    try {
      await _tts.stop();
    } catch (_) {}
    _speaking = false;
  }

  Future<void> _pump() async {
    if (_speaking || !_ttsReady) return;
    _speaking = true;
    while (_queue.isNotEmpty) {
      final next = _queue.removeAt(0);
      try {
        await _tts.setSpeechRate(_settings().speechRate);
        await _tts.speak(next);
      } catch (_) {
        break;
      }
    }
    _speaking = false;
  }

  /// Play the vibration pattern assigned to [cue] (and the visual mirror).
  Future<void> cue(CueType cue) async {
    final name = _settings().vibration[cue] ?? '1 short';
    await playPattern(name, cue: cue);
  }

  /// Play a named pattern; used by Settings "Test" buttons too.
  Future<void> playPattern(
    String name, {
    CueType cue = CueType.straight,
  }) async {
    final pattern = kVibrationPatterns[name] ?? kVibrationPatterns['1 short']!;
    if (_settings().vibrationOn) {
      try {
        if (await Vibration.hasVibrator()) {
          await Vibration.vibrate(pattern: pattern);
        }
      } catch (_) {}
    }
    unawaited(_mirror(cue, name, pattern));
  }

  Future<void> _mirror(CueType cue, String name, List<int> pattern) async {
    final token = ++_cueToken;
    final enabled = _settings().vibrationOn;
    // Pattern is [wait, buzz, wait, buzz, ...].
    for (var i = 0; i < pattern.length; i++) {
      if (token != _cueToken) return; // a newer cue took over
      final on = i.isOdd;
      visualCue.value = VisualCue(cue, enabled ? name : '$name (muted)', on);
      await Future.delayed(Duration(milliseconds: pattern[i]));
    }
    if (token != _cueToken) return;
    visualCue.value = VisualCue(cue, enabled ? name : '$name (muted)', false);
    await Future.delayed(const Duration(milliseconds: 1200));
    if (token == _cueToken) visualCue.value = null;
  }

  /// Vibrate and speak one navigation instruction together.
  void instruct(String text, CueType type) {
    cue(type);
    say(text);
  }
}
