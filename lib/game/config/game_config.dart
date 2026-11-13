import '../../models/enums.dart';

class GameConfig {
  static const int maxColumnHeight = 16;
  static const int matchRequired = 3;

  // Puanlama
  static const int baseMatchScore = 100;
  static const int extraBoxBonus = 50;
  static const int allClearBonus = 1000;
  static const int specialEffectScore = 200;

  // Ozel kutu spawn ayarlari
  static const double specialSpawnChance = 0.12;
  static const int specialMinRowsAdded = 3;
  static const Map<SpecialType, double> specialWeights = {
    SpecialType.columnBomb: 0.25,
    SpecialType.rowBomb: 0.25,
    SpecialType.timeFreezer: 0.25,
    SpecialType.rowRemover: 0.20,
    SpecialType.rowAdder: 0.05,
  };

  // Ozel efekt sabitleri
  static const double timeFreezerDuration = 3.0;

  // Time bar süreleri (satır sayısına göre)
  static const Map<int, double> timeBarDurations = {
    0: 3.0,
    5: 2.6,
    12: 2.2,
    20: 1.8,
    30: 1.5,
  };
  static const double minTimeBarDuration = 1.5;

  // Animasyon süreleri (hızlı oynanış için optimize)
  static const double moveAnimationDuration = 0.12;
  static const double popAnimationDuration = 0.18;
  static const double gravityAnimationDuration = 0.08;
  static const double pushUpAnimationDuration = 0.15;

  // Başlangıç
  static const int initialRows = 3;

  // Uyarı eşiği
  static const int warningThreshold = 13;

  // Reklam: kapalı tutuluyor; true yapınca rewarded continue otomatik aktif olur.
  static const bool adsEnabled = true;

  // Interstitial: her N oyunda bir, en az M saniye aralıkla.
  static const int interstitialFrequency = 5;
  static const int interstitialMinIntervalSeconds = 90;

  /// Easter egg promosyon kodları. Sürüm güncellemelerinde değiştirilebilir
  /// (sosyal medya yayılma savunması). Mevcut unlock'lar korunur — flag
  /// storage'da true kalır, kodun listeden çıkması mevcut kullanıcıyı etkilemez.
  static const List<String> validAdFreeCodes = [
    'TRIPOPVIP',   // genel
    'FAMILY2026',  // aile/yakın
    'BETATEST',    // beta'cılar
  ];

  /// Eklenen satır sayısına göre time bar süresini döner
  static double getTimeBarDuration(int totalRowsAdded) {
    double duration = timeBarDurations[0]!;
    for (final entry in timeBarDurations.entries) {
      if (totalRowsAdded >= entry.key) {
        duration = entry.value;
      }
    }
    return duration;
  }
}
