import '../components/column_component.dart';
import '../config/game_config.dart';

/// Sütun listesinden eşleşen kutu indekslerini hesaplar.
/// Saf okuma — hiçbir state mutate etmez.
class MatchResolver {
  const MatchResolver();

  /// Her sütundaki ardışık aynı renk dizilerini bulup
  /// `{columnIndex: {rowIndex,...}}` haritası döner.
  static Map<int, Set<int>> findMatches(List<ColumnComponent> columns) {
    final allMatches = <int, Set<int>>{};

    for (int col = 0; col < columns.length; col++) {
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

    return allMatches;
  }
}
