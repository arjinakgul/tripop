import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import '../game/tripop_game.dart';
import '../services/audio_service.dart';
import '../services/storage_service.dart';
import '../services/ad_service.dart';
import 'pause_overlay.dart';
import 'game_over_overlay.dart';

class GameScreen extends StatefulWidget {
  final int highScore;
  final VoidCallback onMainMenu;
  final Function(int score) onGameEnd;
  final AudioService? audioService;
  final StorageService? storageService;
  final AdService? adService;
  final int columnCount;
  final int colorCount;

  const GameScreen({
    super.key,
    required this.highScore,
    required this.onMainMenu,
    required this.onGameEnd,
    this.audioService,
    this.storageService,
    this.adService,
    this.columnCount = 3,
    this.colorCount = 3,
  });

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late TripopGame _game;

  @override
  void initState() {
    super.initState();
    _game = TripopGame(
      columnCount: widget.columnCount,
      colorCount: widget.colorCount,
      storageService: widget.storageService,
    )
      ..highScore = widget.highScore
      ..audioService = widget.audioService
      ..onGameOver = _onGameOver;
  }

  void _onGameOver() {
    widget.onGameEnd(_game.score);
  }

  @override
  Widget build(BuildContext context) {
    _game.safeAreaTop = MediaQuery.of(context).padding.top;

    return Scaffold(
      body: Stack(
        children: [
          GameWidget(
            game: _game,
            overlayBuilderMap: {
              'pause': (context, game) => PauseOverlay(
                    onResume: () => _game.resume(),
                    onMainMenu: widget.onMainMenu,
                    audioService: widget.audioService,
                  ),
              'gameOver': (context, game) => GameOverOverlay(
                    score: _game.score,
                    highScore: _game.highScore,
                    isNewHighScore:
                        _game.score >= _game.highScore && _game.score > 0,
                    onReplay: () {
                      setState(() {
                        _game.reset();
                      });
                    },
                    onMainMenu: widget.onMainMenu,
                    adService: widget.adService,
                    storageService: widget.storageService,
                    hasUsedContinue: _game.hasUsedContinueThisRun,
                    onContinue: () {
                      setState(() {
                        _game.applyContinue();
                      });
                    },
                  ),
            },
          ),

          // Pause butonu — header alanında skor ile aynı hizada
          Positioned(
            top: MediaQuery.of(context).padding.top + 14,
            right: 16,
            child: _buildIconButton(
              Icons.pause_rounded,
              () => _game.pause(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIconButton(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Icon(icon, color: Colors.white38, size: 18),
      ),
    );
  }
}
