import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  static const _highScoreKey = 'high_score';
  static const _ftueCompletedKey = 'ftue_completed';
  static const _soundEnabledKey = 'sound_enabled';

  late SharedPreferences _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  int get highScore => _prefs.getInt(_highScoreKey) ?? 0;
  Future<void> setHighScore(int score) =>
      _prefs.setInt(_highScoreKey, score);

  bool get isFTUECompleted => _prefs.getBool(_ftueCompletedKey) ?? false;
  Future<void> setFTUECompleted() =>
      _prefs.setBool(_ftueCompletedKey, true);

  bool get isSoundEnabled => _prefs.getBool(_soundEnabledKey) ?? true;
  Future<void> setSoundEnabled(bool enabled) =>
      _prefs.setBool(_soundEnabledKey, enabled);
}
