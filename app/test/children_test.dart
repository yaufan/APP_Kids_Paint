import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kids_paint/app/app.dart';
import 'package:kids_paint/app/strings.dart';
import 'package:kids_paint/core/db/database.dart';
import 'package:kids_paint/core/providers.dart';
import 'package:kids_paint/core/repositories.dart';
import 'package:kids_paint/core/sounds.dart';
import 'package:kids_paint/core/storage/artwork_store.dart';
import 'package:kids_paint/core/voice.dart';

/// 2.2.2: siblings share the phone. The one who picked their town on the
/// map is still the one using it after the phone closed the app.
void main() {
  testWidgets('the child picked last is still picked after the app is closed and opened', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final store = ArtworkStore(Directory.systemTemp.createTempSync('kp_children'));
    final second = (await tester.runAsync(() async {
      await SettingsRepository(db).setWelcomed();
      final children = ChildRepository(db);
      await children.ensureDefault();
      final rabbit = await children.add('rabbit');
      await children.update(rabbit.id, name: '小晴');
      return (await children.watchAll().first).last;
    }))!;

    Future<void> open() async {
      await tester.pumpWidget(ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          artworkStoreProvider.overrideWithValue(store),
          clockProvider.overrideWithValue(() => DateTime(2026, 11, 26, 10)),
          systemVoiceProvider.overrideWithValue(const SilentVoice()),
          systemSoundsProvider.overrideWithValue(const SilentSounds()),
        ],
        child: const KidsPaintApp(),
      ));
      for (var i = 0; i < 12; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> close() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 100));
    }

    await open();
    expect(find.text(Strings.townOf('小熊')), findsOneWidget, reason: 'the first child to begin with');
    await tester.tap(find.text(Strings.townOf('小熊')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.bySemanticsLabel(Strings.townOf(second.townName)));
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text(Strings.townOf('小晴')), findsOneWidget);
    await close();

    await open();
    expect(find.text(Strings.townOf('小晴')), findsOneWidget, reason: 'still the second child');
    await close();
  });
}
