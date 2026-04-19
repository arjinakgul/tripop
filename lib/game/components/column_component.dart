import 'dart:math';
import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flame/events.dart';
import 'package:flutter/material.dart';
import '../../models/game_box.dart';
import '../config/game_config.dart';
import 'box_component.dart';
import '../tripop_game.dart';

class ColumnComponent extends PositionComponent
    with TapCallbacks, HasGameReference<TripopGame> {
  final int columnIndex;
  final List<GameBox> boxes = [];
  final List<BoxComponent> boxComponents = [];
  bool isSelected = false;
  bool isWarning = false;

  static const double columnSpacing = 4;
  static const double boxPadding = 5.0;

  double _warningPhase = 0;
  double _boxHeight = 34.0;

  // Cached shader-bearing paint for the background — rebuilt when size or
  // isSelected changes.
  Paint? _bgPaint;
  Size? _cachedBgSize;
  bool? _cachedBgSelected;

  // Static-geometry paints — cheap, built once
  final Paint _borderPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1;
  final Paint _warningStrokePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.5;
  final Paint _warningBlurPaint = Paint()
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
  final Paint _selectGlowPaint = Paint()
    ..color = Colors.white.withValues(alpha: 0.08)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);

  ColumnComponent({required this.columnIndex});

  double get boxWidth => size.x - boxPadding * 2;
  double get boxHeight => _boxHeight;

  void initSize(double width, double height, double boxHeight) {
    size = Vector2(width, height);
    _boxHeight = boxHeight;
  }

  int get boxCount => boxes.length;
  bool get isFull => boxCount >= GameConfig.maxColumnHeight;
  bool get isEmpty => boxes.isEmpty;
  GameBox? get topBox => boxes.isNotEmpty ? boxes.last : null;
  BoxComponent? get topBoxComponent =>
      boxComponents.isNotEmpty ? boxComponents.last : null;

  Vector2 boxPositionAt(int rowIndex) {
    final x = boxPadding;
    final y = size.y - (rowIndex + 1) * (_boxHeight + BoxComponent.boxGap);
    return Vector2(x, y);
  }

  BoxComponent addBox(GameBox box) {
    box.columnIndex = columnIndex;
    box.rowIndex = boxes.length;
    boxes.add(box);

    final comp = BoxComponent(gameBox: box, width: boxWidth, height: _boxHeight);
    comp.position = boxPositionAt(box.rowIndex);
    boxComponents.add(comp);
    add(comp);

    _updateWarning();
    return comp;
  }

  (GameBox, BoxComponent)? removeTopBox() {
    if (boxes.isEmpty) return null;
    final box = boxes.removeLast();
    final comp = boxComponents.removeLast();
    remove(comp);
    _updateWarning();
    return (box, comp);
  }

  List<(GameBox, BoxComponent)> removeBoxesAt(Set<int> indices) {
    final removed = <(GameBox, BoxComponent)>[];
    final sortedIndices = indices.toList()..sort((a, b) => b.compareTo(a));
    for (final idx in sortedIndices) {
      if (idx < boxes.length) {
        removed.add((boxes.removeAt(idx), boxComponents.removeAt(idx)));
      }
    }
    for (int i = 0; i < boxes.length; i++) {
      boxes[i].rowIndex = i;
    }
    _updateWarning();
    return removed;
  }

  void repositionBoxes({VoidCallback? onComplete}) {
    if (boxComponents.isEmpty) {
      onComplete?.call();
      return;
    }
    int pending = 0;
    for (int i = 0; i < boxComponents.length; i++) {
      final target = boxPositionAt(i);
      if (boxComponents[i].position.distanceTo(target) > 1) {
        pending++;
        boxComponents[i].animateFallTo(target, onComplete: () {
          pending--;
          if (pending == 0) onComplete?.call();
        });
      }
    }
    if (pending == 0) onComplete?.call();
  }

  void pushUpBoxes({VoidCallback? onComplete}) {
    if (boxComponents.isEmpty) {
      onComplete?.call();
      return;
    }
    int pending = 0;
    for (int i = 0; i < boxComponents.length; i++) {
      final target = boxPositionAt(i);
      if (boxComponents[i].position.distanceTo(target) > 1) {
        pending++;
        boxComponents[i].animatePushUp(target, onComplete: () {
          pending--;
          if (pending == 0) onComplete?.call();
        });
      }
    }
    if (pending == 0) onComplete?.call();
  }

  void _updateWarning() {
    isWarning = boxCount >= GameConfig.warningThreshold;
  }

  void shake() {
    add(
      MoveByEffect(
        Vector2(8, 0),
        EffectController(
          duration: 0.04,
          reverseDuration: 0.04,
          repeatCount: 3,
        ),
      ),
    );
  }

  @override
  void onTapDown(TapDownEvent event) {
    game.onColumnTapped(columnIndex);
    game.setHolding(true);
  }

  @override
  void onTapUp(TapUpEvent event) {
    game.setHolding(false);
  }

  @override
  void onTapCancel(TapCancelEvent event) {
    game.setHolding(false);
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (isWarning) {
      _warningPhase += dt * 4;
    }
  }

  void _ensureBgPaint(Rect rect) {
    final curSize = rect.size;
    if (_bgPaint != null &&
        _cachedBgSize == curSize &&
        _cachedBgSelected == isSelected) {
      return;
    }
    _cachedBgSize = curSize;
    _cachedBgSelected = isSelected;
    final bgGradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: isSelected
          ? [
              Colors.white.withValues(alpha: 0.12),
              Colors.white.withValues(alpha: 0.06),
            ]
          : [
              Colors.white.withValues(alpha: 0.06),
              Colors.white.withValues(alpha: 0.02),
            ],
    );
    _bgPaint = Paint()..shader = bgGradient.createShader(rect);
  }

  @override
  void render(Canvas canvas) {
    final rect = size.toRect();
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(16));

    // Sütun arka plan — glassmorphism (cached)
    _ensureBgPaint(rect);
    canvas.drawRRect(rrect, _bgPaint!);

    // Kenar çizgisi — mutate cached paint's color
    _borderPaint.color =
        Colors.white.withValues(alpha: isSelected ? 0.25 : 0.08);
    canvas.drawRRect(rrect, _borderPaint);

    // Uyarı — pulsing kırmızı
    if (isWarning && !isSelected) {
      final warningAlpha = 0.15 + 0.15 * sin(_warningPhase);
      _warningStrokePaint.color =
          Colors.redAccent.withValues(alpha: warningAlpha);
      canvas.drawRRect(rrect, _warningStrokePaint);
      _warningBlurPaint.color =
          Colors.red.withValues(alpha: warningAlpha * 0.3);
      canvas.drawRRect(rrect, _warningBlurPaint);
    }

    // Seçim glow
    if (isSelected) {
      canvas.drawRRect(rrect.inflate(2), _selectGlowPaint);
    }

    super.render(canvas);
  }
}
