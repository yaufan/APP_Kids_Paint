import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kids_paint/app/app.dart';
import 'package:kids_paint/app/strings.dart';
import 'package:kids_paint/core/db/database.dart';
import 'package:kids_paint/core/play_time.dart';
import 'package:kids_paint/core/providers.dart';
import 'package:kids_paint/core/repositories.dart';
import 'package:kids_paint/core/sounds.dart';
import 'package:kids_paint/core/storage/artwork_store.dart';
import 'package:kids_paint/core/voice.dart';
import 'package:kids_paint/features/parent/parent_gate.dart';

/// 2.2.2: only the child's play counts (not the rest screen, the parent
/// gate, parent mode or the app in the background), and parent mode closes
/// when the app leaves the screen or nobody touches it for five minutes.
void main() {
  var now = DateTime(2026, 11, 26, 10);
  setUp(() {
    now = DateTime(2026, 11, 26, 10);
    ParentOutside.reset();
  });

  Future<ProviderContainer> pumpApp(WidgetTester tester, {int playedMinutes = 0, int limit = 30}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.runAsync(() async {
      final settings = SettingsRepository(db);
      await settings.setWelcomed();
      await settings.setDailyMinutes(limit);
      await settings.setPlayOn(dayOf(now), seconds: playedMinutes * 60, extraMinutes: 0);
      await ChildRepository(db).ensureDefault();
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        artworkStoreProvider.overrideWithValue(ArtworkStore(Directory.systemTemp.createTempSync('kp_play'))),
        clockProvider.overrideWithValue(() => now),
        systemVoiceProvider.overrideWithValue(const SilentVoice()),
        systemSoundsProvider.overrideWithValue(const SilentSounds()),
      ],
      child: const KidsPaintApp(),
    ));
    final container = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
    for (var i = 0; i < 40 && (container.read(playTimeProvider) == null || find.bySemanticsLabel(Strings.takePhoto).evaluate().isEmpty); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(container.read(playTimeProvider), isNotNull);
    return container;
  }

  Future<void> settle(WidgetTester tester, [int times = 6]) async {
    for (var i = 0; i < times; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> leaveApp(WidgetTester tester) async {
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump();
  }

  Future<void> backToApp(WidgetTester tester) async {
    for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump();
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 100));
  }

  Duration played(ProviderContainer c) => c.read(playTimeProvider)!.played;

  GoRouter router(WidgetTester tester) => GoRouter.of(tester.element(find.byType(Scaffold).first));

  Future<void> openParentMode(WidgetTester tester) async {
    ParentPass.grant();
    router(tester).push('/parent');
    for (var i = 0; i < 30 && find.text(Strings.dailyLimit).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text(Strings.dailyLimit), findsOneWidget);
  }

  testWidgets('the gate, parent mode and the rest screen are not play time', (tester) async {
    final container = await pumpApp(tester, playedMinutes: 10);

    // On the town, time goes by.
    var before = played(container);
    await tester.pump(const Duration(seconds: 30));
    expect(played(container) - before, const Duration(seconds: 30));

    // The parent gate.
    await tester.tap(find.byTooltip(Strings.parentMode));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text(Strings.callParent), findsOneWidget);
    before = played(container);
    await tester.pump(const Duration(minutes: 2));
    expect(played(container), before, reason: 'a grown-up answering the gate');
    Navigator.of(tester.element(find.byType(ParentGatePage))).pop(false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    // Parent mode.
    await openParentMode(tester);
    before = played(container);
    await tester.pump(const Duration(minutes: 3));
    expect(played(container), before, reason: 'a grown-up in parent mode');
    router(tester).go('/');
    await settle(tester);
    before = played(container);
    await tester.pump(const Duration(seconds: 20));
    expect(played(container) - before, const Duration(seconds: 20), reason: 'the child plays again');

    // The rest screen, however long a child taps on it.
    await tester.runAsync(() => container.read(playTimeProvider.notifier).add(const Duration(minutes: 25)));
    await settle(tester);
    expect(find.byKey(const ValueKey('rest-screen')), findsOneWidget);
    before = played(container);
    for (var i = 0; i < 4; i++) {
      await tester.tapAt(const Offset(200, 300));
      await tester.pump(const Duration(minutes: 1));
    }
    expect(played(container), before);
    await unmount(tester);
  });

  testWidgets('the background is not play time, and no rest begins there', (tester) async {
    final container = await pumpApp(tester, playedMinutes: 20);
    await leaveApp(tester);
    final before = played(container);
    await tester.pump(const Duration(minutes: 5));
    expect(played(container), before, reason: 'out of sight');

    // Even if time is up meanwhile, the rest waits until the app is back.
    await tester.runAsync(() => container.read(playTimeProvider.notifier).add(const Duration(minutes: 15)));
    await tester.pump();
    expect(container.read(restShowingProvider), isFalse);
    await backToApp(tester);
    await settle(tester);
    expect(container.read(restShowingProvider), isTrue);
    expect(find.byKey(const ValueKey('rest-screen')), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('parent mode closes when the app leaves the screen; the way in is used up', (tester) async {
    await pumpApp(tester);
    await openParentMode(tester);
    ParentPass.grant(); // as if a grown-up had just answered again
    await leaveApp(tester);
    await backToApp(tester);
    await settle(tester);
    expect(find.text(Strings.dailyLimit), findsNothing);
    expect(find.bySemanticsLabel(Strings.takePhoto), findsOneWidget, reason: 'back on the town');
    expect(ParentPass.take(), isFalse);
    await unmount(tester);
  });

  testWidgets('parent mode closes after five minutes without a touch', (tester) async {
    await pumpApp(tester);
    await openParentMode(tester);
    await tester.pump(const Duration(minutes: 4));
    await tester.tap(find.text(Strings.dailyLimit));
    await tester.pump(const Duration(minutes: 4));
    expect(find.text(Strings.dailyLimit), findsOneWidget, reason: 'touched a minute ago');
    await tester.pump(const Duration(minutes: 1, seconds: 30));
    await settle(tester);
    expect(find.text(Strings.dailyLimit), findsNothing);
    expect(find.bySemanticsLabel(Strings.takePhoto), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('the parent gate closes when the app leaves the screen, and after five idle minutes', (tester) async {
    await pumpApp(tester);
    Future<void> openGate() async {
      await tester.tap(find.byTooltip(Strings.parentMode));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text(Strings.callParent), findsOneWidget);
    }

    await openGate();
    await leaveApp(tester);
    await backToApp(tester);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text(Strings.callParent), findsNothing);

    await openGate();
    await tester.pump(const Duration(minutes: 5, seconds: 1));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text(Strings.callParent), findsNothing);
    expect(ParentGatePage.showing.value, 0);
    await unmount(tester);
  });

  testWidgets('sharing, printing or saving to the album from parent mode does not close it', (tester) async {
    await pumpApp(tester);
    await openParentMode(tester);
    ParentPass.grant(); // a way in not used yet
    // The share sheet (or the print dialog, or the album) opens; the phone
    // goes to LINE and comes back.
    final sheet = Completer<void>();
    final sharing = ParentOutside.during(() => sheet.future);
    await leaveApp(tester);
    await tester.pump(const Duration(minutes: 1));
    await backToApp(tester);
    sheet.complete();
    await sharing;
    await settle(tester);
    expect(find.text(Strings.dailyLimit), findsOneWidget, reason: 'still in parent mode');
    expect(ParentPass.take(), isTrue, reason: 'the way in was not used up');

    // Away on purpose, but for longer than five minutes: closed on return.
    final again = Completer<void>();
    final printing = ParentOutside.during(() => again.future);
    await leaveApp(tester);
    now = now.add(const Duration(minutes: 6));
    await backToApp(tester);
    again.complete();
    await printing;
    await settle(tester);
    expect(find.text(Strings.dailyLimit), findsNothing);
    expect(find.bySemanticsLabel(Strings.takePhoto), findsOneWidget);
    await unmount(tester);
  });

  test('share, print and save to the album open their sheets through ParentOutside', () {
    for (final (file, call) in [
      ('lib/features/parent/share_screen.dart', 'ParentOutside.during(() => sharer.shareImage('),
      ('lib/features/parent/print_screen.dart', 'ParentOutside.during(() => printer.printPages('),
      ('lib/features/parent/parent_screen.dart', 'ParentOutside.during(export.saveNew)'),
    ]) {
      expect(File(file).readAsStringSync(), contains(call), reason: file);
    }
  });
}
