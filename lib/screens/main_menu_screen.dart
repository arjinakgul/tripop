import 'dart:math';
import 'package:flutter/material.dart';

class MainMenuScreen extends StatefulWidget {
  final int highScore;
  final void Function(int columnCount, int colorCount) onPlay;
  final VoidCallback onSettings;

  const MainMenuScreen({
    super.key,
    required this.highScore,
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
  late Animation<double> _fadeAnim;
  late Animation<double> _pulseAnim;

  int _selectedColumns = 3;
  int _selectedColors = 3;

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
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0f0f23), Color(0xFF1a1a3e), Color(0xFF0f0f23)],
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

                      // Logo
                      ShaderMask(
                        shaderCallback: (bounds) => const LinearGradient(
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
                        label: 'SÜTUN',
                        values: [3, 4, 5],
                        selected: _selectedColumns,
                        onChanged: (v) => setState(() => _selectedColumns = v),
                      ),
                      const SizedBox(height: 16),

                      // Renk seçimi
                      _buildSelector(
                        label: 'RENK',
                        values: [3, 4, 5],
                        selected: _selectedColors,
                        onChanged: (v) => setState(() => _selectedColors = v),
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
                                'OYNA',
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
                                  color: Colors.amber.withValues(alpha: 0.7),
                                  size: 18),
                              const SizedBox(width: 8),
                              Text(
                                '${widget.highScore}',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.7),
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
