import 'enums.dart';

class GameBox {
  final BoxColor color;
  final SpecialType? specialType;
  int columnIndex;
  int rowIndex;

  GameBox({
    required this.color,
    this.specialType,
    required this.columnIndex,
    required this.rowIndex,
  });

  GameBox copyWith({
    BoxColor? color,
    SpecialType? specialType,
    int? columnIndex,
    int? rowIndex,
  }) {
    return GameBox(
      color: color ?? this.color,
      specialType: specialType ?? this.specialType,
      columnIndex: columnIndex ?? this.columnIndex,
      rowIndex: rowIndex ?? this.rowIndex,
    );
  }
}
