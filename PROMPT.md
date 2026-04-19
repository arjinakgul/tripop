# Tripop — Claude Code Development Prompt

## Proje Özeti

Tripop, Flutter + Flame Engine ile geliştirilecek bir casual puzzle mobil oyunudur. Dikey sütunlarda biriken renkli kutuları stratejik olarak taşıyarak aynı renkleri eşleştirip patlatan, endless/survival modunda oynanan bir oyundur. Platform: iOS & Android.

---

## Teknoloji Stack

- **Framework:** Flutter
- **Oyun Motoru:** Flame Engine
- **Durum Yönetimi:** Riverpod veya Flame'in dahili state yönetimi
- **Veri Saklama:** SharedPreferences (yüksek skor, ayarlar)
- **Analitik:** Firebase Analytics (sonradan entegre edilecek, şimdilik placeholder)

## Performans Hedefleri

- 60 FPS sabit
- Uygulama boyutu: < 30 MB
- Hafıza kullanımı: < 150 MB
- Başlatma süresi: < 2 saniye

---

## Oyun Alanı

- Ekranın merkezinde dikey olarak konumlanan **3 sütun** bulunur.
- Her sütun üst üste yığılan renkli kutulardan oluşur.
- Her sütunun **maksimum yükseklik limiti 8 kutudur**.
- Sütunlar arasında ince ayırıcı çizgiler bulunur.

---

## Kutu Sistemi

### Standart Kutular

3 renk kullanılır:

| Renk    | Hex Kodu | Sembol (Renk Körü Desteği) |
| ------- | -------- | -------------------------- |
| Mavi    | #3B82F6  | ● Daire                    |
| Kırmızı | #EF4444  | ▲ Üçgen                    |
| Sarı    | #F59E0B  | ■ Kare                     |

Renk körü desteği MVP sonrası (v1.1) eklenecek, ama veri modeline şimdiden `BoxColor` enum'unda sembol bilgisi eklenebilir.

### Özel Kutular (v1.1 — şimdi sadece veri modelini hazırla, implementasyon sonra)

| Özel Kutu       | Efekt                                                       | Nadirlik |
| --------------- | ----------------------------------------------------------- | -------- |
| Sütun Bombası   | Patladığında bulunduğu sütundaki tüm kutuları yok eder      | Düşük    |
| Satır Bombası   | Patladığında aynı satırdaki tüm kutuları (3 sütun) yok eder | Düşük    |
| Zaman Dondurucu | Patladığında time bar'ı 3–5 saniye durdurur                 | Orta     |
| Satır Silici    | Patladığında en alttaki 1 satırı tüm sütunlardan kaldırır   | Düşük    |
| Satır Ekleyici  | Patladığında alta 1 ekstra satır ekler (dezavantaj/risk)    | Orta     |

Özel kutular normal kutulardan farklı görsele sahip olacak (parlayan kenarlar, ikon). Eşleşmenin parçası olarak patlamaları gerekir.

---

## Kutu Oluşumu — Time Bar Mekaniği

- Ekranın üstünde görünür bir **zaman çubuğu (time bar)** yer alır.
- Çubuk dolduğunda, **her 3 sütunun altına aynı anda birer kutu eklenir**.
- Eklenen kutuların rengi **rastgeledir** (3 renkten biri).
- Mevcut kutular **bir satır yukarı itilir** (push-up animasyonu).
- Çubuk sıfırlanır ve yeniden dolmaya başlar.
- Time bar dolma süresi oyun ilerledikçe kısalır.

### Hızlanma Tablosu (başlangıç değerleri, playtest ile dengelenecek)

Hızlanma, **eklenen satır sayısına** bağlıdır:

| Satır # | Time Bar Süresi  | Tempo      |
| ------- | ---------------- | ---------- |
| 1–10    | 4.0 saniye       | Rahat      |
| 11–20   | 3.2 saniye       | Normal     |
| 21–30   | 2.5 saniye       | Hızlı      |
| 31–40   | 2.0 saniye       | Stresli    |
| 41+     | 1.5 saniye (min) | Panik modu |

Bu değerler bir config dosyasından veya constant'tan okunmalı, kolayca değiştirilebilir olmalı.

---

## Oyuncu Aksiyonu: Seç ve Taşı

Oyuncunun yapabileceği **tek eylem**: bir sütunun en üstteki kutusunu başka bir sütuna taşımak.

### Akış

1. **Kaynak Seçimi:** Oyuncu bir sütuna dokunur → sütun "seçili" hale gelir → görsel vurgu (parlama efekti + en üstteki kutunun hafifçe yükselmesi).
2. **Hedef Seçimi:** Oyuncu farklı bir sütuna dokunur → seçili sütunun en üstteki kutusu hedef sütunun en üstüne **ark animasyonuyla** taşınır.
3. **İptal:** Oyuncu seçili sütuna tekrar dokunursa seçim iptal olur.

### Kurallar

- Boş sütundan kutu alınamaz.
- Taşıma animasyon süresi **~0.2 saniye**.
- Taşıma sırasında **time bar durmaz** (oyun devam eder).
- Hedef sütun doluysa (8 kutu limiti) taşıma yapılamaz → **shake animasyonu** ile görsel uyarı verilir.

### Input Sistemi

- Sütunlara dokunma (tap) ile kontrol. Her sütun bir tap zone'dur.
- Sütunların tap zone'u sütunun tüm yüksekliğini kapsar (sadece kutuların olduğu alan değil).

---

## Eşleşme ve Patlama Sistemi

### Temel Eşleşme

- Bir sütunda **3 veya daha fazla** aynı renk kutu **ardışık olarak üst üste** geldiğinde patlama tetiklenir.
- Eşleşme kontrolü **her kutu taşıma işleminden sonra** ve **her yeni satır eklemesinden sonra** yapılır.
- Eşleşme kontrolü tüm sütunlarda aynı anda yapılır.

### Yerçekimi

- Patlayan kutuların üzerinde farklı renkte kutular varsa, bu kutular **aşağı düşer** ve boşlukları doldurur.
- Düşme işlemi **yerçekimi animasyonuyla** görseldir.
- Düşme tamamlandıktan sonra **tekrar eşleşme kontrolü** yapılır.

### Zincirleme Patlamalar (Chain Reaction)

- Yerçekimi sonucu düşen kutular yeni bir 3+ eşleşme oluşturursa → yeni patlama tetiklenir.
- Bu zincirleme devam edebilir.
- **Zincirleme sırasında time bar durmaz** (oyun devam eder).
- Her zincirleme adımı puan çarpanını artırır (combo sistemi).

### Puanlama

| Durum            | Puan Formülü             | Örnek        |
| ---------------- | ------------------------ | ------------ |
| 3 kutu eşleşmesi | 100 puan                 | 100          |
| 4 kutu eşleşmesi | 100 + (50 × ekstra kutu) | 150          |
| 5 kutu eşleşmesi | 100 + (50 × 2)           | 200          |
| N kutu eşleşmesi | 100 + (50 × (N-3))       | N'ye bağlı   |
| Zincirleme x2    | Patlama puanı × 2        | 3'lü = 200   |
| Zincirleme x3    | Patlama puanı × 3        | 3'lü = 300   |
| Zincirleme xN    | Patlama puanı × N        | Artan çarpan |

Combo göstergesi: Zincirleme sırasında ekranda büyüyen "x2!", "x3!" vb. gösterilir.

---

## Oyun Sonu Koşulu

- Herhangi bir sütun **maksimum yüksekliğe (8 kutu)** ulaştığında ve o sütuna yeni kutu eklenemediğinde oyun biter.
- Sütun dolmaya yaklaştığında **(6–7 kutu)** görsel uyarı: sütun kırmızı titrer, uyarı ikonu görünür.
- Oyun sonu ekranı: ekran kararma + final skor animasyonu.

---

## Oyun Akışı ve Ekranlar

### 1. Ana Menü

- Oyun logosu (üst merkez)
- "Oyna" butonu (büyük, merkez)
- Ayarlar ikonu (sağ üst)
- En yüksek skor gösterimi

### 2. Oyun Ekranı

- Oyun başlar, **ilk 2–3 satır önceden yüklü** gelir (rahat başlangıç).
- **Üst alan:** Skor göstergesi (sol), time bar (üst merkez), en yüksek skor (sağ)
- **Orta alan:** 3 sütunluk oyun sahası
- **Alt alan:** Duraklat butonu, ses açma/kapama

### 3. Duraklama Ekranı

- Overlay ekran (oyun arka planda blur/karartma)
- "Devam Et" ve "Ana Menü" butonları

### 4. Oyun Sonu Ekranı

- Final skor (büyük, animasyonlu)
- En yüksek skor karşılaştırması (yeni rekor ise kutlama efekti)
- "Tekrar Oyna" ve "Ana Menü" butonları

### 5. İlk Oyun Deneyimi (FTUE)

- İlk kez oynayan kullanıcılar için minimal, oyun içi (non-intrusive) rehberlik.
- İlk tur yavaşlatılmış time bar ile başlar.
- "Bir sütuna dokun" → "Başka bir sütuna dokun" şeklinde 2 adımlı görsel ipucu.
- İlk 3'lü eşleşmede kutlama animasyonu ve puan açıklaması.
- Toplam 15–20 saniye, skip edilebilir.
- FTUE durumu SharedPreferences'ta saklanır (bir kez gösterilir).

---

## Görsel Geri Bildirimler

| Olay                 | Görsel Feedback                                        |
| -------------------- | ------------------------------------------------------ |
| Sütun seçimi         | Sütun parlama efekti, en üstteki kutu hafifçe yükselir |
| Kutu taşıma          | Kutu ark hareketiyle hedef sütuna uçar (~0.2s)         |
| 3'lü eşleşme         | Kutular parlayarak küçülür + patlama partikül efekti   |
| Zincirleme patlama   | Ekran hafif sarsıntısı + büyüyen combo yazısı          |
| Sütun dolmak üzere   | Sütun kırmızı titrer, uyarı ikonu                      |
| Geçersiz hamle       | Sütun kısa sarsıntı yapar (shake)                      |
| Yeni satır eklenmesi | Kutular aşağıdan itilme animasyonuyla yükselir         |
| Oyun sonu            | Ekran kararma + final skor animasyonu                  |

---

## Ses Tasarımı

| Olay                  | Ses Efekti                               |
| --------------------- | ---------------------------------------- |
| Kutu seçimi           | Hafif "tık" sesi                         |
| Kutu taşıma           | "Whoosh" sesi                            |
| Patlama               | Tatmin edici "pop" sesi                  |
| Zincirleme            | Artan tonlarda patlama sesleri (müzikal) |
| Time bar dolmak üzere | Gerilim tonu, kalp atışı benzeri         |
| Oyun sonu             | Dramatik kapanış sesi                    |

Ses dosyaları için placeholder asset'ler oluştur, sonra gerçek seslerle değiştirilecek.

---

## Veri Modeli

```dart
enum BoxColor { blue, red, yellow }

enum SpecialType { columnBomb, rowBomb, timeFreezer, rowRemover, rowAdder }

class GameBox {
  final BoxColor color;
  final SpecialType? specialType;
  int columnIndex;
  int rowIndex;
  // animasyon durumu için gerekli fieldlar
}

class GameState {
  List<List<GameBox>> columns; // 3 sütun, her biri GameBox listesi
  int score;
  int highScore;
  double timeBarProgress; // 0.0 - 1.0
  double timeBarDuration; // mevcut süre (saniye)
  int totalRowsAdded; // zorluk hesabı için
  int? selectedColumnIndex; // null = seçim yok
  int chainCount; // mevcut zincirleme sayısı
  bool isGameOver;
  bool isFTUECompleted;
}
```

---

## Config / Constants

Tüm dengeleme değerleri tek bir yerde toplanmalı:

```dart
class GameConfig {
  static const int columnCount = 3;
  static const int maxColumnHeight = 8;
  static const int colorCount = 3;
  static const int matchRequired = 3;

  // Puanlama
  static const int baseMatchScore = 100;
  static const int extraBoxBonus = 50;

  // Time bar süreleri (satır sayısına göre)
  static const Map<int, double> timeBarDurations = {
    0: 4.0,   // satır 1-10
    10: 3.2,  // satır 11-20
    20: 2.5,  // satır 21-30
    30: 2.0,  // satır 31-40
    40: 1.5,  // satır 41+ (minimum)
  };
  static const double minTimeBarDuration = 1.5;

  // Animasyon süreleri
  static const double moveAnimationDuration = 0.2;
  static const double popAnimationDuration = 0.3;
  static const double gravityAnimationDuration = 0.15;
  static const double pushUpAnimationDuration = 0.25;

  // Başlangıç
  static const int initialRows = 2; // oyun başında önceden yüklü satır sayısı

  // Uyarı eşiği
  static const int warningThreshold = 6; // bu ve üzeri kutuda uyarı
}
```

---

## Proje Yapısı (Önerilen)

```
lib/
├── main.dart
├── game/
│   ├── stack_clash_game.dart      # FlameGame ana sınıfı
│   ├── components/
│   │   ├── box_component.dart     # Tek kutu komponenti
│   │   ├── column_component.dart  # Sütun komponenti
│   │   ├── time_bar_component.dart
│   │   ├── score_display.dart
│   │   └── combo_display.dart
│   ├── systems/
│   │   ├── match_system.dart      # Eşleşme kontrolü
│   │   ├── gravity_system.dart    # Yerçekimi / düşme
│   │   ├── spawn_system.dart      # Kutu oluşturma
│   │   └── score_system.dart      # Puanlama
│   └── config/
│       └── game_config.dart       # Tüm sabitler
├── screens/
│   ├── main_menu_screen.dart
│   ├── game_screen.dart
│   ├── pause_overlay.dart
│   └── game_over_overlay.dart
├── models/
│   ├── game_box.dart
│   ├── game_state.dart
│   └── enums.dart
├── services/
│   ├── storage_service.dart       # SharedPreferences
│   └── audio_service.dart         # Ses yönetimi
└── utils/
    └── constants.dart
```

---

## MVP (v1.0) Scope — Sadece bunları implement et

1. 3 sütun, 3 renk, temel kutu mekaniği
2. Seç ve taşı kontrolü (tap-based, ark animasyonu)
3. 3+ eşleşme ve patlama sistemi
4. Yerçekimi (düşen kutular)
5. Zincirleme patlamalar ve combo puanlama
6. Time bar ve hızlanma sistemi
7. UI: skor göstergesi, time bar, en yüksek skor
8. Ekranlar: ana menü, oyun ekranı, duraklama, oyun sonu
9. Yüksek skor kaydı (SharedPreferences)
10. Ses efektleri (placeholder) ve temel animasyonlar
11. FTUE (ilk oyun rehberliği)
12. Sütun doluluk uyarısı (6+ kutu)

**Özel kutular MVP'ye dahil DEĞİL.** Sadece veri modeli hazır olsun (`SpecialType` enum'u), implementasyon v1.1'de yapılacak.

---

## Dikkat Edilecek Noktalar

- Time bar taşıma ve zincirleme sırasında **DURMAZ**. Oyun her zaman devam eder.
- Eşleşme kontrolü her taşımadan ve her satır eklemesinden sonra **tüm sütunlarda** yapılır.
- Yerçekimi animasyonu bittikten sonra tekrar eşleşme kontrolü yapılır (zincirleme).
- Zincirleme bitene kadar (yeni eşleşme kalmayıncaya kadar) döngü devam eder.
- Oyun başında ilk 2-3 satır önceden yerleştirilir, bu satırlarda 3'lü eşleşme **olmamalıdır**.
- Renk ataması tamamen rastgele, ama başlangıç yerleşiminde eşleşme kontrolü yapılmalı.
