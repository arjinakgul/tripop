import 'dart:ui';
import 'package:flutter/material.dart';
import '../game/config/game_config.dart';
import '../services/ad_service.dart';
import '../services/storage_service.dart';

class GameOverOverlay extends StatefulWidget {
  final int score;
  final int highScore;
  final bool isNewHighScore;
  final VoidCallback onReplay;
  final VoidCallback onMainMenu;
  final AdService? adService;
  final StorageService? storageService;
  final bool hasUsedContinue;
  final VoidCallback onContinue;

  const GameOverOverlay({
    super.key,
    required this.score,
    required this.highScore,
    required this.isNewHighScore,
    required this.onReplay,
    required this.onMainMenu,
    required this.onContinue,
    this.adService,
    this.storageService,
    this.hasUsedContinue = false,
  });

  @override
  State<GameOverOverlay> createState() => _GameOverOverlayState();
}

class _GameOverOverlayState extends State<GameOverOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnim;
  late Animation<double> _fadeAnim;

  bool _isShowingAd = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _scaleAnim = CurvedAnimation(
      parent: _controller,
      curve: Curves.elasticOut,
    );
    _fadeAnim = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onReplayPressed() async {
    if (_isShowingAd) return;
    setState(() => _isShowingAd = true);
    await _maybeShowInterstitial();
    if (!mounted) return;
    widget.onReplay();
  }

  Future<void> _onMainMenuPressed() async {
    if (_isShowingAd) return;
    setState(() => _isShowingAd = true);
    await _maybeShowInterstitial();
    if (!mounted) return;
    widget.onMainMenu();
  }

  Future<void> _maybeShowInterstitial() async {
    if (!GameConfig.adsEnabled) return;
    if (widget.hasUsedContinue) return;
    final storage = widget.storageService;
    final ad = widget.adService;
    if (storage == null || ad == null) return;

    final count = storage.gamesPlayedCount;
    if (count == 0) return;
    if (count % GameConfig.interstitialFrequency != 0) return;

    final now = DateTime.now().millisecondsSinceEpoch;
    final last = storage.lastInterstitialEpochMs;
    if (now - last < GameConfig.interstitialMinIntervalSeconds * 1000) return;

    if (!ad.isInterstitialReady) return;

    await ad.showInterstitial();
    await storage.setLastInterstitialEpochMs(
      DateTime.now().millisecondsSinceEpoch,
    );
  }

  Future<void> _onWatchAdPressed() async {
    final ad = widget.adService;
    if (ad == null || _isShowingAd) return;

    setState(() => _isShowingAd = true);
    final earned = await ad.showRewardedContinue();
    if (!mounted) return;

    if (earned) {
      widget.onContinue();
    } else {
      setState(() => _isShowingAd = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ad failed to load, please try again'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final showContinueButton = GameConfig.adsEnabled && !widget.hasUsedContinue;
    final adReady = widget.adService?.isRewardedReady ?? false;

    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
      child: FadeTransition(
        opacity: _fadeAnim,
        child: Container(
          color: Colors.black.withValues(alpha: 0.6),
          child: Center(
            child: ScaleTransition(
              scale: _scaleAnim,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 36),
                padding:
                    const EdgeInsets.symmetric(horizontal: 32, vertical: 36),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white.withValues(alpha: 0.12),
                      Colors.white.withValues(alpha: 0.05),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Skor
                    Text(
                      '${widget.score}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 64,
                        fontWeight: FontWeight.w900,
                        height: 1,
                        shadows: [
                          Shadow(
                            color: Colors.black45,
                            blurRadius: 8,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'SCORE',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.4),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 4,
                      ),
                    ),

                    const SizedBox(height: 20),

                    if (widget.isNewHighScore)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.amber.withValues(alpha: 0.25),
                              Colors.orange.withValues(alpha: 0.15),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.amber.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.auto_awesome,
                                color: Colors.amber.shade300, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              'NEW RECORD!',
                              style: TextStyle(
                                color: Colors.amber.shade200,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 2,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.emoji_events_rounded,
                              color: Colors.white.withValues(alpha: 0.3),
                              size: 16),
                          const SizedBox(width: 6),
                          Text(
                            'BEST: ${widget.highScore}',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.4),
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),

                    const SizedBox(height: 32),

                    if (showContinueButton) ...[
                      _buildContinueButton(adReady),
                      const SizedBox(height: 12),
                    ],

                    _buildButton(
                      'PLAY AGAIN',
                      _isShowingAd ? null : _onReplayPressed,
                      const Color(0xFF3B82F6),
                      Icons.refresh_rounded,
                    ),
                    const SizedBox(height: 12),
                    _buildButton(
                      'MAIN MENU',
                      _isShowingAd ? null : _onMainMenuPressed,
                      Colors.white.withValues(alpha: 0.1),
                      Icons.home_rounded,
                      textColor: Colors.white70,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContinueButton(bool adReady) {
    final disabled = !adReady || _isShowingAd;
    final label = _isShowingAd
        ? 'OPENING AD...'
        : adReady
            ? 'WATCH AD TO CONTINUE'
            : 'LOADING AD...';

    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton.icon(
        onPressed: disabled ? null : _onWatchAdPressed,
        icon: const Icon(Icons.play_circle_outline_rounded, size: 22),
        label: Text(label),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF10B981),
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFF10B981).withValues(alpha: 0.35),
          disabledForegroundColor: Colors.white.withValues(alpha: 0.7),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.5,
          ),
        ),
      ),
    );
  }

  Widget _buildButton(
    String text,
    VoidCallback? onPressed,
    Color bgColor,
    IconData icon, {
    Color textColor = Colors.white,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 20),
        label: Text(text),
        style: ElevatedButton.styleFrom(
          backgroundColor: bgColor,
          foregroundColor: textColor,
          disabledBackgroundColor: bgColor.withValues(alpha: 0.4),
          disabledForegroundColor: textColor.withValues(alpha: 0.5),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            letterSpacing: 2,
          ),
        ),
      ),
    );
  }
}
