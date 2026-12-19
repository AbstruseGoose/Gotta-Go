import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Little sound effects (assets/sounds). Plays alongside the user's own
/// music instead of pausing it, honours the phone's silent mode, and can be
/// muted from the Throne Builder.
class Sfx {
  static final muted = ValueNotifier<bool>(false);
  static const _key = 'sfx_muted';

  static AudioPlayer? _flush;
  static AudioPlayer? _click;
  static bool _configured = false;

  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      muted.value = prefs.getBool(_key) ?? false;
    } catch (e) {
      debugPrint('sfx prefs failed: $e');
    }
  }

  static Future<void> setMuted(bool value) async {
    muted.value = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_key, value);
    } catch (e) {
      debugPrint('sfx prefs save failed: $e');
    }
  }

  static Future<void> _configure() async {
    if (_configured) return;
    _configured = true;
    try {
      await AudioPlayer.global.setAudioContext(AudioContextConfig(
        focus: AudioContextConfigFocus.mixWithOthers,
        respectSilence: true,
      ).build());
    } catch (e) {
      debugPrint('sfx context failed: $e');
    }
  }

  static Future<void> flush() async {
    _flush ??= AudioPlayer();
    await _play(_flush!, 'sounds/flush.wav', 0.8);
  }

  static Future<void> click() async {
    _click ??= AudioPlayer();
    await _play(_click!, 'sounds/switch.wav', 0.9);
  }

  static Future<void> _play(AudioPlayer player, String asset, double volume) async {
    if (muted.value) return;
    try {
      await _configure();
      await player.stop();
      await player.play(AssetSource(asset), volume: volume);
    } catch (e) {
      debugPrint('sfx play failed: $e');
    }
  }
}
