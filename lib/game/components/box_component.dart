import 'dart:math';
import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flame/particles.dart';
import 'package:flutter/material.dart';
import '../../models/enums.dart';
import '../../models/game_box.dart';
import '../config/game_config.dart';

class BoxComponent extends RectangleComponent {
  final GameBox gameBox;
  static const double boxGap = 4.0;
  static const double borderRadius = 10.0;

  // Glow animasyonu
  double _glowPhase = 0;
  bool _isGlowing = false;

  // Cached paints — mutated in place rather than reallocated per frame
  final Paint _glowPaint = Paint()
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
  late final Paint _shadowPaint;
  late final Paint _borderPaint;
  late final Paint _specialBgPaint;
  late final Paint _specialBorderPaint;
  late final Paint _specialPulsePaint;

  // Shader-bearing paints — rebuilt only when size changes
  Paint? _gradientPaint;
  Paint? _shinePaint;
  Size? _cachedSize;
  Path? _cachedShinePath;

  // Icon painter cached per specialType (icon size derived from box height,
  // which is fixed once size is set)
  TextPainter? _iconPainter;
  SpecialType? _cachedIconType;

  BoxComponent({
    required this.gameBox,
    double width = 100.0,
    double height = 34.0,
  }) : super(
          size: Vector2(width, height),
          paint: Paint()..color = gameBox.color.color,
        ) {
    _glowPhase = Random().nextDouble() * pi * 2;
    _shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.3)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    _borderPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    _specialBgPaint = Paint()..color = Colors.black.withValues(alpha: 0.7);
    _specialBorderPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    _specialPulsePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
  }

  // Renk için gradient ve highlight renkleri
  Color get _highlightColor =>
      Color.lerp(gameBox.color.color, Colors.white, 0.35)!;
  Color get _shadowColor =>
      Color.lerp(gameBox.color.color, Colors.black, 0.3)!;
  Color get _glowColor => gameBox.color.color.withValues(alpha: 0.4);

  void _ensureShaderPaints(Rect rect) {
    final curSize = rect.size;
    if (_cachedSize == curSize && _gradientPaint != null) return;
    _cachedSize = curSize;

    // Ana gradient dolgu
    final gradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [_highlightColor, gameBox.color.color, _shadowColor],
      stops: const [0.0, 0.45, 1.0],
    );
    _gradientPaint = Paint()..shader = gradient.createShader(rect);

    // Üst parlama (glass efekt)
    final shineRect = Rect.fromLTWH(3, 2, rect.width - 6, rect.height * 0.45);
    _shinePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: 0.35),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(shineRect);
    _cachedShinePath = Path()
      ..addRRect(RRect.fromRectAndRadius(
        shineRect,
        const Radius.circular(borderRadius - 2),
      ));

    // Icon painter depends on height — invalidate on size change
    _iconPainter = null;
    _cachedIconType = null;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _glowPhase += dt * 2.5;
  }

  @override
  void render(Canvas canvas) {
    final rect = size.toRect();
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(borderRadius));
    _ensureShaderPaints(rect);

    // Glow efekti (seçiliyken) — reuse Paint, mutate color per frame
    if (_isGlowing) {
      final glowIntensity = 0.3 + 0.15 * sin(_glowPhase);
      _glowPaint.color = _glowColor.withValues(alpha: glowIntensity);
      canvas.drawRRect(rrect.inflate(4), _glowPaint);
    }

    // Alt gölge
    canvas.drawRRect(rrect.shift(const Offset(0, 3)), _shadowPaint);

    // Ana gradient dolgu
    canvas.drawRRect(rrect, _gradientPaint!);

    // Üst parlama (glass efekt)
    canvas.drawPath(_cachedShinePath!, _shinePaint!);

    // İnce kenar çizgisi
    canvas.drawRRect(rrect, _borderPaint);

    // Özel kutu ikonu ve pulsing kenar
    if (gameBox.specialType != null) {
      _renderSpecialIcon(canvas, rect, rrect);
    }
  }

  Color _getSpecialBorderColor() {
    switch (gameBox.specialType!) {
      case SpecialType.columnBomb:
        return const Color(0xFFFF6B6B);
      case SpecialType.rowBomb:
        return const Color(0xFFFFBE76);
      case SpecialType.timeFreezer:
        return const Color(0xFF74B9FF);
      case SpecialType.rowRemover:
        return const Color(0xFF7BED9F);
      case SpecialType.rowAdder:
        return const Color(0xFFFF4757);
    }
  }

  IconData _getSpecialIcon() {
    switch (gameBox.specialType!) {
      case SpecialType.columnBomb:
        return Icons.swap_vert_rounded;
      case SpecialType.rowBomb:
        return Icons.swap_horiz_rounded;
      case SpecialType.timeFreezer:
        return Icons.ac_unit_rounded;
      case SpecialType.rowRemover:
        return Icons.remove_rounded;
      case SpecialType.rowAdder:
        return Icons.add_rounded;
    }
  }

  void _renderSpecialIcon(Canvas canvas, Rect rect, RRect rrect) {
    final center = Offset(rect.width / 2, rect.height / 2);
    final circleRadius = rect.height * 0.38;

    // Siyah daire arka plan + beyaz çerçeve (cached paints)
    canvas.drawCircle(center, circleRadius, _specialBgPaint);
    canvas.drawCircle(center, circleRadius, _specialBorderPaint);

    // Flutter material icon — cached per specialType
    if (_iconPainter == null || _cachedIconType != gameBox.specialType) {
      _cachedIconType = gameBox.specialType;
      final icon = _getSpecialIcon();
      final iconFontSize = circleRadius * 1.3;
      _iconPainter = TextPainter(
        text: TextSpan(
          text: String.fromCharCode(icon.codePoint),
          style: TextStyle(
            fontSize: iconFontSize,
            fontFamily: icon.fontFamily,
            package: icon.fontPackage,
            color: Colors.white.withValues(alpha: 0.95),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    }
    final iconPainter = _iconPainter!;
    iconPainter.paint(
      canvas,
      Offset(center.dx - iconPainter.width / 2,
          center.dy - iconPainter.height / 2),
    );

    // Pulsing kenar — reuse Paint, mutate color per frame
    final borderColor = _getSpecialBorderColor();
    final pulseAlpha = 0.4 + 0.2 * sin(_glowPhase);
    _specialPulsePaint.color = borderColor.withValues(alpha: pulseAlpha);
    canvas.drawRRect(rrect, _specialPulsePaint);
  }

  void setGlowing(bool glowing) {
    _isGlowing = glowing;
  }

  /// Ark animasyonuyla hedef pozisyona taşır
  void animateMoveTo(Vector2 target, {VoidCallback? onComplete}) {
    final start = position.clone();
    final mid = Vector2(
      (start.x + target.x) / 2,
      min(start.y, target.y) - 80,
    );

    add(
      MoveAlongPathEffect(
        Path()
          ..moveTo(start.x, start.y)
          ..quadraticBezierTo(mid.x, mid.y, target.x, target.y),
        EffectController(
          duration: GameConfig.moveAnimationDuration,
          curve: Curves.easeOutCubic,
        ),
        absolute: true,
        onComplete: onComplete,
      ),
    );
  }

  /// Pop/patlama animasyonu — önce büyü, sonra küçül
  void animatePop({VoidCallback? onComplete}) {
    // Önce hafif büyüme (squash)
    add(
      ScaleEffect.to(
        Vector2.all(1.2),
        EffectController(
          duration: 0.08,
          curve: Curves.easeOut,
        ),
      ),
    );
    // Sonra küçülüp kaybol
    add(
      SequenceEffect([
        ScaleEffect.to(
          Vector2.all(1.2),
          EffectController(duration: 0.08),
        ),
        ScaleEffect.to(
          Vector2.zero(),
          EffectController(
            duration: GameConfig.popAnimationDuration - 0.08,
            curve: Curves.easeInBack,
          ),
        ),
      ], onComplete: onComplete),
    );
    add(
      OpacityEffect.to(
        0,
        EffectController(
          startDelay: 0.08,
          duration: GameConfig.popAnimationDuration - 0.08,
          curve: Curves.easeIn,
        ),
      ),
    );
  }

  /// Patlama parçacık efekti oluşturur (parent'a eklenmek üzere)
  static ParticleSystemComponent createPopParticles(
    Vector2 globalPos,
    Color color,
    Vector2 boxSize,
  ) {
    final rng = Random();
    return ParticleSystemComponent(
      position: globalPos + Vector2(boxSize.x / 2, boxSize.y / 2),
      particle: Particle.generate(
        count: 12,
        lifespan: 0.6,
        generator: (i) {
          final angle = (i / 12) * pi * 2 + rng.nextDouble() * 0.5;
          final speed = 80.0 + rng.nextDouble() * 120;
          return AcceleratedParticle(
            speed: Vector2(cos(angle) * speed, sin(angle) * speed),
            acceleration: Vector2(0, 300),
            child: CircleParticle(
              radius: 2.5 + rng.nextDouble() * 3,
              paint: Paint()
                ..color = Color.lerp(
                  color,
                  Colors.white,
                  rng.nextDouble() * 0.5,
                )!.withValues(alpha: 0.9),
            ),
          );
        },
      ),
    );
  }

  /// columnBomb: Dikey shockwave — yukarı/aşağı parçacıklar
  static ParticleSystemComponent createColumnBombParticles(
    Vector2 globalPos,
    Vector2 boxSize,
  ) {
    final rng = Random();
    final center = globalPos + Vector2(boxSize.x / 2, boxSize.y / 2);
    const color = Color(0xFFFF6B6B);

    return ParticleSystemComponent(
      position: center,
      particle: Particle.generate(
        count: 36,
        lifespan: 1.0,
        generator: (i) {
          final goingUp = i < 18;
          final verticalSpeed =
              (200.0 + rng.nextDouble() * 200) * (goingUp ? -1 : 1);
          final horizontalJitter = (rng.nextDouble() - 0.5) * 60;

          return ScalingParticle(
            to: 0,
            child: AcceleratedParticle(
              speed: Vector2(horizontalJitter, verticalSpeed),
              acceleration: Vector2.zero(),
              child: CircleParticle(
                radius: 3.0 + rng.nextDouble() * 3.5,
                paint: Paint()
                  ..color = Color.lerp(
                          color, Colors.white, rng.nextDouble() * 0.4)!
                      .withValues(alpha: 0.9),
              ),
            ),
          );
        },
      ),
    );
  }

  /// rowBomb: Yatay sweep — sola/sağa parçacıklar
  static ParticleSystemComponent createRowBombParticles(
    Vector2 globalPos,
    Vector2 boxSize,
  ) {
    final rng = Random();
    final center = globalPos + Vector2(boxSize.x / 2, boxSize.y / 2);
    const color = Color(0xFFFFBE76);
    const gold = Color(0xFFFFD700);

    return ParticleSystemComponent(
      position: center,
      particle: Particle.generate(
        count: 36,
        lifespan: 0.9,
        generator: (i) {
          final goingLeft = i < 18;
          final horizontalSpeed =
              (180.0 + rng.nextDouble() * 220) * (goingLeft ? -1 : 1);
          final verticalJitter = (rng.nextDouble() - 0.5) * 80;
          final baseColor = Color.lerp(color, gold, rng.nextDouble())!;

          return ScalingParticle(
            to: 0,
            child: AcceleratedParticle(
              speed: Vector2(horizontalSpeed, verticalJitter),
              acceleration: Vector2(0, 40),
              child: CircleParticle(
                radius: 3.0 + rng.nextDouble() * 3.0,
                paint: Paint()
                  ..color = Color.lerp(
                          baseColor, Colors.white, rng.nextDouble() * 0.35)!
                      .withValues(alpha: 0.95),
              ),
            ),
          );
        },
      ),
    );
  }

  /// timeFreezer: Kar tanesi drift — yavaş radyal, dönen parçacıklar
  static ParticleSystemComponent createTimeFreezerParticles(
    Vector2 globalPos,
    Vector2 boxSize,
  ) {
    final rng = Random();
    final center = globalPos + Vector2(boxSize.x / 2, boxSize.y / 2);
    const iceBlue = Color(0xFF74B9FF);
    const lightIce = Color(0xFFA0D2FF);

    return ParticleSystemComponent(
      position: center,
      particle: Particle.generate(
        count: 30,
        lifespan: 1.5,
        generator: (i) {
          final angle = (i / 30) * pi * 2 + rng.nextDouble() * 0.3;
          final speed = 60.0 + rng.nextDouble() * 80;
          final baseColor = Color.lerp(iceBlue, lightIce, rng.nextDouble())!;

          return RotatingParticle(
            from: 0,
            to: pi + rng.nextDouble() * pi,
            child: ScalingParticle(
              to: 0,
              child: AcceleratedParticle(
                speed: Vector2(cos(angle) * speed, sin(angle) * speed),
                acceleration: Vector2(0, 60),
                child: CircleParticle(
                  radius: 2.5 + rng.nextDouble() * 3.5,
                  paint: Paint()
                    ..color = Color.lerp(
                            baseColor, Colors.white, rng.nextDouble() * 0.6)!
                        .withValues(alpha: 0.9),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// rowRemover: Yukarı kaldırma — yukarı uçuşan parçacıklar
  static ParticleSystemComponent createRowRemoverParticles(
    Vector2 globalPos,
    Vector2 boxSize,
  ) {
    final rng = Random();
    final center = globalPos + Vector2(boxSize.x / 2, boxSize.y / 2);
    const softGreen = Color(0xFF7BED9F);
    const mint = Color(0xFF55EFC4);

    return ParticleSystemComponent(
      position: center,
      particle: Particle.generate(
        count: 28,
        lifespan: 1.0,
        generator: (i) {
          final horizontalSpread = (rng.nextDouble() - 0.5) * 200;
          final upwardSpeed = -(150.0 + rng.nextDouble() * 150);
          final baseColor = Color.lerp(softGreen, mint, rng.nextDouble())!;

          return ScalingParticle(
            to: 0,
            child: AcceleratedParticle(
              speed: Vector2(horizontalSpread, upwardSpeed),
              acceleration: Vector2(0, -30),
              child: CircleParticle(
                radius: 3.0 + rng.nextDouble() * 3.0,
                paint: Paint()
                  ..color = Color.lerp(
                          baseColor, Colors.white, rng.nextDouble() * 0.4)!
                      .withValues(alpha: 0.9),
              ),
            ),
          );
        },
      ),
    );
  }

  /// rowAdder: Aşağı ağırlık — hızlı düşüş, ağır his
  static ParticleSystemComponent createRowAdderParticles(
    Vector2 globalPos,
    Vector2 boxSize,
  ) {
    final rng = Random();
    final center = globalPos + Vector2(boxSize.x / 2, boxSize.y / 2);
    const darkRed = Color(0xFFFF4757);
    const lightRed = Color(0xFFFF6B81);

    return ParticleSystemComponent(
      position: center,
      particle: Particle.generate(
        count: 24,
        lifespan: 0.8,
        generator: (i) {
          final horizontalSpread = (rng.nextDouble() - 0.5) * 120;
          final downwardSpeed = 150.0 + rng.nextDouble() * 200;
          final baseColor = Color.lerp(darkRed, lightRed, rng.nextDouble())!;

          return ScalingParticle(
            to: 0,
            child: AcceleratedParticle(
              speed: Vector2(horizontalSpread, downwardSpeed),
              acceleration: Vector2(0, 500),
              child: CircleParticle(
                radius: 3.0 + rng.nextDouble() * 3.5,
                paint: Paint()
                  ..color = Color.lerp(
                          baseColor, Colors.white, rng.nextDouble() * 0.25)!
                      .withValues(alpha: 0.95),
              ),
            ),
          );
        },
      ),
    );
  }

  /// SpecialType'a göre doğru parçacık efektini seçer
  static ParticleSystemComponent createSpecialParticles(
    SpecialType type,
    Vector2 globalPos,
    Vector2 boxSize,
  ) {
    switch (type) {
      case SpecialType.columnBomb:
        return createColumnBombParticles(globalPos, boxSize);
      case SpecialType.rowBomb:
        return createRowBombParticles(globalPos, boxSize);
      case SpecialType.timeFreezer:
        return createTimeFreezerParticles(globalPos, boxSize);
      case SpecialType.rowRemover:
        return createRowRemoverParticles(globalPos, boxSize);
      case SpecialType.rowAdder:
        return createRowAdderParticles(globalPos, boxSize);
    }
  }

  /// Yerçekimi düşme
  void animateFallTo(Vector2 target, {VoidCallback? onComplete}) {
    add(
      MoveToEffect(
        target,
        EffectController(
          duration: GameConfig.gravityAnimationDuration,
          curve: Curves.bounceOut,
        ),
        onComplete: onComplete,
      ),
    );
  }

  /// Push-up animasyonu
  void animatePushUp(Vector2 target, {VoidCallback? onComplete}) {
    add(
      MoveToEffect(
        target,
        EffectController(
          duration: GameConfig.pushUpAnimationDuration,
          curve: Curves.easeOutBack,
        ),
        onComplete: onComplete,
      ),
    );
  }

  /// Seçim — hafif yükselme + glow
  void animateSelect() {
    _isGlowing = true;
    add(
      MoveByEffect(
        Vector2(0, -10),
        EffectController(duration: 0.15, curve: Curves.easeOutCubic),
      ),
    );
    add(
      ScaleEffect.to(
        Vector2.all(1.08),
        EffectController(duration: 0.15, curve: Curves.easeOutCubic),
      ),
    );
  }

  /// Seçim iptali
  void animateDeselect() {
    _isGlowing = false;
    add(
      MoveByEffect(
        Vector2(0, 10),
        EffectController(duration: 0.15, curve: Curves.easeOutCubic),
      ),
    );
    add(
      ScaleEffect.to(
        Vector2.all(1.0),
        EffectController(duration: 0.15, curve: Curves.easeOutCubic),
      ),
    );
  }
}
