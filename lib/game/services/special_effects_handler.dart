import 'package:flame/components.dart';
import 'package:flutter/foundation.dart';
import '../../models/enums.dart';
import '../../services/audio_service.dart';
import '../components/box_component.dart';
import '../components/column_component.dart';
import '../config/game_config.dart';

typedef SpecialTrigger = ({SpecialType type, int col, int row});

/// Özel kutu efektleri ve zincirleme orchestrasyonu.
/// TripopGame'e callback'lerle bağlanır.
class SpecialEffectsHandler {
  SpecialEffectsHandler({
    required this.columns,
    required this.addParticle,
    required this.audioServiceGetter,
    required this.addScore,
    required this.activateTimeFreeze,
    required this.requestRowAdd,
  });

  final List<ColumnComponent> columns;
  final void Function(Component particle) addParticle;
  final AudioService? Function() audioServiceGetter;
  final void Function(int delta) addScore;
  final void Function() activateTimeFreeze;
  final void Function() requestRowAdd;

  int get _columnCount => columns.length;

  /// Eşleşen kutular silindikten sonra tetiklenen özel kutu zincirini işler.
  /// Tüm zincir bittiğinde [onComplete] çağrılır.
  void triggerSpecialEffects(
    List<SpecialTrigger> specials, {
    VoidCallback? onComplete,
  }) {
    final specialRemovals = <int, Set<int>>{};

    for (final s in specials) {
      switch (s.type) {
        case SpecialType.columnBomb:
          _applyColumnBomb(s.col, specialRemovals);
        case SpecialType.rowBomb:
          _applyRowBomb(s.row, specialRemovals);
        case SpecialType.timeFreezer:
          activateTimeFreeze();
        case SpecialType.rowRemover:
          _applyRowRemover(s.col, specialRemovals);
        case SpecialType.rowAdder:
          requestRowAdd();
      }

      if (s.type != SpecialType.rowAdder) {
        addScore(GameConfig.specialEffectScore);
      }
    }

    final hasNonRowAdder =
        specials.any((s) => s.type != SpecialType.rowAdder);
    final hasRowAdder = specials.any((s) => s.type == SpecialType.rowAdder);
    if (hasNonRowAdder) audioServiceGetter()?.playSpecial();
    if (hasRowAdder) audioServiceGetter()?.playRowAdd();

    if (specialRemovals.isNotEmpty) {
      _animateSpecialRemovals(
        specialRemovals,
        onComplete: onComplete,
        triggerType: specials.first.type,
      );
    } else {
      onComplete?.call();
    }
  }

  void _applyColumnBomb(int colIndex, Map<int, Set<int>> removals) {
    final column = columns[colIndex];
    if (column.isEmpty) return;
    removals[colIndex] =
        Set<int>.from(List.generate(column.boxCount, (i) => i));
  }

  void _applyRowBomb(int rowIndex, Map<int, Set<int>> removals) {
    for (int col = 0; col < _columnCount; col++) {
      if (columns[col].isEmpty) continue;
      final clampedRow = rowIndex.clamp(0, columns[col].boxCount - 1);
      removals.putIfAbsent(col, () => {});
      removals[col]!.add(clampedRow);
    }
  }

  void _applyRowRemover(int triggerCol, Map<int, Set<int>> removals) {
    // rowRemover'ın olduğu sütun match silmesi tarafından zaten etkilendi —
    // aynı sütunda ekstra silme "altındaki brick de gitti" hissi yaratır.
    for (int col = 0; col < _columnCount; col++) {
      if (col == triggerCol) continue;
      if (columns[col].boxCount > 0) {
        removals.putIfAbsent(col, () => {});
        removals[col]!.add(0);
      }
    }
  }

  void _animateSpecialRemovals(
    Map<int, Set<int>> removals, {
    VoidCallback? onComplete,
    SpecialType? triggerType,
  }) {
    int pendingAnimations = 0;

    final chainedSpecials = <SpecialTrigger>[];
    for (final entry in removals.entries) {
      final col = entry.key;
      for (final idx in entry.value) {
        if (idx < columns[col].boxes.length) {
          final box = columns[col].boxes[idx];
          if (box.specialType != null) {
            chainedSpecials
                .add((type: box.specialType!, col: col, row: idx));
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

          final globalPos =
              columns[col].absolutePosition + boxComp.position;
          final boxSpecial = columns[col].boxes[idx].specialType;
          final effectType = boxSpecial ?? triggerType;
          if (effectType != null) {
            addParticle(BoxComponent.createSpecialParticles(
                effectType, globalPos, boxComp.size));
          } else {
            addParticle(BoxComponent.createPopParticles(
                globalPos, boxColor, boxComp.size));
          }

          boxComp.animatePop(onComplete: () {
            pendingAnimations--;
            if (pendingAnimations == 0) {
              _commitRemovals(removals);
              if (chainedSpecials.isNotEmpty) {
                triggerSpecialEffects(chainedSpecials, onComplete: onComplete);
              } else {
                onComplete?.call();
              }
            }
          });
        }
      }
    }

    if (pendingAnimations == 0) {
      _commitRemovals(removals);
      if (chainedSpecials.isNotEmpty) {
        triggerSpecialEffects(chainedSpecials, onComplete: onComplete);
      } else {
        onComplete?.call();
      }
    }
  }

  void _commitRemovals(Map<int, Set<int>> removals) {
    for (final e in removals.entries) {
      final removed = columns[e.key].removeBoxesAt(e.value);
      for (final (_, comp) in removed) {
        if (comp.isMounted) comp.removeFromParent();
      }
    }
  }
}
