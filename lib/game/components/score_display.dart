import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flutter/material.dart';

class ScoreDisplay extends PositionComponent {
  int _score = 0;
  int highScore = 0;
  int _displayedScore = 0;
  double _scoreAnimTimer = 0;

  // Cached dynamic painters — rebuilt only when underlying value changes
  TextPainter? _scorePainter;
  int _cachedDisplayedScore = -1;
  TextPainter? _highScorePainter;
  int _cachedHighScore = -1;

  // Static label painters — built once on first render
  TextPainter? _labelPainter;
  TextPainter? _bestLabelPainter;

  set score(int value) {
    if (value < _displayedScore) {
      _displayedScore = value;
    }
    _score = value;
  }

  int get score => _score;

  void _ensureLabels() {
    _labelPainter ??= TextPainter(
      text: TextSpan(
        text: 'SKOR',
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.4),
          fontSize: 9,
          fontWeight: FontWeight.w600,
          letterSpacing: 3,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    _bestLabelPainter ??= TextPainter(
      text: TextSpan(
        text: 'EN \u0130Y\u0130',
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.3),
          fontSize: 9,
          fontWeight: FontWeight.w600,
          letterSpacing: 2,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_displayedScore < _score) {
      _scoreAnimTimer += dt;
      if (_scoreAnimTimer > 0.02) {
        _scoreAnimTimer = 0;
        final diff = _score - _displayedScore;
        _displayedScore += (diff * 0.2).ceil().clamp(1, diff);
      }
    }
  }

  void animateScoreBump() {
    scale = Vector2.all(1.0);
    add(
      ScaleEffect.to(
        Vector2.all(1.15),
        EffectController(
          duration: 0.1,
          reverseDuration: 0.15,
          curve: Curves.easeOut,
        ),
      ),
    );
  }

  @override
  void render(Canvas canvas) {
    _ensureLabels();

    // Skor (sol) — rebuild only when _displayedScore changes
    if (_displayedScore != _cachedDisplayedScore || _scorePainter == null) {
      _cachedDisplayedScore = _displayedScore;
      _scorePainter = TextPainter(
        text: TextSpan(
          text: '$_displayedScore',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: 1,
            shadows: [
              Shadow(color: Colors.black45, blurRadius: 4, offset: Offset(0, 2)),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    }
    _scorePainter!.paint(canvas, const Offset(0, 2));

    // "SKOR" etiketi (statik)
    _labelPainter!.paint(canvas, const Offset(0, -8));

    // En yüksek skor (sağ) — rebuild only when _highScore changes
    if (highScore != _cachedHighScore || _highScorePainter == null) {
      _cachedHighScore = highScore;
      _highScorePainter = TextPainter(
        text: TextSpan(
          text: '$highScore',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.5),
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    }
    _highScorePainter!.paint(
      canvas,
      Offset(size.x - _highScorePainter!.width, 6),
    );

    // "EN İYİ" etiketi (statik)
    _bestLabelPainter!.paint(
      canvas,
      Offset(size.x - _bestLabelPainter!.width, -8),
    );
  }
}
