import 'package:shared_preferences/shared_preferences.dart';

import '../models/recording_preset.dart';

/// User preferences for recording UX (countdown, quality, privacy prompt).
abstract final class RecordingPreferenceService {
  static const _presetKey = 'shrec_recording_quality_preset';
  static const _countdownKey = 'shrec_recording_countdown_seconds';
  static const _privacyPromptKey = 'shrec_post_record_privacy_prompt';
  static const _inAppMicKey = 'shrec_in_app_mic_enabled';

  static Future<RecordingPreset> loadPreset() async {
    final prefs = await SharedPreferences.getInstance();
    return RecordingPresetDetails.fromId(prefs.getString(_presetKey));
  }

  static Future<void> savePreset(RecordingPreset preset) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_presetKey, preset.id);
  }

  /// 0 = no countdown. Allowed values: 0, 3, 5.
  static Future<int> loadCountdownSeconds() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getInt(_countdownKey) ?? 3;
    if (value == 0 || value == 3 || value == 5) return value;
    return 3;
  }

  static Future<void> saveCountdownSeconds(int seconds) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_countdownKey, seconds);
  }

  static Future<bool> loadPostRecordPrivacyPrompt() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_privacyPromptKey) ?? true;
  }

  static Future<void> savePostRecordPrivacyPrompt(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_privacyPromptKey, enabled);
  }

  static Future<bool> loadInAppMicEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_inAppMicKey) ?? true;
  }

  static Future<void> saveInAppMicEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_inAppMicKey, enabled);
  }
}
