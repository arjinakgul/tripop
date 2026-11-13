import 'dart:math';
import '../../models/enums.dart';
import '../../models/game_box.dart';
import '../../services/audio_service.dart';
import '../components/box_component.dart';
import '../components/column_component.dart';
import '../config/game_config.dart';

/// Kutu/satır spawn mantığı. TripopGame'e callback'lerle bağlanır.
class Spawner {
  Spawner({
    required this.columns,
    required this.activeColors,
    required this.random,
    required this.getTotalRowsAdded,
    required this.incrementTotalRowsAdded,
    required this.setIsAnimating,
    required this.resetChain,
    required this.checkMatches,
    required this.triggerGameOver,
    required this.audioServiceGetter,
    required this.isFirstGame,
  });

  final List<ColumnComponent> columns;
  final List<BoxColor> activeColors;
  final Random random;

  final int Function() getTotalRowsAdded;
  final void Function() incrementTotalRowsAdded;
  final void Function(bool) setIsAnimating;
  final void Function() resetChain;
  final void Function() checkMatches;
  final void Function() triggerGameOver;
  final AudioService? Function() audioServiceGetter;
  final bool Function() isFirstGame;

  int get _columnCount => columns.length;

  /// Başlangıç satırlarını yerleştirir (anında, animasyon yok, eşleşme yok).
  /// İlk oyunda garantili tek-hamle-match tutorial layout'u kurar.
  void placeInitialBoxes() {
    if (isFirstGame() && _canPlaceTutorialLayout()) {
      _placeTutorialLayout();
      return;
    }
    for (int row = 0; row < GameConfig.initialRows; row++) {
      _addRowWithoutMatches();
    }
  }

  /// Tutorial layout en az 3 sütun ve 3 renk gerektirir. Aksi halde
  /// güvenli rastgele placement'a düşer.
  bool _canPlaceTutorialLayout() =>
      _columnCount >= 3 && activeColors.length >= 3;

  /// Garantili-match tutorial layout'u:
  ///   Sütun 0: [A, C, A]  (alt -> üst, top = A)
  ///   Sütun 1: [A, A]     (alt -> üst, top = A)
  ///   Sütun 2: [B, C, B]  (alt -> üst, top = B)
  /// Oyuncu sütun 0'ın üstündeki A'yı sütun 1'e taşırsa
  /// sütun 1 = [A, A, A] -> 3 ardışık -> match.
  /// 4+ sütunlu varyantta kalan sütunlar nötr (tek kutu) bırakılır.
  void _placeTutorialLayout() {
    final a = activeColors[0];
    final b = activeColors[1];
    final c = activeColors[2];

    final layout = <List<BoxColor>>[
      [a, c, a],
      [a, a],
      [b, c, b],
    ];

    for (int col = 0; col < _columnCount; col++) {
      final colColors = col < layout.length
          ? layout[col]
          : <BoxColor>[activeColors[col % activeColors.length]];
      for (final color in colColors) {
        final box = GameBox(
          color: color,
          columnIndex: col,
          rowIndex: columns[col].boxCount,
        );
        columns[col].addBox(box);
      }
    }
  }

  void _addRowWithoutMatches() {
    final rowColors = <BoxColor>[];

    for (int col = 0; col < _columnCount; col++) {
      BoxColor color;
      int attempts = 0;
      do {
        color = activeColors[random.nextInt(activeColors.length)];
        attempts++;
      } while (_wouldCreateMatch(col, color) && attempts < 20);
      rowColors.add(color);
    }

    for (int col = 0; col < _columnCount; col++) {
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

  /// Spawn-time özel kutu rolü.
  SpecialType? rollSpecialType() {
    if (getTotalRowsAdded() < GameConfig.specialMinRowsAdded) return null;
    if (random.nextDouble() >= GameConfig.specialSpawnChance) return null;

    final roll = random.nextDouble();
    double cumulative = 0.0;
    for (final entry in GameConfig.specialWeights.entries) {
      cumulative += entry.value;
      if (roll < cumulative) return entry.key;
    }
    return null;
  }

  /// Yeni satır ekler. Tüm sütunlar yukarı itilir, yeni kutular en alta yerleşir.
  /// Animasyon bittiğinde checkMatches çağrılır; isPlayerMove false olarak işaretlenir
  /// (caller TripopGame _isPlayerMove flag'ini false set etmeli — bu metod
  /// resetChain ile chain state'i sıfırlar).
  void addNewRow() {
    for (int col = 0; col < _columnCount; col++) {
      if (columns[col].isFull) {
        triggerGameOver();
        return;
      }
    }

    incrementTotalRowsAdded();
    setIsAnimating(true);
    audioServiceGetter()?.playRowAdd();

    for (int col = 0; col < _columnCount; col++) {
      for (int i = 0; i < columns[col].boxes.length; i++) {
        columns[col].boxes[i].rowIndex = i + 1;
      }

      final color = activeColors[random.nextInt(activeColors.length)];
      final box = GameBox(
        color: color,
        specialType: rollSpecialType(),
        columnIndex: col,
        rowIndex: 0,
      );

      columns[col].boxes.insert(0, box);
      final comp = BoxComponent(
        gameBox: box,
        width: columns[col].boxWidth,
        height: columns[col].boxHeight,
      );
      comp.position = columns[col].boxPositionAt(-1);
      columns[col].boxComponents.insert(0, comp);
      columns[col].add(comp);
    }

    int pendingPushUp = 0;
    for (int col = 0; col < _columnCount; col++) {
      pendingPushUp++;
      columns[col].pushUpBoxes(onComplete: () {
        pendingPushUp--;
        if (pendingPushUp == 0) {
          _onPushUpDone();
        }
      });
    }
  }

  void _onPushUpDone() {
    setIsAnimating(false);
    resetChain();
    checkMatches();

    for (int c = 0; c < _columnCount; c++) {
      if (columns[c].boxCount > GameConfig.maxColumnHeight) {
        triggerGameOver();
        return;
      }
    }
  }
}

