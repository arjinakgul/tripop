import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flutter/material.dart';

class ComboDisplay extends PositionComponent {
  int comboCount = 0;
  int _bonusPoints = 0;
  double _opacity = 0.0;
  double _fadeTimer = 0;
  bool _isAllClear = false;

  static const List<Color> _comboColors = [
    Colors.white,
    Color(0xFFFFD700), // x2 gold
    Color(0xFFFF6B6B), // x3 red-pink
    Color(0xFFFF3838), // x4+ intense red
  ];

  // Cached painters — rebuilt only when value changes
  TextPainter? _countPainter;
  int _cachedCount = -1;
  double _cachedCountOpacity = -1;
  TextPainter? _bonusPainter;
  int _cachedBonus = -1;
  double _cachedBonusOpacity = -1;

  // Cached label painters — per color tier (combo coloring depends on count tier)
  final Map<int, TextPainter> _comboLabelCache = {};
  double _cachedComboLabelOpacity = -1;

  // "ALL CLEAR!" painters
  TextPainter? _allClearPainter;
  double _cachedAllClearOpacity = -1;
  TextPainter? _allClearBonusPainter;

  // Reusable paint objects — mutated in place
  final Paint _glowPaint = Paint()
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 25);
  final Paint _allClearGlowPaint = Paint()
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 30);

  // Track active scale effect so we can remove only that one without O(n) scan
  Effect? _activeScaleEffect;

  void _removeActiveEffect() {
    final e = _activeScaleEffect;
    if (e != null && e.isMounted) {
      e.removeFromParent();
    }
    _activeScaleEffect = null;
  }

  void showCombo(int count, {int bonusPoints = 0}) {
    comboCount = count;
    _bonusPoints = bonusPoints;
    _isAllClear = false;
    _opacity = 1.0;
    _fadeTimer = 0;
    scale = Vector2.all(0.3);

    _removeActiveEffect();
    final eff = ScaleEffect.to(
      Vector2.all(1.0),
      EffectController(duration: 0.4, curve: Curves.elasticOut),
    );
    _activeScaleEffect = eff;
    add(eff);
  }

  void showAllClear() {
    _isAllClear = true;
    comboCount = 0;
    _opacity = 1.0;
    _fadeTimer = 0;
    scale = Vector2.all(0.3);

    _removeActiveEffect();
    final eff = ScaleEffect.to(
      Vector2.all(1.0),
      EffectController(duration: 0.5, curve: Curves.elasticOut),
    );
    _activeScaleEffect = eff;
    add(eff);
  }

  void hide() {
    _opacity = 0.0;
    comboCount = 0;
    _isAllClear = false;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_opacity > 0) {
      _fadeTimer += dt;
      if (_fadeTimer > 1.2) {
        _opacity -= dt * 2;
        if (_opacity < 0) _opacity = 0;
      }
    }
  }

  @override
  void render(Canvas canvas) {
    if (_opacity <= 0) return;

    if (_isAllClear) {
      _renderAllClear(canvas);
      return;
    }

    if (comboCount < 2) return;

    final colorIdx = (comboCount - 2).clamp(0, _comboColors.length - 1);
    final color = _comboColors[colorIdx];

    // Glow arka plan — reuse Paint, mutate color
    _glowPaint.color = color.withValues(alpha: _opacity * 0.3);
    canvas.drawCircle(Offset.zero, 50, _glowPaint);

    // Combo sayı metni — rebuild painter only when count or opacity changes
    if (comboCount != _cachedCount ||
        _opacity != _cachedCountOpacity ||
        _countPainter == null) {
      _cachedCount = comboCount;
      _cachedCountOpacity = _opacity;
      _countPainter = TextPainter(
        text: TextSpan(
          text: 'x$comboCount',
          style: TextStyle(
            color: color.withValues(alpha: _opacity),
            fontSize: 52,
            fontWeight: FontWeight.w900,
            letterSpacing: 2,
            shadows: [
              Shadow(
                color: color.withValues(alpha: _opacity * 0.6),
                blurRadius: 16,
              ),
              Shadow(
                color: Colors.black.withValues(alpha: _opacity * 0.5),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    }

    // "COMBO" alt yazı — cached per color tier; invalidated when opacity changes
    if (_opacity != _cachedComboLabelOpacity) {
      _comboLabelCache.clear();
      _cachedComboLabelOpacity = _opacity;
    }
    final comboPainter = _comboLabelCache.putIfAbsent(colorIdx, () {
      return TextPainter(
        text: TextSpan(
          text: 'COMBO',
          style: TextStyle(
            color: color.withValues(alpha: _opacity * 0.8),
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: 4,
            shadows: [
              Shadow(
                color: Colors.black.withValues(alpha: _opacity * 0.4),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    });

    final countPainter = _countPainter!;
    final totalHeight = countPainter.height + comboPainter.height + 2;
    final topY = -totalHeight / 2;

    countPainter.paint(canvas, Offset(-countPainter.width / 2, topY));
    comboPainter.paint(
      canvas,
      Offset(-comboPainter.width / 2, topY + countPainter.height + 2),
    );

    // Bonus puan — cached by value and opacity
    if (_bonusPoints > 0) {
      if (_bonusPoints != _cachedBonus ||
          _opacity != _cachedBonusOpacity ||
          _bonusPainter == null) {
        _cachedBonus = _bonusPoints;
        _cachedBonusOpacity = _opacity;
        _bonusPainter = TextPainter(
          text: TextSpan(
            text: '+$_bonusPoints',
            style: TextStyle(
              color: Colors.white.withValues(alpha: _opacity * 0.7),
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
      }
      _bonusPainter!.paint(
        canvas,
        Offset(-_bonusPainter!.width / 2,
            topY + countPainter.height + comboPainter.height + 8),
      );
    }
  }

  void _renderAllClear(Canvas canvas) {
    const color = Color(0xFF7BED9F);

    _allClearGlowPaint.color = color.withValues(alpha: _opacity * 0.4);
    canvas.drawCircle(Offset.zero, 60, _allClearGlowPaint);

    if (_opacity != _cachedAllClearOpacity || _allClearPainter == null) {
      _cachedAllClearOpacity = _opacity;
      _allClearPainter = TextPainter(
        text: TextSpan(
          text: 'ALL CLEAR!',
          style: TextStyle(
            color: color.withValues(alpha: _opacity),
            fontSize: 36,
            fontWeight: FontWeight.w900,
            letterSpacing: 3,
            shadows: [
              Shadow(
                color: color.withValues(alpha: _opacity * 0.6),
                blurRadius: 20,
              ),
              Shadow(
                color: Colors.black.withValues(alpha: _opacity * 0.5),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      _allClearBonusPainter = TextPainter(
        text: TextSpan(
          text: '+${1000}',
          style: TextStyle(
            color: Colors.white.withValues(alpha: _opacity * 0.7),
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    }

    final painter = _allClearPainter!;
    painter.paint(
      canvas,
      Offset(-painter.width / 2, -painter.height / 2),
    );

    final bonusPainter = _allClearBonusPainter!;
    bonusPainter.paint(
      canvas,
      Offset(-bonusPainter.width / 2, painter.height / 2 + 4),
    );
  }
}
