import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'screens/main_menu_screen.dart';
import 'screens/game_screen.dart';
import 'services/storage_service.dart';
import 'services/audio_service.dart';
import 'services/ad_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );

  final storage = StorageService();
  await storage.init();

  final audio = AudioService();
  await audio.init();
  audio.setEnabled(storage.isSoundEnabled);

  final ads = AdService();
  // Ads init artık consent flow'u (UMP + iOS ATT) yönetir; runApp'i bloklamaz.
  // Kullanıcı menüyü görür, arka planda consent prompt'ları sırayla yükselir.
  unawaited(
    ads.init(storage: storage).catchError((Object e) {
      debugPrint('[main] AdService init error: $e');
    }),
  );

  runApp(TripopApp(storage: storage, audio: audio, ads: ads));
}

class TripopApp extends StatefulWidget {
  final StorageService storage;
  final AudioService audio;
  final AdService ads;

  const TripopApp({
    super.key,
    required this.storage,
    required this.audio,
    required this.ads,
  });

  @override
  State<TripopApp> createState() => _TripopAppState();
}

class _TripopAppState extends State<TripopApp> {
  bool _isPlaying = false;
  int _selectedColumnCount = 3;
  int _selectedColorCount = 3;

  void _showSettings(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Container(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 24,
                bottom: MediaQuery.of(ctx).padding.bottom + 24,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFF1a1a3e).withValues(alpha: 0.95),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border(
                  top: BorderSide(
                      color: Colors.white.withValues(alpha: 0.1)),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Başlık
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'AYARLAR',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7),
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 4,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Ses ayarı
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          widget.audio.isEnabled
                              ? Icons.volume_up_rounded
                              : Icons.volume_off_rounded,
                          color: Colors.white.withValues(alpha: 0.6),
                          size: 22,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Ses Efektleri',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.7),
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Switch.adaptive(
                          value: widget.audio.isEnabled,
                          activeColor: const Color(0xFF3B82F6),
                          onChanged: (value) {
                            setSheetState(() {
                              widget.audio.setEnabled(value);
                              widget.storage.setSoundEnabled(value);
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tripop',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0f0f23),
      ),
      home: Builder(
        builder: (appContext) => _isPlaying
            ? GameScreen(
                highScore: widget.storage.highScore,
                audioService: widget.audio,
                storageService: widget.storage,
                adService: widget.ads,
                columnCount: _selectedColumnCount,
                colorCount: _selectedColorCount,
                onMainMenu: () {
                  setState(() => _isPlaying = false);
                },
                onGameEnd: (score) async {
                  if (score > widget.storage.highScore) {
                    await widget.storage.setHighScore(score);
                  }
                },
              )
            : MainMenuScreen(
                highScore: widget.storage.highScore,
                storage: widget.storage,
                onPlay: (int cols, int colors) {
                  setState(() {
                    _isPlaying = true;
                    _selectedColumnCount = cols;
                    _selectedColorCount = colors;
                  });
                },
                onSettings: () => _showSettings(appContext),
              ),
      ),
    );
  }
}
