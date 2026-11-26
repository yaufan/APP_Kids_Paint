import 'package:flutter/widgets.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Reads out what the creatures say, for children who cannot read yet.
///
/// It uses the phone's own text-to-speech in Taiwanese Mandarin; parents can
/// turn it off in parent mode. Recorded voices can replace it later.
abstract interface class Voice {
  Future<void> say(String text);
  Future<void> stop();
}

class SystemVoice implements Voice {
  FlutterTts? _tts;
  Future<FlutterTts>? _setUp;
  AppLifecycleListener? _life;

  /// Counts the lines asked for (and the stops): only the newest is said.
  var _turn = 0;

  /// The engine, set up once (2.2.2). Every line waits for the whole
  /// set-up, so a line asked for while the first one is still setting up is
  /// not said in the wrong voice and then cut off by the first one's late
  /// stop(): the newest line is the one that is said.
  Future<FlutterTts> _engine() => _setUp ??= () async {
        // Quiet as soon as the app leaves the screen.
        _life ??= AppLifecycleListener(onHide: stop);
        final tts = _tts = FlutterTts();
        await tts.setLanguage('zh-TW');
        await tts.setSpeechRate(0.45);
        await tts.setPitch(1.25);
        return tts;
      }();

  /// Whether the app is on the screen: nothing is said in the background.
  static bool get _inSight {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == null || state == AppLifecycleState.resumed || state == AppLifecycleState.inactive;
  }

  @override
  Future<void> say(String text) async {
    final turn = ++_turn;
    if (!_inSight) return;
    try {
      final tts = await _engine();
      if (turn != _turn) return;
      await tts.stop();
      // A newer line, or a stop, while this one waited.
      if (turn != _turn) return;
      await tts.speak(text);
    } catch (_) {
      // No speech engine (tests, or a phone without one): the bubble is enough.
    }
  }

  @override
  Future<void> stop() async {
    _turn++;
    try {
      await _tts?.stop();
    } catch (_) {}
  }

  void dispose() => _life?.dispose();
}

/// Says nothing (voice turned off).
class SilentVoice implements Voice {
  const SilentVoice();

  @override
  Future<void> say(String text) async {}

  @override
  Future<void> stop() async {}
}

/// Remembers what was said and how often it was stopped (tests).
class RecordingVoice implements Voice {
  final said = <String>[];
  var stops = 0;

  @override
  Future<void> say(String text) async => said.add(text);

  @override
  Future<void> stop() async => stops++;
}

/// The screen that spoke last, so a screen going away hushes only its own
/// line, never the next screen's first one (2.2.2).
Object? _speaker;

/// [owner] (a screen's state) says [text] with [voice].
Future<void> sayAs(Object owner, Voice voice, String text) {
  _speaker = owner;
  return voice.say(text);
}

/// [owner] goes away or out of sight: its line stops, unless another
/// screen has spoken since.
void hushIfLast(Object owner, Voice voice) {
  if (!identical(_speaker, owner)) return;
  _speaker = null;
  voice.stop();
}
