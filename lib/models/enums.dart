import 'dart:ui';

enum BoxColor {
  blue(Color(0xFF3B82F6), 'circle'),
  red(Color(0xFFEF4444), 'triangle'),
  yellow(Color(0xFFF59E0B), 'square'),
  green(Color(0xFF22C55E), 'diamond'),
  purple(Color(0xFF8B5CF6), 'star');

  const BoxColor(this.color, this.symbol);
  final Color color;
  final String symbol;
}

enum SpecialType {
  columnBomb,
  rowBomb,
  timeFreezer,
  rowRemover,
  rowAdder,
}
