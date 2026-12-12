import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/art.dart';
import '../../app/strings.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/providers.dart';
import '../../core/repositories.dart';

/// A question an adult answers easily but a 2.5–5 year old cannot read:
/// the numbers are written out in Chinese characters.
class ParentGateChallenge {
  ParentGateChallenge(this.a, this.b);

  /// Five to nine plus five to nine: the answer always has two digits, so
  /// one key pressed at random never opens the gate (2.2.2).
  factory ParentGateChallenge.random([math.Random? random]) {
    final r = random ?? math.Random();
    return ParentGateChallenge(5 + r.nextInt(5), 5 + r.nextInt(5));
  }

  final int a;
  final int b;

  static const _digits = ['零', '一', '二', '三', '四', '五', '六', '七', '八', '九'];

  String get question => Strings.gateQuestion(_digits[a], _digits[b]);

  int get answer => a + b;

  bool check(String answer) => int.tryParse(answer.trim()) == this.answer;
}

/// Shows the parent gate; completes with true only for a correct answer.
Future<bool> showParentGate(BuildContext context) async {
  final ok = await Navigator.of(context).push<bool>(
    MaterialPageRoute(fullscreenDialog: true, builder: (_) => const ParentGatePage()),
  );
  if (ok ?? false) ParentPass.grant();
  return ok ?? false;
}

/// Parent mode opens only soon after the gate was answered: the router
/// takes the pass, so nothing else (a link from another app) can open it.
abstract final class ParentPass {
  static DateTime? _at;

  /// How long a right answer keeps the way to parent mode open.
  static const lasts = Duration(minutes: 2);

  static void grant() => _at = DateTime.now();

  /// Whether parent mode may open now (once per right answer).
  static bool take() {
    final at = _at;
    _at = null;
    return at != null && DateTime.now().difference(at) < lasts;
  }
}

/// The parent gate's wrong answers and waits ([GateLock]), kept in the
/// settings so closing the app does not clear them; null while it loads.
final gateLockProvider = NotifierProvider<GateLockKeeper, GateLock?>(GateLockKeeper.new);

class GateLockKeeper extends Notifier<GateLock?> {
  @override
  GateLock? build() {
    ref.watch(settingsRepositoryProvider).gateLock().then((lock) {
      if (ref.mounted) state ??= lock;
    });
    return null;
  }

  Future<void> set(GateLock lock) async {
    state = lock;
    await ref.read(settingsRepositoryProvider).setGateLock(lock);
  }
}

/// A phone sheet that parent mode opens on purpose (2.2.2): sharing (LINE,
/// IG...), printing, saving to the photo album. While it is up (and a
/// moment after, as the phone may report the app hidden late), the app
/// going to the background does not close parent mode or use up the pass.
abstract final class ParentOutside {
  static var _open = 0;
  static DateTime? _endedAt;

  /// How long after the sheet is done a trip away still counts as its own.
  static const grace = Duration(seconds: 5);

  static bool get active {
    final ended = _endedAt;
    return _open > 0 || (ended != null && DateTime.now().difference(ended) < grace);
  }

  /// Runs [sheet], which opens the phone's sheet.
  static Future<T> during<T>(Future<T> Function() sheet) async {
    _open++;
    try {
      return await sheet();
    } finally {
      _open--;
      _endedAt = DateTime.now();
    }
  }

  /// Forgets any sheet (tests).
  static void reset() {
    _open = 0;
    _endedAt = null;
  }
}

/// Full screen, so a child cannot tap past it. The bear asks the child to
/// fetch a grown-up; wrong answers get a new question, and after three in a
/// row the gate waits: a minute, then five, then fifteen, until a right
/// answer. It closes by itself when the app leaves the screen or after
/// [idleLimit] without a touch (2.2.2).
class ParentGatePage extends ConsumerStatefulWidget {
  const ParentGatePage({super.key});

  /// Parent mode and the gate close after this long without a touch.
  static const idleLimit = Duration(minutes: 5);

  /// How many gates are open (the time on them is not the child's play).
  static final showing = ValueNotifier<int>(0);

  @override
  ConsumerState<ParentGatePage> createState() => _ParentGatePageState();
}

class _ParentGatePageState extends ConsumerState<ParentGatePage> {
  var _challenge = ParentGateChallenge.random();
  var _typed = '';
  bool _wrong = false, _closed = false, _wasLocked = false;
  Timer? _tick, _idle;
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    ParentGatePage.showing.value++;
    _life = AppLifecycleListener(onHide: () => _close(false));
    _awake();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final lock = ref.read(gateLockProvider);
      // A clock moved back before the wait began: it begins again now.
      final seen = lock?.seenAt(_now);
      if (seen != null && !identical(seen, lock)) ref.read(gateLockProvider.notifier).set(seen);
      // While it waits, the seconds count down; then the keys come back.
      final locked = _locked;
      if (locked || locked != _wasLocked) setState(() => _wasLocked = locked);
    });
  }

  @override
  void dispose() {
    ParentGatePage.showing.value--;
    _life.dispose();
    _tick?.cancel();
    _idle?.cancel();
    super.dispose();
  }

  DateTime get _now => ref.read(clockProvider)();

  /// A touch: the gate stays open another [ParentGatePage.idleLimit].
  void _awake() {
    _idle?.cancel();
    _idle = Timer(ParentGatePage.idleLimit, () => _close(false));
  }

  /// Leaves the gate ([ok]: answered right).
  void _close(bool ok) {
    if (!mounted || _closed) return;
    _closed = true;
    final route = ModalRoute.of(context);
    if (route == null || route.isCurrent) {
      Navigator.of(context).pop(ok);
    } else if (route.isActive) {
      Navigator.of(context).removeRoute(route);
    }
  }

  /// How long the gate still waits; null while its memory loads.
  Duration? get _wait => ref.read(gateLockProvider)?.waitAt(_now);

  bool get _locked => (_wait ?? Duration.zero) > Duration.zero;

  void _key(String k) {
    if (_wait != Duration.zero) return; // waiting, or still loading
    setState(() {
      _wrong = false;
      if (k == '⌫') {
        if (_typed.isNotEmpty) _typed = _typed.substring(0, _typed.length - 1);
        return;
      }
      if (_typed.length >= 2) return;
      _typed += k;
    });
    final need = '${_challenge.answer}'.length;
    if (_typed.length < need) return;
    final keeper = ref.read(gateLockProvider.notifier);
    if (_challenge.check(_typed)) {
      keeper.set(const GateLock());
      _close(true);
      return;
    }
    keeper.set((ref.read(gateLockProvider) ?? const GateLock()).missed(_now));
    setState(() {
      _wrong = true;
      _typed = '';
      _challenge = ParentGateChallenge.random();
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(gateLockProvider);
    final wait = _wait ?? Duration.zero;
    final locked = wait > Duration.zero;
    final need = '${_challenge.answer}'.length;
    Widget box(int i) => Container(
          width: 64,
          height: 72,
          margin: const EdgeInsets.only(right: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: i < _typed.length ? KidColors.sky : const Color(0xFFD6CFC2), width: 3),
          ),
          child: Text(i < _typed.length ? _typed[i] : '', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w700)),
        );
    Widget key(String k) => Semantics(
          key: ValueKey('gate-key-$k'),
          button: true,
          label: k == '⌫' ? Strings.backspace : k,
          excludeSemantics: true,
          child: Pressable(
            onTap: locked ? null : () => _key(k),
            child: Container(
              height: 68,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                boxShadow: const [BoxShadow(color: Color(0xFFE3DCCF), offset: Offset(0, 4))],
              ),
              child: k == '⌫'
                  ? const KidIcon('undo', size: 28, color: KidColors.inkSoft)
                  : Text(k, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700)),
            ),
          ),
        );

    return Scaffold(
      backgroundColor: KidColors.parentBg,
      body: Listener(
        onPointerDown: (_) => _awake(),
        child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: ListView(padding: const EdgeInsets.all(20), children: [
              Row(children: [
                const AnimalArt('bear', size: 66),
                const SizedBox(width: 8),
                const Expanded(child: Align(alignment: Alignment.centerLeft, child: VoiceBubble(Strings.callParent))),
                const SizedBox(width: 8),
                Semantics(
                  button: true,
                  label: Strings.cancel,
                  excludeSemantics: true,
                  child: Pressable(
                    onTap: () => _close(false),
                    child: Container(
                      width: 48,
                      height: 48,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: Color(0xFFEFEAE0), shape: BoxShape.circle),
                      child: const KidIcon('close', size: 22, color: KidColors.inkSoft),
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(26)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Row(children: [
                    KidIcon('lock', size: 18, color: KidColors.inkSoft),
                    SizedBox(width: 8),
                    Text(Strings.parentGateTitle, style: TextStyle(fontSize: 15, color: KidColors.inkSoft)),
                  ]),
                  const SizedBox(height: 10),
                  Text(locked ? Strings.gateWait(wait) : _challenge.question, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 18),
                  if (!locked) Row(children: [for (var i = 0; i < need; i++) box(i)]),
                  const SizedBox(height: 14),
                  Text(_wrong ? Strings.wrongAnswer : Strings.gateRules,
                      style: TextStyle(fontSize: 14, color: _wrong ? const Color(0xFFC2410C) : KidColors.inkSoft)),
                ]),
              ),
              const SizedBox(height: 24),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.7,
                children: [
                  for (final k in ['1', '2', '3', '4', '5', '6', '7', '8', '9']) key(k),
                  const SizedBox.shrink(),
                  key('0'),
                  key('⌫'),
                ],
              ),
            ]),
          ),
        ),
      ),
      ),
    );
  }
}
