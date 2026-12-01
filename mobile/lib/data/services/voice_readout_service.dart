import 'package:flutter_tts/flutter_tts.dart';

class VoiceReadoutService {
  final FlutterTts _tts = FlutterTts();

  Future<void> speak(String text, {String languageCode = 'en'}) async {
    final locale = switch (languageCode) {
      'hi' => 'hi-IN',
      'mr' => 'mr-IN',
      _ => 'en-IN',
    };
    await _tts.setLanguage(locale);
    await _tts.setSpeechRate(0.46);
    await _tts.speak(text);
  }

  Future<void> stop() => _tts.stop();
}
