import 'dart:math';
import 'package:flame/components.dart';
import 'package:flutter/material.dart';

class TimeBarComponent extends PositionComponent {
  double progress = 0.0;

  static const double barHeight = 6.0;
  static const double barPadding = 16.0;

  double _pulsePhase = 0;
  bool _isFrozen = false;
  double _frozenPhase = 0;

  void setFrozen(bool frozen) {
    _isFrozen = frozen;
    if (frozen) {
      progress = 0.0;
      _frozenPhase = 0;
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_isFrozen) {
      _frozenPhase += dt * 6;
    }
    if (progress > 0.75) {
      _pulsePhase += dt * 8;
    }
  }

  @override
  void render(Canvas canvas) {
    final barWidth = size.x - barPadding * 2;

    // Arka plan
    final bgRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(barPadding, 0, barWidth, barHeight),
      const Radius.circular(barHeight / 2),
    );
    canvas.drawRRect(bgRect, Paint()..color = Colors.white.withValues(alpha: 0.08));

    if (progress <= 0) return;

    // Renk geçişi
    final Color startColor;
    final Color endColor;
    if (progress > 0.75) {
      startColor = const Color(0xFFFF6B6B);
      endColor = const Color(0xFFEE5A24);
    } else if (progress > 0.5) {
      startColor = const Color(0xFFFFBE76);
      endColor = const Color(0xFFF0932B);
    } else {
      startColor = const Color(0xFF7BED9F);
      endColor = const Color(0xFF2ED573);
    }

    final fillWidth = barWidth * progress.clamp(0.0, 1.0);
    final fillRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(barPadding, 0, fillWidth, barHeight),
      const Radius.circular(barHeight / 2),
    );

    // Gradient dolgu
    canvas.drawRRect(
      fillRect,
      Paint()
        ..shader = LinearGradient(colors: [startColor, endColor])
            .createShader(Rect.fromLTWH(barPadding, 0, fillWidth, barHeight)),
    );

    // Üst parlama
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(barPadding, 0, fillWidth, barHeight / 2),
        const Radius.circular(barHeight / 2),
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.2),
    );

    // Dolmak üzereyken pulse
    if (progress > 0.75) {
      final pulseAlpha = 0.1 + 0.1 * sin(_pulsePhase);
      canvas.drawRRect(
        fillRect.inflate(2),
        Paint()
          ..color = Colors.red.withValues(alpha: pulseAlpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
    }

    // Frozen overlay — buz mavisi bar
    if (_isFrozen) {
      final frozenRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(barPadding, 0, barWidth, barHeight),
        const Radius.circular(barHeight / 2),
      );
      const iceGradient = LinearGradient(
        colors: [Color(0xFF74B9FF), Color(0xFF0984E3)],
      );
      canvas.drawRRect(
        frozenRect,
        Paint()..shader = iceGradient.createShader(Rect.fromLTWH(barPadding, 0, barWidth, barHeight)),
      );
      final shimmerAlpha = 0.2 + 0.15 * sin(_frozenPhase);
      canvas.drawRRect(frozenRect, Paint()..color = Colors.white.withValues(alpha: shimmerAlpha));
    }
  }
}
