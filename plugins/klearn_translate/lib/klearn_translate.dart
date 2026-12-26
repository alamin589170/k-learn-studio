import 'package:flutter/services.dart';

/// Own ML Kit translation channel. The google_mlkit_translation plugin
/// failed to register its handler on the user's phone
/// (MissingPluginException for nlp#manageLanguageModelModels across many
/// updates), so the app talks to ML Kit through this local plugin instead.
/// Native side initializes ML Kit lazily inside each call and always
/// registers the handler, so failures surface as real error messages.
class KLearnTranslate {
  static const MethodChannel _channel = MethodChannel('klearn/translate');

  static Future<bool> isModelDownloaded(String model) async {
    final r = await _channel.invokeMethod<bool>(
        'checkModel', <String, dynamic>{'model': model});
    return r ?? false;
  }

  /// Downloads the Korean + Bengali models (one translator pair download
  /// fetches both). Throws PlatformException with the real cause on failure.
  static Future<bool> downloadModels() async {
    final r = await _channel.invokeMethod<bool>('downloadModels');
    return r ?? false;
  }

  static Future<bool> deleteModels() async {
    final r = await _channel.invokeMethod<bool>('deleteModels');
    return r ?? false;
  }

  static Future<String> translate(String text,
      {required String source, required String target}) async {
    final r = await _channel.invokeMethod<String>('translate',
        <String, dynamic>{'text': text, 'source': source, 'target': target});
    return r ?? '';
  }
}
