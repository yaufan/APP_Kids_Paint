import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kids_paint/app/app.dart';
import 'package:kids_paint/app/strings.dart';
import 'package:kids_paint/core/artwork_service.dart';
import 'package:kids_paint/core/creatures.dart';
import 'package:kids_paint/core/db/database.dart';
import 'package:kids_paint/core/play_time.dart';
import 'package:kids_paint/core/providers.dart';
import 'package:kids_paint/core/repositories.dart';
import 'package:kids_paint/core/sounds.dart';
import 'package:kids_paint/core/storage/artwork_store.dart';
import 'package:kids_paint/core/voice.dart';

/// 2.2.2: the creatures in a place talk only while the child sees them:
/// not under the canvas, not under the rest screen, not in the background.
void main() {
  testWidgets('the zoo keeps quiet when it is out of sight', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final store = ArtworkStore(Directory.systemTemp.createTempSync('kp_chatter'));
    final service = ArtworkService(ArtworkRepository(db), store);
    final voice = RecordingVoice();
    await tester.runAsync(() async {
      await SettingsRepository(db).setWelcomed();
      final childId = (await ChildRepository(db).ensureDefault()).id;
      final place = await PlaceRepository(db).defaultPlace(childId, Habitat.zoo.place);
      for (final c in [Creature.elephant, Creature.monkey]) {
        final art = await service.saveTemplate(childId: childId, template: c.name, png: File('assets/pages/${c.name}.png').readAsBytesSync());
        final page = await service.load(art.id);
        page.document.fill(300, 470, 0xFFFF9AAE);
        await service.send(page, place);
      }
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        artworkStoreProvider.overrideWithValue(store),
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 26, 10)),
        systemSoundsProvider.overrideWithValue(const SilentSounds()),
        systemVoiceProvider.overrideWithValue(voice),
      ],
      child: const KidsPaintApp(),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
    router.push('/scene/zoo');
    final elephant = find.bySemanticsLabel(Strings.resident(Creature.elephant.label));
    for (var i = 0; i < 60 && elephant.evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(elephant, findsOneWidget);
    final container = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

    Future<int> linesIn(Duration d) async {
      voice.said.clear();
      for (var t = Duration.zero; t < d; t += const Duration(milliseconds: 500)) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      return voice.said.length;
    }

    expect(await linesIn(const Duration(seconds: 14)), greaterThan(0), reason: 'in sight they chat');

    // Off to color a new one: the zoo is under the page.
    router.push('/capture');
    await tester.pump(const Duration(milliseconds: 600));
    expect(await linesIn(const Duration(seconds: 20)), 0, reason: 'under another page');
    router.pop();
    await tester.pump(const Duration(milliseconds: 600));
    expect(await linesIn(const Duration(seconds: 14)), greaterThan(0), reason: 'back in sight');

    // The rest screen over it.
    container.read(restShowingProvider.notifier).set(true);
    expect(await linesIn(const Duration(seconds: 20)), 0, reason: 'under the rest screen');
    container.read(restShowingProvider.notifier).set(false);

    // The app in the background.
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    expect(await linesIn(const Duration(seconds: 20)), 0, reason: 'out of sight');
    for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    expect(await linesIn(const Duration(seconds: 14)), greaterThan(0));

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 100));
  });

  test('a screen going away hushes only its own line, never the next one\'s', () {
    final voice = RecordingVoice();
    final zoo = Object(), canvas = Object();
    sayAs(zoo, voice, '我是大象');
    hushIfLast(zoo, voice);
    expect(voice.stops, 1, reason: 'its own line');
    sayAs(zoo, voice, '我是大象');
    sayAs(canvas, voice, '畫好了嗎');
    hushIfLast(zoo, voice);
    expect(voice.stops, 1, reason: 'the next screen already spoke');
    hushIfLast(canvas, voice);
    expect(voice.stops, 2);
  });
}
