import 'package:flame_audio/flame_audio.dart';

class AudioService {
  bool _enabled = true;
  bool _initialized = false;

  // High-frequency sounds use AudioPool to avoid stutter on chain reactions
  AudioPool? _popPool;
  AudioPool? _tapPool;
  AudioPool? _dropPool;

  bool get isEnabled => _enabled;

  Future<void> init() async {
    try {
      await FlameAudio.audioCache.loadAll([
        'tap.wav',
        'deselect.wav',
        'drop.wav',
        'pop.wav',
        'combo.wav',
        'special.wav',
        'row_add.wav',
        'warning.wav',
        'game_over.wav',
      ]);

      _popPool = await FlameAudio.createPool('pop.wav', maxPlayers: 4);
      _tapPool = await FlameAudio.createPool('tap.wav', maxPlayers: 4);
      _dropPool = await FlameAudio.createPool('drop.wav', maxPlayers: 4);

      _initialized = true;
    } catch (_) {
      _initialized = false;
    }
  }

  void setEnabled(bool enabled) {
    _enabled = enabled;
  }

  void playTap() {
    if (!_enabled || !_initialized) return;
    _tapPool?.start(volume: 0.5);
  }

  void playDeselect() {
    if (!_enabled || !_initialized) return;
    FlameAudio.play('deselect.wav', volume: 0.5);
  }

  void playDrop() {
    if (!_enabled || !_initialized) return;
    _dropPool?.start(volume: 0.6);
  }

  void playPop() {
    if (!_enabled || !_initialized) return;
    _popPool?.start(volume: 0.7);
  }

  void playCombo(int chain) {
    if (!_enabled || !_initialized) return;
    FlameAudio.play('combo.wav', volume: (0.5 + chain * 0.1).clamp(0.5, 1.0));
  }

  void playGameOver() {
    if (!_enabled || !_initialized) return;
    FlameAudio.play('game_over.wav', volume: 0.8);
  }

  void playWarning() {
    if (!_enabled || !_initialized) return;
    FlameAudio.play('warning.wav', volume: 0.4);
  }

  void playSpecial() {
    if (!_enabled || !_initialized) return;
    FlameAudio.play('special.wav', volume: 0.8);
  }

  void playRowAdd() {
    if (!_enabled || !_initialized) return;
    FlameAudio.play('row_add.wav', volume: 0.5);
  }
}
