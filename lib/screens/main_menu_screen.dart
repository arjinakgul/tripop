import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/storage_service.dart';
import 'secret_code_modal.dart';

class MainMenuScreen extends StatefulWidget {
  final int highScore;
  final StorageService storage;
  final void Function(int columnCount, int colorCount) onPlay;
  final VoidCallback onSettings;

  const MainMenuScreen({
    super.key,
    required this.highScore,
    required this.storage,
    required this.onPlay,
    required this.onSettings,
  });

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen>
    with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late AnimationController _pulseController;
  late AnimationController _logoScaleController;
  late AnimationController _logoGlowController;
  late AnimationController _successFlashController;

  late Animation<double> _fadeAnim;
  late Animation<double> _pulseAnim;
  late Animation<double> _logoScaleAnim;

  int _selectedColumns = 3;
  int _selectedColors = 3;

  int _logoTapCount = 0;
  Timer? _resetTimer;

  bool _showingSuccessFlash = false;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeAnim = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );
    _fadeController.forward();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 0.9, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _logoScaleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
    _logoScaleAnim = Tween<double>(begin: 1.0, end: 1.0).animate(
      _logoScaleController,
    );

    _logoGlowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );

    _successFlashController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
  }

  @override
  void dispose() {
    _resetTimer?.cancel();
    _fadeController.dispose();
    _pulseController.dispose();
    _logoScaleController.dispose();
    _logoGlowController.dispose();
    _successFlashController.dispose();
    super.dispose();
  }

  void _onLogoTap() {
    _resetTimer?.cancel();
    _logoTapCount++;

    if (_logoTapCount >= 7) {
      _logoTapCount = 0;
      _runScalePulse(end: 1.3, curve: Curves.elasticOut, durationMs: 400);
      HapticFeedback.heavyImpact();
      _openSecretModal();
      return;
    }

    if (_logoTapCount == 4) {
      _runScalePulse(end: 1.05, durationMs: 100);
    } else if (_logoTapCount == 5) {
      _runScalePulse(end: 1.05, durationMs: 100);
      HapticFeedback.lightImpact();
    } else if (_logoTapCount == 6) {
      _runScalePulse(end: 1.05, durationMs: 100);
      _logoGlowController.forward(from: 0).whenComplete(() {
        if (!mounted) return;
        _logoGlowController.reverse();
      });
      HapticFeedback.mediumImpact();
    }

    _resetTimer = Timer(const Duration(seconds: 2), () {
      if (!mounted) return;
      _logoTapCount = 0;
    });
  }

  void _runScalePulse({
    required double end,
    Curve curve = Curves.easeOut,
    int durationMs = 100,
  }) {
    _logoScaleController.duration = Duration(milliseconds: durationMs);
    _logoScaleAnim = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: end)
            .chain(CurveTween(curve: curve)),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: end, end: 1.0)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 50,
      ),
    ]).animate(_logoScaleController);
    _logoScaleController.forward(from: 0);
  }

  Future<void> _openSecretModal() async {
    final result = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => SecretCodeModal(storage: widget.storage),
    );

    if (!mounted) return;

    if (result == secretCodeResultUnlocked) {
      HapticFeedback.heavyImpact();
      _playSuccessFlash();
    } else if (result == secretCodeResultReset) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('VIP mode reset'),
          duration: Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _playSuccessFlash() {
    setState(() => _showingSuccessFlash = true);
    _successFlashController.forward(from: 0).whenComplete(() {
      if (!mounted) return;
      setState(() => _showingSuccessFlash = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFF0f0f23),
                  Color(0xFF1a1a3e),
                  Color(0xFF0f0f23),
                ],
              ),
            ),
            child: SafeArea(
              child: FadeTransition(
                opacity: _fadeAnim,
                child: Stack(
                  children: [
                    ..._buildBackgroundOrbs(),

                    // Ayarlar
                    Positioned(
                      top: 16,
                      right: 16,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: IconButton(
                          icon: const Icon(Icons.settings_rounded,
                              color: Colors.white38),
                          onPressed: widget.onSettings,
                        ),
                      ),
                    ),

                    Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Spacer(flex: 2),

                          // Logo (tap target)
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: _onLogoTap,
                            child: AnimatedBuilder(
                              animation: Listenable.merge([
                                _logoScaleController,
                                _logoGlowController,
                              ]),
                              builder: (context, _) {
                                final glow = _logoGlowController.value;
                                return Transform.scale(
                                  scale: _logoScaleAnim.value,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(20),
                                      boxShadow: glow > 0
                                          ? [
                                              BoxShadow(
                                                color: const Color(0xFFA855F7)
                                                    .withValues(
                                                  alpha: 0.55 * glow,
                                                ),
                                                blurRadius: 40 * glow,
                                                spreadRadius: 6 * glow,
                                              ),
                                            ]
                                          : null,
                                    ),
                                    child: ShaderMask(
                                      shaderCallback: (bounds) =>
                                          const LinearGradient(
                                        colors: [
                                          Color(0xFF3B82F6),
                                          Color(0xFFEF4444),
                                          Color(0xFFF59E0B),
                                        ],
                                      ).createShader(bounds),
                                      child: const Text(
                                        'TRIPOP',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 64,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 10,
                                          height: 1,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'MATCH \u2022 POP \u2022 SURVIVE',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.35),
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 4,
                            ),
                          ),

                          const Spacer(flex: 2),

                          // Sütun seçimi
                          _buildSelector(
                            label: 'COLUMNS',
                            values: [3, 4, 5],
                            selected: _selectedColumns,
                            onChanged: (v) =>
                                setState(() => _selectedColumns = v),
                          ),
                          const SizedBox(height: 16),

                          // Renk seçimi
                          _buildSelector(
                            label: 'COLORS',
                            values: [3, 4, 5],
                            selected: _selectedColors,
                            onChanged: (v) =>
                                setState(() => _selectedColors = v),
                          ),

                          const SizedBox(height: 32),

                          // Oyna butonu
                          ScaleTransition(
                            scale: _pulseAnim,
                            child: GestureDetector(
                              onTap: () => widget.onPlay(
                                _selectedColumns,
                                _selectedColors,
                              ),
                              child: Container(
                                width: 200,
                                height: 60,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFF3B82F6),
                                      Color(0xFF2563EB),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(20),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF3B82F6)
                                          .withValues(alpha: 0.4),
                                      blurRadius: 24,
                                      offset: const Offset(0, 8),
                                    ),
                                  ],
                                ),
                                child: const Center(
                                  child: Text(
                                    'PLAY',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 4,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 40),

                          // Yüksek skor
                          if (widget.highScore > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.08),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.emoji_events_rounded,
                                      color:
                                          Colors.amber.withValues(alpha: 0.7),
                                      size: 18),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${widget.highScore}',
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.7),
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          const Spacer(flex: 1),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          if (_showingSuccessFlash)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _successFlashController,
                  builder: (context, _) {
                    final t = _successFlashController.value;
                    // Fade in (0..0.2), hold (0.2..0.7), fade out (0.7..1.0)
                    double opacity;
                    if (t < 0.2) {
                      opacity = t / 0.2;
                    } else if (t < 0.7) {
                      opacity = 1.0;
                    } else {
                      opacity = 1.0 - (t - 0.7) / 0.3;
                    }
                    return Opacity(
                      opacity: opacity.clamp(0.0, 1.0),
                      child: _buildSuccessOverlay(t),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSuccessOverlay(double t) {
    final iconScale = (t < 0.3)
        ? Curves.elasticOut.transform((t / 0.3).clamp(0.0, 1.0))
        : 1.0;

    return Container(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          colors: [
            const Color(0xFFA855F7).withValues(alpha: 0.45),
            const Color(0xFFEC4899).withValues(alpha: 0.30),
            const Color(0xFF0f0f23).withValues(alpha: 0.85),
          ],
          stops: const [0.0, 0.45, 1.0],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Transform.scale(
              scale: iconScale,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFFA855F7),
                      Color(0xFFEC4899),
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFA855F7).withValues(alpha: 0.6),
                      blurRadius: 40,
                      spreadRadius: 8,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color: Colors.white,
                  size: 80,
                ),
              ),
            ),
            const SizedBox(height: 28),
            ShaderMask(
              shaderCallback: (bounds) => const LinearGradient(
                colors: [
                  Color(0xFFFBBF24),
                  Color(0xFFEC4899),
                  Color(0xFFA855F7),
                ],
              ).createShader(bounds),
              child: const Text(
                'VIP MODE ACTIVE ✨',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelector({
    required String label,
    required List<int> values,
    required int selected,
    required ValueChanged<int> onChanged,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 56,
          child: Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.4),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 3,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Container(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.08),
            ),
          ),
          padding: const EdgeInsets.all(4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: values.map((v) {
              final isSelected = v == selected;
              return GestureDetector(
                onTap: () => onChanged(v),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 48,
                  height: 36,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFF3B82F6).withValues(alpha: 0.8)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(
                    child: Text(
                      '$v',
                      style: TextStyle(
                        color: isSelected
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.4),
                        fontSize: 16,
                        fontWeight:
                            isSelected ? FontWeight.w800 : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildBackgroundOrbs() {
    final rng = Random(42);
    return List.generate(5, (i) {
      final colors = [
        const Color(0xFF3B82F6),
        const Color(0xFFEF4444),
        const Color(0xFFF59E0B),
      ];
      return Positioned(
        left: rng.nextDouble() * 300 - 50,
        top: rng.nextDouble() * 600 + 50,
        child: Container(
          width: 100 + rng.nextDouble() * 120,
          height: 100 + rng.nextDouble() * 120,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                colors[i % 3].withValues(alpha: 0.08),
                colors[i % 3].withValues(alpha: 0.0),
              ],
            ),
          ),
        ),
      );
    });
  }
}
