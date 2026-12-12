import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';

/// Stores API key, model name, and selected voice locally on device.
class SettingsStore {
  static const _kApiKey = 'gemini_api_key';
  static const _kModel = 'gemini_model';
  static const _kVoice = 'gemini_voice';

  Future<String> loadApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getString(_kApiKey) ?? '').trim();
  }

  Future<void> saveApiKey(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kApiKey, value.trim());
  }

  Future<String> loadModel() async {
    final prefs = await SharedPreferences.getInstance();
    final m = (prefs.getString(_kModel) ?? '').trim();
    return m.isEmpty ? AppConfig.defaultModel : _normalize(m);
  }

  Future<void> saveModel(String value) async {
    final prefs = await SharedPreferences.getInstance();
    final m = value.trim();
    if (m.isEmpty) {
      await prefs.remove(_kModel);
    } else {
      await prefs.setString(_kModel, _normalize(m));
    }
  }

  Future<String> loadVoice() async {
    final prefs = await SharedPreferences.getInstance();
    final v = (prefs.getString(_kVoice) ?? '').trim();
    return v.isEmpty ? AppConfig.defaultVoice : v;
  }

  Future<void> saveVoice(String value) async {
    final prefs = await SharedPreferences.getInstance();
    final v = value.trim();
    if (v.isEmpty) {
      await prefs.setString(_kVoice, AppConfig.defaultVoice);
    } else {
      await prefs.setString(_kVoice, v);
    }
  }

  static String _normalize(String m) => m.startsWith('models/') ? m : 'models/$m';
}
