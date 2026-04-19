import 'dart:math';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import '../models/enums.dart';
import '../models/game_box.dart';
import '../services/audio_service.dart';
import 'config/game_config.dart';
import 'components/box_component.dart';
import 'components/column_component.dart';
import 'components/time_bar_component.dart';
import 'components/score_display.dart';
import 'components/combo_display.dart';

class TripopGame extends FlameGame {
  final int columnCount;
  final int colorCount;
  final Random _random = Random();

  late final List<BoxColor> _activeColors;

  /// Flutter'dan gelen safe area top değeri (pause butonu ile sütun çakışmasını önler)
  double safeAreaTop = 47.0;

  TripopGame({this.columnCount = 3, this.colorCount = 3});

  // Oyun durumu
  int score = 0;
  int highScore = 0;
  int totalRowsAdded = 0;
  int? selectedColumnIndex;
  int chainCount = 0;
  int _consecutiveMatchStreak = 0;
  bool _isPlayerMove = false;
  bool isGameOver = false;
  bool isPaused = false;
  bool isAnimating = false;

  // Input queue — animasyon sırasında yapılan tap'ı sakla
  int? _queuedColumnTap;

  // Basılı tutma hızlandırma
  bool _isHolding = false;
  static const double _holdSpeedMultiplier = 4.0;

  // Özel kutu — time freeze
  bool _isTimeFrozen = false;
  double _timeFreezeRemaining = 0.0;

  // Özel kutu — deferred row add (rowAdder efekti)
  bool _pendingRowAdd = false;

  // Bileşenler
  late List<ColumnComponent> columns;
  late TimeBarComponent timeBar;
  late ScoreDisplay scoreDisplay;
  late ComboDisplay comboDisplay;

  // Servisler
  AudioService? audioService;

  // Time bar
  double _timeBarElapsed = 0.0;
  double get _currentTimeBarDuration =>
      GameConfig.getTimeBarDuration(totalRowsAdded);

  // Callbacks
  VoidCallback? onGameOver;
  Function(int score)? onScoreChanged;

  @override
  Color backgroundColor() => const Color(0xFF0f0f23);

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    _activeColors = BoxColor.values.take(colorCount).toList();

    // --- Layout hesaplama ---
    const barHeight = TimeBarComponent.barHeight;
    const bottomPadding = 20.0;
    const timeBarBottomGap = 10.0;

    final topPadding = safeAreaTop + 10;
    final timeBarY = size.y - bottomPadding - barHeight;

    // Toplam oyun alanı: header (1 satır) + sütunlar (16 satır)
    final totalPlayArea = timeBarY - topPadding - timeBarBottomGap;
    final headerHeight = totalPlayArea / (GameConfig.maxColumnHeight + 1);
    final columnsTopY = topPadding + headerHeight;
    final columnHeight = totalPlayArea - headerHeight;

    // Score display — header alanında
    scoreDisplay = ScoreDisplay()
      ..position = Vector2(20, topPadding)
      ..size = Vector2(size.x - 80, 30);
    add(scoreDisplay);

    // Time bar — ekranın altında
    timeBar = TimeBarComponent()
      ..position = Vector2(0, timeBarY)
      ..size = Vector2(size.x, barHeight);
    add(timeBar);

    // Responsive box height — sütunu tam dolduracak şekilde hesapla
    final boxHeight = (columnHeight / GameConfig.maxColumnHeight) - BoxComponent.boxGap;

    // Combo display — sütunların üst yarısında, en üstte renderlanır
    comboDisplay = ComboDisplay()
      ..position = Vector2(size.x / 2, columnsTopY + columnHeight * 0.3)
      ..size = Vector2(200, 60)
      ..priority = 100;
    add(comboDisplay);

    columns = [];
    const sidePadding = 6.0;
    final columnWidth = (size.x - sidePadding * 2 -
            ColumnComponent.columnSpacing * (columnCount - 1)) /
        columnCount;

    for (int i = 0; i < columnCount; i++) {
      final col = ColumnComponent(columnIndex: i)
        ..position = Vector2(
          sidePadding +
              i * (columnWidth + ColumnComponent.columnSpacing),
          columnsTopY,
        )
        ..initSize(columnWidth, columnHeight, boxHeight);
      columns.add(col);
      add(col);
    }

    _placeInitialBoxes();
  }

  void _placeInitialBoxes() {
    for (int row = 0; row < GameConfig.initialRows; row++) {
      _addRowWithoutMatches();
    }
  }

  void _addRowWithoutMatches() {
    final rowColors = <BoxColor>[];

    for (int col = 0; col < columnCount; col++) {
      BoxColor color;
      int attempts = 0;
      do {
        color = _activeColors[_random.nextInt(_activeColors.length)];
        attempts++;
      } while (_wouldCreateMatch(col, color) && attempts < 20);
      rowColors.add(color);
    }

    for (int col = 0; col < columnCount; col++) {
      final box = GameBox(
        color: rowColors[col],
        columnIndex: col,
        rowIndex: columns[col].boxCount,
      );
      columns[col].addBox(box);
    }
  }

  bool _wouldCreateMatch(int colIndex, BoxColor color) {
    final column = columns[colIndex];
    if (column.boxCount < GameConfig.matchRequired - 1) return false;

    int consecutive = 0;
    for (int i = column.boxCount - 1; i >= 0; i--) {
      if (column.boxes[i].color == color) {
        consecutive++;
        if (consecutive >= GameConfig.matchRequired - 1) return true;
      } else {
        break;
      }
    }
    return false;
  }

  SpecialType? _rollSpecialType() {
    if (totalRowsAdded < GameConfig.specialMinRowsAdded) return null;
    if (_random.nextDouble() >= GameConfig.specialSpawnChance) return null;

    final roll = _random.nextDouble();
    double cumulative = 0.0;
    for (final entry in GameConfig.specialWeights.entries) {
      cumulative += entry.value;
      if (roll < cumulative) return entry.key;
    }
    return null;
  }

  void setHolding(bool value) {
    _isHolding = value;
  }

  void onColumnTapped(int columnIndex) {
    if (isGameOver || isPaused) return;

    if (isAnimating) {
      // Animasyon sırasında tap'ı kuyruğa al
      _queuedColumnTap = columnIndex;
      return;
    }

    _processColumnTap(columnIndex);
  }

  void _processColumnTap(int columnIndex) {
    if (selectedColumnIndex == null) {
      if (columns[columnIndex].isEmpty) return;

      selectedColumnIndex = columnIndex;
      columns[columnIndex].isSelected = true;
      columns[columnIndex].topBoxComponent?.animateSelect();
      audioService?.playTap();
    } else if (selectedColumnIndex == columnIndex) {
      columns[columnIndex].topBoxComponent?.animateDeselect();
      columns[columnIndex].isSelected = false;
      selectedColumnIndex = null;
      audioService?.playDeselect();
    } else {
      _moveBox(selectedColumnIndex!, columnIndex);
    }
  }

  void _moveBox(int fromCol, int toCol) {
    final source = columns[fromCol];
    final target = columns[toCol];

    if (target.isFull) {
      target.shake();
      return;
    }

    isAnimating = true;
    audioService?.playDrop();

    source.isSelected = false;
    selectedColumnIndex = null;

    final removed = source.removeTopBox();
    if (removed == null) {
      isAnimating = false;
      return;
    }

    final (box, comp) = removed;

    final targetPos = target.boxPositionAt(target.boxCount);
    final globalFrom = source.absolutePosition + comp.position;
    final globalTo = target.absolutePosition + targetPos;

    comp.position = globalFrom;
    add(comp);

    comp.animateMoveTo(globalTo, onComplete: () {
      remove(comp);
      target.addBox(box);
      isAnimating = false;

      chainCount = 0;
      _isPlayerMove = true;
      _checkMatches();
    });
  }

  void _checkMatches() {
    final allMatches = <int, Set<int>>{};

    for (int col = 0; col < columnCount; col++) {
      final column = columns[col];
      if (column.boxCount < GameConfig.matchRequired) continue;

      int start = 0;
      while (start < column.boxCount) {
        int end = start;
        final color = column.boxes[start].color;

        while (end + 1 < column.boxCount &&
            column.boxes[end + 1].color == color) {
          end++;
        }

        final matchLen = end - start + 1;
        if (matchLen >= GameConfig.matchRequired) {
          allMatches.putIfAbsent(col, () => {});
          for (int i = start; i <= end; i++) {
            allMatches[col]!.add(i);
          }
        }

        start = end + 1;
      }
    }

    if (allMatches.isEmpty) {
      // Ardışık hamle combo sistemi
      if (_isPlayerMove) {
        if (chainCount > 0) {
          // Bu hamle eşleşme üretti — streak artır
          _consecutiveMatchStreak++;
          if (_consecutiveMatchStreak >= 2) {
            final bonusPoints =
                GameConfig.baseMatchScore * (_consecutiveMatchStreak - 1);
            score += bonusPoints;
            scoreDisplay.score = score;
            scoreDisplay.animateScoreBump();
            onScoreChanged?.call(score);
            comboDisplay.showCombo(_consecutiveMatchStreak,
                bonusPoints: bonusPoints);
            audioService?.playCombo(_consecutiveMatchStreak);
          }
        } else {
          // Bu hamle eşleşme üretmedi — streak sıfırla
          _consecutiveMatchStreak = 0;
        }
        _isPlayerMove = false;
      }

      // All Clear kontrolü — tüm sütunlar boşsa bonus
      final allEmpty = columns.every((col) => col.isEmpty);
      if (allEmpty) {
        score += GameConfig.allClearBonus;
        scoreDisplay.score = score;
        scoreDisplay.animateScoreBump();
        onScoreChanged?.call(score);
        comboDisplay.showAllClear();
        audioService?.playCombo(5);
      }

      chainCount = 0;
      return;
    }

    chainCount++;
    isAnimating = true;

    // Skor
    int totalMatchScore = 0;
    for (final entry in allMatches.entries) {
      final matchSize = entry.value.length;
      final baseScore = GameConfig.baseMatchScore +
          GameConfig.extraBoxBonus *
              max(0, matchSize - GameConfig.matchRequired);
      totalMatchScore += baseScore as int;
    }
    totalMatchScore *= max(1, chainCount);

    score += totalMatchScore;
    scoreDisplay.score = score;
    scoreDisplay.animateScoreBump();
    onScoreChanged?.call(score);

    audioService?.playPop();

    // Patlatma animasyonu + parçacık efekti
    int pendingAnimations = 0;
    final toRemove = <int, Set<int>>{};

    for (final entry in allMatches.entries) {
      toRemove[entry.key] = entry.value;
    }

    for (final entry in toRemove.entries) {
      final col = entry.key;
      final indices = entry.value;

      for (final idx in indices) {
        if (idx < columns[col].boxComponents.length) {
          pendingAnimations++;
          final boxComp = columns[col].boxComponents[idx];
          final boxColor = columns[col].boxes[idx].color.color;

          // Parçacık efekti
          final globalPos =
              columns[col].absolutePosition + boxComp.position;
          final specialType = columns[col].boxes[idx].specialType;
          if (specialType != null) {
            add(BoxComponent.createSpecialParticles(specialType, globalPos, boxComp.size));
          } else {
            add(BoxComponent.createPopParticles(globalPos, boxColor, boxComp.size));
          }

          boxComp.animatePop(onComplete: () {
            pendingAnimations--;
            if (pendingAnimations == 0) {
              _removeMatchedBoxes(toRemove);
            }
          });
        }
      }
    }
  }

  void _removeMatchedBoxes(Map<int, Set<int>> matches) {
    // Silmeden ÖNCE eşlesenlerdeki özel kutuları topla
    final triggeredSpecials = <({SpecialType type, int col, int row})>[];
    for (final entry in matches.entries) {
      final colIdx = entry.key;
      for (final rowIdx in entry.value) {
        if (rowIdx < columns[colIdx].boxes.length) {
          final box = columns[colIdx].boxes[rowIdx];
          if (box.specialType != null) {
            triggeredSpecials.add((type: box.specialType!, col: colIdx, row: rowIdx));
          }
        }
      }
    }

    // Eşleşen kutuları sil
    for (final entry in matches.entries) {
      final removed = columns[entry.key].removeBoxesAt(entry.value);
      for (final (_, comp) in removed) {
        if (comp.isMounted) comp.removeFromParent();
      }
    }

    // Özel efektler varsa tetikle, sonra gravity
    if (triggeredSpecials.isNotEmpty) {
      _triggerSpecialEffects(triggeredSpecials, onComplete: () {
        _doPostRemovalGravity();
      });
      return;
    }

    _doPostRemovalGravity();
  }

  void _doPostRemovalGravity() {
    int pendingGravity = 0;
    for (int col = 0; col < columnCount; col++) {
      if (columns[col].boxCount > 0) {
        pendingGravity++;
        columns[col].repositionBoxes(onComplete: () {
          pendingGravity--;
          if (pendingGravity == 0) {
            _checkMatches();
            if (chainCount == 0) {
              isAnimating = false;
            }
          }
        });
      }
    }

    if (pendingGravity == 0) {
      _checkMatches();
      if (chainCount == 0) {
        isAnimating = false;
      }
    }
  }

  void _triggerSpecialEffects(
    List<({SpecialType type, int col, int row})> specials,
    {VoidCallback? onComplete}
  ) {
    final specialRemovals = <int, Set<int>>{};

    for (final s in specials) {
      switch (s.type) {
        case SpecialType.columnBomb:
          _applyColumnBomb(s.col, specialRemovals);
        case SpecialType.rowBomb:
          _applyRowBomb(s.row, specialRemovals);
        case SpecialType.timeFreezer:
          _applyTimeFreezer();
        case SpecialType.rowRemover:
          _applyRowRemover(specialRemovals);
        case SpecialType.rowAdder:
          _pendingRowAdd = true;
      }

      if (s.type != SpecialType.rowAdder) {
        score += GameConfig.specialEffectScore;
        scoreDisplay.score = score;
        scoreDisplay.animateScoreBump();
        onScoreChanged?.call(score);
      }
    }

    // rowAdder negatif efekt — woosh sesi çal, diğerleri special sesi
    final hasNonRowAdder = specials.any((s) => s.type != SpecialType.rowAdder);
    final hasRowAdder = specials.any((s) => s.type == SpecialType.rowAdder);
    if (hasNonRowAdder) audioService?.playSpecial();
    if (hasRowAdder) audioService?.playRowAdd();

    if (specialRemovals.isNotEmpty) {
      _animateSpecialRemovals(specialRemovals, onComplete: onComplete, triggerType: specials.first.type);
    } else {
      onComplete?.call();
    }
  }

  void _applyColumnBomb(int colIndex, Map<int, Set<int>> removals) {
    final column = columns[colIndex];
    if (column.isEmpty) return;
    removals[colIndex] = Set<int>.from(List.generate(column.boxCount, (i) => i));
  }

  void _applyRowBomb(int rowIndex, Map<int, Set<int>> removals) {
    for (int col = 0; col < columnCount; col++) {
      if (columns[col].isEmpty) continue;
      final clampedRow = rowIndex.clamp(0, columns[col].boxCount - 1);
      removals.putIfAbsent(col, () => {});
      removals[col]!.add(clampedRow);
    }
  }

  void _applyTimeFreezer() {
    _isTimeFrozen = true;
    _timeFreezeRemaining = GameConfig.timeFreezerDuration;
    _timeBarElapsed = 0.0;
    timeBar.progress = 0.0;
    timeBar.setFrozen(true);
  }

  void _applyRowRemover(Map<int, Set<int>> removals) {
    for (int col = 0; col < columnCount; col++) {
      if (columns[col].boxCount > 0) {
        removals.putIfAbsent(col, () => {});
        removals[col]!.add(0);
      }
    }
  }

  void _animateSpecialRemovals(
    Map<int, Set<int>> removals,
    {VoidCallback? onComplete, SpecialType? triggerType}
  ) {
    int pendingAnimations = 0;

    // Silmeden ÖNCE zincirleme özel kutuları topla
    final chainedSpecials = <({SpecialType type, int col, int row})>[];
    for (final entry in removals.entries) {
      final col = entry.key;
      for (final idx in entry.value) {
        if (idx < columns[col].boxes.length) {
          final box = columns[col].boxes[idx];
          if (box.specialType != null) {
            chainedSpecials.add((type: box.specialType!, col: col, row: idx));
          }
        }
      }
    }

    for (final entry in removals.entries) {
      final col = entry.key;
      final indices = entry.value;
      for (final idx in indices) {
        if (idx < columns[col].boxComponents.length) {
          pendingAnimations++;
          final boxComp = columns[col].boxComponents[idx];
          final boxColor = columns[col].boxes[idx].color.color;

          final globalPos = columns[col].absolutePosition + boxComp.position;
          final boxSpecial = columns[col].boxes[idx].specialType;
          final effectType = boxSpecial ?? triggerType;
          if (effectType != null) {
            add(BoxComponent.createSpecialParticles(effectType, globalPos, boxComp.size));
          } else {
            add(BoxComponent.createPopParticles(globalPos, boxColor, boxComp.size));
          }

          boxComp.animatePop(onComplete: () {
            pendingAnimations--;
            if (pendingAnimations == 0) {
              // Kutuları sil
              for (final e in removals.entries) {
                final removed = columns[e.key].removeBoxesAt(e.value);
                for (final (_, comp) in removed) {
                  if (comp.isMounted) comp.removeFromParent();
                }
              }
              // Zincirleme özel efektler varsa tetikle
              if (chainedSpecials.isNotEmpty) {
                _triggerSpecialEffects(chainedSpecials, onComplete: onComplete);
              } else {
                onComplete?.call();
              }
            }
          });
        }
      }
    }

    if (pendingAnimations == 0) {
      // Kutuları sil (hiç animasyon yoksa)
      for (final e in removals.entries) {
        final removed = columns[e.key].removeBoxesAt(e.value);
        for (final (_, comp) in removed) {
          if (comp.isMounted) comp.removeFromParent();
        }
      }
      if (chainedSpecials.isNotEmpty) {
        _triggerSpecialEffects(chainedSpecials, onComplete: onComplete);
      } else {
        onComplete?.call();
      }
    }
  }

  void _addNewRow() {
    for (int col = 0; col < columnCount; col++) {
      if (columns[col].isFull) {
        _triggerGameOver();
        return;
      }
    }

    totalRowsAdded++;
    isAnimating = true;
    audioService?.playRowAdd();

    for (int col = 0; col < columnCount; col++) {
      for (int i = 0; i < columns[col].boxes.length; i++) {
        columns[col].boxes[i].rowIndex = i + 1;
      }

      final color = _activeColors[_random.nextInt(_activeColors.length)];
      final box = GameBox(
        color: color,
        specialType: _rollSpecialType(),
        columnIndex: col,
        rowIndex: 0,
      );

      columns[col].boxes.insert(0, box);
      final comp = BoxComponent(gameBox: box, width: columns[col].boxWidth, height: columns[col].boxHeight);
      comp.position = columns[col].boxPositionAt(-1);
      columns[col].boxComponents.insert(0, comp);
      columns[col].add(comp);
    }

    int pendingPushUp = 0;
    for (int col = 0; col < columnCount; col++) {
      pendingPushUp++;
      columns[col].pushUpBoxes(onComplete: () {
        pendingPushUp--;
        if (pendingPushUp == 0) {
          isAnimating = false;
          _isPlayerMove = false;
          chainCount = 0;
          _checkMatches();

          for (int c = 0; c < columnCount; c++) {
            if (columns[c].boxCount > GameConfig.maxColumnHeight) {
              _triggerGameOver();
              return;
            }
          }
        }
      });
    }
  }

  void _triggerGameOver() {
    isGameOver = true;
    audioService?.playGameOver();

    if (score > highScore) {
      highScore = score;
    }

    onGameOver?.call();
    overlays.add('gameOver');
  }

  @override
  void update(double dt) {
    super.update(dt);

    if (isGameOver || isPaused) return;

    // Input queue — animasyon bitince sıradaki tap'ı işle
    if (!isAnimating && _queuedColumnTap != null) {
      final queued = _queuedColumnTap!;
      _queuedColumnTap = null;
      _processColumnTap(queued);
    }

    // Time freeze kontrolü
    if (_isTimeFrozen) {
      _timeFreezeRemaining -= dt;
      if (_timeFreezeRemaining <= 0) {
        _isTimeFrozen = false;
        _timeFreezeRemaining = 0;
        timeBar.setFrozen(false);
      }
    } else {
      // Time bar — basılı tutma hızlandırma
      final speedMultiplier = _isHolding ? _holdSpeedMultiplier : 1.0;
      _timeBarElapsed += dt * speedMultiplier;
      timeBar.progress = _timeBarElapsed / _currentTimeBarDuration;

      if (_timeBarElapsed >= _currentTimeBarDuration) {
        _timeBarElapsed = 0.0;
        timeBar.progress = 0.0;
        if (!isAnimating) {
          _addNewRow();
        }
      }
    }

    // Deferred rowAdder efekti
    if (_pendingRowAdd && !isAnimating) {
      _pendingRowAdd = false;
      _addNewRow();
    }
  }

  void reset() {
    for (final col in columns) {
      for (final comp in col.boxComponents) {
        comp.removeFromParent();
      }
      col.boxes.clear();
      col.boxComponents.clear();
      col.isSelected = false;
      col.isWarning = false;
    }

    score = 0;
    totalRowsAdded = 0;
    selectedColumnIndex = null;
    chainCount = 0;
    _consecutiveMatchStreak = 0;
    _isPlayerMove = false;
    isGameOver = false;
    isPaused = false;
    isAnimating = false;
    _timeBarElapsed = 0.0;
    _queuedColumnTap = null;
    _isHolding = false;
    _isTimeFrozen = false;
    _timeFreezeRemaining = 0.0;
    _pendingRowAdd = false;

    scoreDisplay.score = 0;
    scoreDisplay.highScore = highScore;
    timeBar.progress = 0.0;
    timeBar.setFrozen(false);
    comboDisplay.hide();

    overlays.remove('gameOver');
    overlays.remove('pause');

    _placeInitialBoxes();
  }

  void pause() {
    isPaused = true;
    overlays.add('pause');
  }

  void resume() {
    isPaused = false;
    overlays.remove('pause');
  }
}
