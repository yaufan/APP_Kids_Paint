import 'dart:math';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kids_paint/app/strings.dart';
import 'package:kids_paint/core/db/database.dart';
import 'package:kids_paint/core/providers.dart';
import 'package:kids_paint/core/repositories.dart';
import 'package:kids_paint/features/parent/parent_gate.dart';

void main() {
  test('the question spells the numbers out in Chinese characters', () {
    final gate = ParentGateChallenge(7, 8);
    expect(gate.question, '「七」加「八」等於多少？');
    expect(gate.question, isNot(contains(RegExp(r'[0-9]'))));
  });

  test('only the right sum opens the gate', () {
    final gate = ParentGateChallenge(7, 8);
    expect(gate.check('15'), isTrue);
    expect(gate.check(' 15 '), isTrue);
    expect(gate.check('14'), isFalse);
    expect(gate.check(''), isFalse);
    expect(gate.check('abc'), isFalse);
  });

  test('random questions add five to nine and five to nine: the answer always has two digits', () {
    final random = Random(1);
    for (var i = 0; i < 200; i++) {
      final gate = ParentGateChallenge.random(random);
      expect(gate.a, inInclusiveRange(5, 9));
      expect(gate.b, inInclusiveRange(5, 9));
      expect(gate.answer, greaterThanOrEqualTo(10), reason: 'one key pressed at random never answers it');
    }
  });

  group('the wait after wrong answers', () {
    final t = DateTime(2026, 11, 26, 10);

    GateLock missThrice(GateLock lock, DateTime at) => lock.missed(at).missed(at).missed(at);

    test('three wrong answers: a minute, then five, then fifteen, and fifteen after that', () {
      var lock = const GateLock();
      expect(lock.missed(t).missed(t).waitAt(t), Duration.zero, reason: 'two are not enough');
      lock = missThrice(lock, t);
      expect(lock.waitAt(t), const Duration(minutes: 1));
      expect(lock.waitAt(t.add(const Duration(seconds: 61))), Duration.zero);
      final later = t.add(const Duration(minutes: 2));
      lock = missThrice(lock, later);
      expect(lock.waitAt(later), const Duration(minutes: 5));
      final evenLater = later.add(const Duration(minutes: 6));
      lock = missThrice(lock, evenLater);
      expect(lock.waitAt(evenLater), const Duration(minutes: 15));
      final last = evenLater.add(const Duration(minutes: 16));
      expect(missThrice(lock, last).waitAt(last), const Duration(minutes: 15));
    });

    test('it is kept as text in the settings', () {
      final lock = missThrice(missThrice(const GateLock(), t), t.add(const Duration(minutes: 2))).missed(t);
      final back = GateLock.decode(lock.encode());
      expect((back.misses, back.lockouts, back.lockedAt, back.lockFor), (lock.misses, lock.lockouts, lock.lockedAt, lock.lockFor));
      expect(GateLock.decode(null).waitAt(t), Duration.zero);
      expect(GateLock.decode('rubbish').waitAt(t), Duration.zero);
    });

    test('a phone clock moved back does not make a wait that never ends', () {
      final lock = missThrice(const GateLock(), t);
      final yesterday = t.subtract(const Duration(days: 1));
      expect(lock.waitAt(yesterday), const Duration(minutes: 1), reason: 'not a whole day');
      final seen = lock.seenAt(yesterday);
      expect(seen.waitAt(yesterday.add(const Duration(seconds: 61))), Duration.zero, reason: 'begun again, and over');
      expect(identical(lock.seenAt(t), lock), isTrue);
    });
  });

  testWidgets('three wrong answers lock the gate, also after the app is closed and opened', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final now = DateTime(2026, 11, 26, 10);
    Future<void> open() async {
      await tester.pumpWidget(ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db), clockProvider.overrideWithValue(() => now)],
        child: const MaterialApp(home: ParentGatePage()),
      ));
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    String question() => tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? '').firstWhere((s) => s.startsWith('「'));
    int answer() {
      const digits = '零一二三四五六七八九';
      return RegExp('「(.)」').allMatches(question()).map((m) => digits.indexOf(m.group(1)!)).reduce((a, b) => a + b);
    }

    await open();
    for (var i = 0; i < 3; i++) {
      final wrong = '${answer() == 18 ? 17 : answer() + 1}';
      for (final d in wrong.split('')) {
        await tester.tap(find.byKey(ValueKey('gate-key-$d')));
        await tester.pump();
      }
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump();
    }
    expect(find.text(Strings.gateWait(const Duration(minutes: 1))), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();

    await open();
    expect(find.textContaining('答錯太多次了'), findsOneWidget, reason: 'still waiting after a restart');
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
