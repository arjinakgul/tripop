import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  static const _highScoreKey = 'high_score';
  static const _ftueCompletedKey = 'ftue_completed';
  static const _soundEnabledKey = 'sound_enabled';
  static const _hasPlayedFirstGameKey = 'has_played_first_game';
  static const _gamesPlayedCountKey = 'games_played_count';
  static const _lastInterstitialEpochMsKey = 'last_interstitial_epoch_ms';
  static const _adFreeFromCodeKey = 'ad_free_from_code';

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

  bool get hasPlayedFirstGame =>
      _prefs.getBool(_hasPlayedFirstGameKey) ?? false;
  Future<void> setHasPlayedFirstGame(bool value) =>
      _prefs.setBool(_hasPlayedFirstGameKey, value);

  int get gamesPlayedCount => _prefs.getInt(_gamesPlayedCountKey) ?? 0;
  Future<void> incrementGamesPlayed() async {
    final next = gamesPlayedCount + 1;
    await _prefs.setInt(_gamesPlayedCountKey, next);
  }

  int get lastInterstitialEpochMs =>
      _prefs.getInt(_lastInterstitialEpochMsKey) ?? 0;
  Future<void> setLastInterstitialEpochMs(int value) =>
      _prefs.setInt(_lastInterstitialEpochMsKey, value);

  bool get adFreeFromCode => _prefs.getBool(_adFreeFromCodeKey) ?? false;
  Future<void> setAdFreeFromCode(bool value) =>
      _prefs.setBool(_adFreeFromCodeKey, value);
}
