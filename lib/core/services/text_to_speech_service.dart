import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

class TextToSpeechService {
  late final FlutterTts _flutterTts;
  bool _isSpeaking = false;
  bool _isSupported = true;

  TextToSpeechService() {
    if (!kIsWeb && Platform.isLinux) {
      _isSupported = false;
      return;
    }
    try {
      _flutterTts = FlutterTts();
      _flutterTts.setStartHandler(() {
        _isSpeaking = true;
      });
      _flutterTts.setCompletionHandler(() {
        _isSpeaking = false;
      });
      _flutterTts.setCancelHandler(() {
        _isSpeaking = false;
      });
      _flutterTts.setErrorHandler((msg) {
        _isSpeaking = false;
      });
    } catch (e) {
      _isSupported = false;
      debugPrint('TextToSpeechService not supported on this platform: $e');
    }
  }

  void setCompletionHandler(VoidCallback callback) {
    if (!_isSupported) return;
    try {
      _flutterTts.setCompletionHandler(() {
        _isSpeaking = false;
        callback();
      });
    } catch (e) {
      debugPrint('TextToSpeechService.setCompletionHandler error: $e');
    }
  }

  void setStartHandler(VoidCallback callback) {
    if (!_isSupported) return;
    try {
      _flutterTts.setStartHandler(() {
        _isSpeaking = true;
        callback();
      });
    } catch (e) {
      debugPrint('TextToSpeechService.setStartHandler error: $e');
    }
  }

  void setErrorHandler(Function(dynamic) callback) {
    if (!_isSupported) return;
    try {
      _flutterTts.setErrorHandler((msg) {
        _isSpeaking = false;
        callback(msg);
      });
    } catch (e) {
      debugPrint('TextToSpeechService.setErrorHandler error: $e');
    }
  }

  Future<void> speak(String text, {String language = 'en-US', double rate = 0.5}) async {
    if (!_isSupported) return;
    try {
      _isSpeaking = true;
      await _flutterTts.setLanguage(language);
      await _flutterTts.setSpeechRate(rate);
      await _flutterTts.speak(text);
    } catch (e) {
      _isSpeaking = false;
      debugPrint('TextToSpeechService.speak error: $e');
    }
  }

  Future<void> stop() async {
    if (!_isSupported) return;
    try {
      _isSpeaking = false;
      await _flutterTts.stop();
    } catch (e) {
      _isSpeaking = false;
      debugPrint('TextToSpeechService.stop error: $e');
    }
  }

  Future<void> pause() async {
    if (!_isSupported) return;
    try {
      await _flutterTts.pause();
    } catch (e) {
      debugPrint('TextToSpeechService.pause error: $e');
    }
  }

  Future<void> resume() async {
    // await _flutterTts.resume();
  }

  bool get isSpeaking => _isSpeaking;
  bool get isSupported => _isSupported;
}
