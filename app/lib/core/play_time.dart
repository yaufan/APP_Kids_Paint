import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';
import 'repositories.dart';

/// How long a child has played today, against the daily limit parents set
/// in parent mode.
///
/// The app never stops a child in the middle of a picture: a little before
/// the end the pigeon says time is nearly up, and once it is up the rest
/// screen waits until the picture is finished (`RestCurtain`).
class PlayTime {
  const PlayTime({required this.played, required this.allowed});

  final Duration played;

  /// Null when there is no limit.
  final Duration? allowed;

  /// The pigeon's "nearly time to rest" comes this long before the end.
  static const warnBefore = Duration(minutes: 3);

  /// Past the limit by this much, the rest screen comes even in the middle
  /// of a picture (which waits underneath it).
  static const grace = Duration(minutes: 10);

  Duration? get left => allowed == null ? null : allowed! - played;

  bool get almostOver {
    final l = left;
    return l != null && l > Duration.zero && l <= warnBefore;
  }

  bool get over {
    final l = left;
    return l != null && l <= Duration.zero;
  }

  bool get wayOver {
    final l = left;
    return l != null && -l >= grace;
  }
}

/// `2026-10-27`: the key for a day's play.
String dayOf(DateTime t) => '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

/// Today's play; null while it loads.
final playTimeProvider = NotifierProvider<PlayClock, PlayTime?>(PlayClock.new);

/// Whether the rest screen is up (2.2.2): the creatures in a place keep
/// quiet under it.
final restShowingProvider = NotifierProvider<RestShowing, bool>(RestShowing.new);

class RestShowing extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool showing) => state = showing;
}

/// Counts the child's play time, every [tick], and keeps it in the settings
/// so closing the app does not reset it. A new day starts from nothing.
///
/// Only play counts (2.2.2): not while the app is out of sight, and not
/// while [playing] is off (the rest screen, the parent gate and parent mode,
/// `RestCurtain`). A phone clock moved back to an earlier day does not
/// start a new day: the day's play stays used.
class PlayClock extends Notifier<PlayTime?> {
  static const tick = Duration(seconds: 5);

  /// Seconds are saved this often (and when the app leaves the screen).
  static const saveEvery = Duration(seconds: 30);

  String? _day;
  var _seconds = 0, _extra = 0, _limit = SettingsRepository.defaultDailyMinutes;
  var _onScreen = true, _unsaved = 0;

  /// Whether the time now is the child's play.
  var playing = true;

  SettingsRepository get _settings => ref.read(settingsRepositoryProvider);

  @override
  PlayTime? build() {
    final timer = Timer.periodic(tick, (_) => _tick());
    final lifecycle = AppLifecycleListener(onStateChange: (s) {
      final onScreen = s == AppLifecycleState.resumed;
      if (onScreen == _onScreen) return;
      _onScreen = onScreen;
      if (onScreen) {
        add(Duration.zero); // back the next morning: a new day
      } else {
        _save();
      }
    });
    ref.onDispose(() {
      timer.cancel();
      lifecycle.dispose();
    });
    _load();
    return null;
  }

  Future<void> _load() async {
    final today = dayOf(ref.read(clockProvider)());
    final limit = await _settings.dailyMinutes();
    final record = await _settings.playRecord();
    if (!ref.mounted) return;
    _limit = limit;
    // The last day played is still today, or later when the phone's clock
    // was moved back since: its play goes on.
    if (record != null && record.day.compareTo(today) >= 0) {
      _day = record.day;
      _seconds = record.seconds;
      _extra = record.extraMinutes;
    } else {
      _day = today;
      _seconds = 0;
      _extra = 0;
    }
    _unsaved = 0;
    _publish();
  }

  void _publish() => state = PlayTime(
        played: Duration(seconds: _seconds),
        allowed: _limit == SettingsRepository.noLimit ? null : Duration(minutes: _limit + _extra),
      );

  /// A new day once the clock has gone past the day being counted (not
  /// when it was moved back).
  void _roll() {
    final today = dayOf(ref.read(clockProvider)());
    if (today.compareTo(_day!) <= 0) return;
    _day = today;
    _seconds = 0;
    _extra = 0;
  }

  void _tick() {
    if (_day == null || !_onScreen || !playing) return;
    _roll();
    _seconds += tick.inSeconds;
    _unsaved += tick.inSeconds;
    _publish();
    if (_unsaved >= saveEvery.inSeconds) _save();
  }

  Future<void> _save() async {
    final day = _day;
    if (day == null) return;
    _unsaved = 0;
    await _settings.setPlayOn(day, seconds: _seconds, extraMinutes: _extra);
  }

  /// [played] more of play.
  Future<void> add(Duration played) async {
    if (_day == null) return; // still loading
    _roll();
    _seconds += played.inSeconds;
    _publish();
    await _save();
  }

  /// A parent gives [minutes] more today, from now: minutes already played
  /// past the limit (a picture finished after it) are given back first.
  Future<void> extend(int minutes) async {
    final allowed = state?.allowed;
    if (allowed != null) {
      final over = _seconds - allowed.inSeconds;
      if (over > 0) _extra += (over + 59) ~/ 60;
    }
    _extra += minutes;
    _publish();
    await _save();
  }

  /// After a parent changes the daily limit.
  Future<void> reload() async {
    await _save();
    await _load();
  }
}
