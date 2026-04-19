import 'package:flutter_test/flutter_test.dart';
import 'package:tripop/models/enums.dart';
import 'package:tripop/game/config/game_config.dart';

void main() {
  test('BoxColor has 3 colors', () {
    expect(BoxColor.values.length, 3);
  });

  test('GameConfig time bar duration decreases with rows', () {
    expect(GameConfig.getTimeBarDuration(0), 4.0);
    expect(GameConfig.getTimeBarDuration(15), 3.2);
    expect(GameConfig.getTimeBarDuration(25), 2.5);
    expect(GameConfig.getTimeBarDuration(50), 1.5);
  });
}
