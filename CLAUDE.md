# Tripop - Geliştirme Notları

## Proje
Flutter + Flame Engine casual puzzle oyunu. 3 sütun, 3 renk kutu eşleştirme, endless/survival mod.

## Tech Stack
- Flutter 3.32.7, Dart 3.8.1
- Flame Engine 1.35.1, flame_audio 2.11.14
- SharedPreferences (yüksek skor, ayarlar)

## Proje Yapısı
```
lib/
├── main.dart                          # Giriş noktası, audio/storage init
├── game/
│   ├── tripop_game.dart               # Ana FlameGame — oyun mantığı + ses + parçacıklar
│   ├── config/game_config.dart        # Sabitler ve dengeleme değerleri
│   └── components/
│       ├── box_component.dart         # Kutu: gradient, glow, gölge, parçacık efekti
│       ├── column_component.dart      # Sütun: glassmorphism, uyarı pulse
│       ├── time_bar_component.dart    # Time bar: gradient, pulse
│       ├── score_display.dart         # Skor: sayaç animasyonu, bump efekti
│       └── combo_display.dart         # Combo: elastic bounce, renk kademesi
├── models/
│   ├── enums.dart                     # BoxColor, SpecialType
│   └── game_box.dart                  # GameBox veri modeli
├── screens/
│   ├── main_menu_screen.dart          # Ana menü: gradient orbs, pulse buton
│   ├── game_screen.dart               # GameWidget + glassmorphism butonlar
│   ├── pause_overlay.dart             # Blur + glassmorphism
│   └── game_over_overlay.dart         # Animated entry + blur
└── services/
    ├── storage_service.dart           # SharedPreferences
    └── audio_service.dart             # flame_audio entegrasyonu
assets/audio/                          # WAV ses dosyaları
```

## Tamamlanan
- MVP tüm mekanikleri (seç/taşı, eşleşme, patlama, yerçekimi, zincirleme, time bar)
- Visual polish: gradient kutular, glow efekti, gölgeler, glassmorphism sütunlar
- Parçacık efektleri (patlama sırasında renkli parçacıklar)
- Ses efektleri (ElevenLabs SFX v2 ile üretildi: tap, deselect, drop, pop, combo, special, warning, game_over)
- Modern UI: blur overlay'ler, gradient butonlar, animasyonlu geçişler
- Skor sayaç animasyonu ve bump efekti
- Full-screen layout: üst bar (skor + time bar + pause) + ekranı kaplayan sütunlar
- Responsive boyutlandırma: boxHeight ekran boyutuna göre dinamik hesaplanıyor
- Kutular yatay dikdörtgen (geniş/alçak, ~3:1 oran)
- maxColumnHeight=16, warningThreshold=13
- All Clear bonus: board tamamen boşalınca +1000 puan
- Basılı tutma ile time bar 4x hızlandırma
- Input queue: animasyon sırasında tap kuyruğa alınır, bitince işlenir
- Hızlı animasyonlar (move=0.12s, pop=0.18s, gravity=0.08s)
- App icon: Oyun içi gameplay görünümü (renkli bloklar), tüm platformlarda (iOS/Android/macOS/Web/Windows)

## Yapılacak
- Özel kutular (v1.1 — sadece enum hazır)
- Firebase Analytics
- Renk körü desteği (v1.1)
- Ayarlar ekranı (ses açma/kapama zaten storage'da)

## Godot 4.7 Portu (godot/)
Oyun Godot 4.7.2'ye taşındı — Flutter projesi karşılaştırma için yerinde duruyor.
Detaylar ve App Store Connect adımları için `godot/README.md`.

- Kurallar `godot/scripts/core/board.gd` içinde saf mantık (node/timer/callback yok);
  senkron çözülüp bir olay listesi döndürüyor, view bunu tween zaman çizelgesi olarak oynatıyor.
  Flutter'daki `isAnimating` kilitlenmesi bu yapıda mümkün değil.
- Export: `./godot/export_ios.sh` -> `build/ios/tripop.xcodeproj` -> Xcode'ta Archive.
  Her yüklemeden önce `export_presets.cfg` içindeki `application/version` artırılmalı.
  Godot 4.7.2 + eşleşen export template'leri gerekli.
- Testler: `GODOT=... ./godot/run_tests.sh` (72 test / 226K assertion, soak dahil)
  ve `GODOT=... ./godot/run_visual_tests.sh` (gerçek sahneyi render edip ekran görüntüsü alır).
- Renderer bilerek GL Compatibility — Mobile renderer A12 şartı koyup
  iPhone X/8/7'de kurulumu engelliyor.
- Godot'ta eklenenler: screen shake, hit-stop, squash-stretch, skor popup'ları,
  shockwave halkaları, titreşim, arka plana alınca otomatik duraklatma.
- Menüde 3/4/5 sütun ve 3/4/5 renk seçimi var, varsayılan 4x4, seçim kaydediliyor.
- 4 tema (Gece varsayılan, Koyu, Açık, Pastel) — ayarlardan seçiliyor.
  Tüm renkler `GameTheme` üzerinden geliyor; `is_light` açık temalarda yüzey/metin/orb
  yönünü ters çeviriyor. Oyun içinde tema değişimi koşuyu bozmadan yerinde uygulanıyor.
  `test_theme.gd` kontrast (WCAG AA) ve renk ayrımını doğruluyor.
- Row bomb kendi seviyesindeki kutuları patlatır (tabandan sayılan seviye).
  Hedefler tetiklenme anında uid ile yakalanıyor: eskiden seviye indeksi her
  sütuna clamp'leniyordu (kısa sütun tepesindeki kutuyu kaybediyordu) ve
  tetikleyen eşleşme silindikten sonra kendi sütununda boşluğa düşen kutu
  patlıyordu.
- Combo sayacı zincirleme patlamaları da sayıyor: bir hamlenin yol açtığı her
  dalga sayaca ekleniyor (eskiden hamle başına 1). Oyuncunun sürüklemediği ama
  onun hamlesinden doğan patlamalar artık comboya dahil.
- Tasarım eklemeleri: kalınlaştırılmış time bar (6px -> 11px, alt safe area'nın üstünde),
  renk körü modu (kutulara daire/üçgen/kare/elmas sembolü, ayarlardan açılıyor).
- Reklamlar: AdMob, `addons/admob` (poingstudios/godot-admob-plugin v5.1.0, SPM ile
  Google Mobile Ads 13.9). Oyun yalnızca `Ads` autoload'u ile konuşur; SDK
  `scripts/ads/admob_backend.gd` arkasında ve sadece telefonda yüklenir. Masaüstünde
  ve testlerde backend yoktur: devam butonu görünmez, geçiş reklamı no-op.
  - Ödüllü: oyun sonunda "reklam izle, devam et" — her sütunun üstünden 8 kutu
    siler (`Board.continue_run`), koşu başına bir kez.
  - Geçiş: her 5 oyunda bir, en az 90 sn arayla, ödüllü izlenen koşuda yok
    (`Ads.should_show_interstitial`, `GameConfig.INTERSTITIAL_*`).
  - Debug build her zaman Google test birimlerini kullanır; canlı birim kimlikleri
    backend'in başında, uygulama kimliği `project.godot` -> `[admob]` altında.
  - Flutter'daki promosyon kodu (reklamsız kilit açma) bilerek taşınmadı: App Store
    3.1.1, IAP dışı kilit açma mekanizmalarını reddediyor.
- Dil: `scripts/core/l.gd` — İngilizce varsayılan, cihaz Türkçe ise Türkçe.
  Yeni metin eklerken iki dili de doldur; `test_continue.gd` eksik anahtarı yakalar.
- İlk oyunda üç adımlı, girişi engellemeyen ipucu paneli (`Storage.ftue_completed`).
- Android: `./godot/export_android.sh` -> `build/android/tripop.aab` (Play), `--apk` ile
  telefona kurulacak debug APK. Paket `com.tripop`, Gradle build (AdMob AAR'ları yüzünden),
  şablon `godot/android/` altına kurulur ve commit edilmez. İmza bilgisi
  `godot/android-signing.env` içinden okunur (gitignore'da). Her yüklemede iki Android
  preset'inde de `version/code` artırılmalı. `[admob]` altında Android uygulama kimliği
  yoksa script release üretmeyi reddeder. Geri tuşu oyunu duraklatır, menüde uygulamadan çıkar.
  Mağaza metinleri ve görseller `docs/play-store/`.
- Simülatör: Godot'un simülatör kütüphanesi yalnızca x86_64, bu yüzden
  `xcodebuild ... -sdk iphonesimulator ARCHS=x86_64 ONLY_ACTIVE_ARCH=NO` gerekir ve
  Rosetta altında oyun birkaç kat yavaş çalışır (açılış ~15 sn). Cihazda böyle değil.
- Dikkat: yüksek skorlar sıfırlanıyor (NSUserDefaults -> user://tripop.cfg),
  iOS minimum 12'den 15'e çıkıyor (AdMob eklentisi 15 istiyor), indirme boyutu ~35-45 MB'a çıkıyor.

## Notlar
- Arka plan rengi: 0xFF0f0f23 (derin lacivert)
- Kutular gradient + glass shine + drop shadow
- Overlay'ler BackdropFilter blur + glassmorphism panel
- Time bar dolmak üzereyken pulse efekti
- Sütun 13+ kutuyken kırmızı pulse uyarısı
- Kutu boyutları tamamen responsive (boxWidth = sütun genişliği - padding, boxHeight = sütun yüksekliği / maxRows - gap)
- Basılı tutma herhangi bir sütuna dokunarak aktifleşir, bırakınca durur
- Ses efektleri soft/minimal tarzda — select, deselect, drop ayrı sesler; match ve special patlama farklı sesler
- App icon kaynak dosyası: tripop_app_icon.png (430x430, proje kökünde)
