import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kids_paint/app/app.dart';
import 'package:kids_paint/app/strings.dart';
import 'package:kids_paint/core/artwork_service.dart';
import 'package:kids_paint/core/db/database.dart';
import 'package:kids_paint/core/places.dart';
import 'package:kids_paint/core/providers.dart';
import 'package:kids_paint/core/repositories.dart';
import 'package:kids_paint/core/sounds.dart';
import 'package:kids_paint/core/storage/artwork_store.dart';
import 'package:kids_paint/core/voice.dart';
import 'package:kids_paint/features/parent/parent_gate.dart';

/// 2.2.2, docs/safety-privacy.md 「好刪除」: in parent mode a parent deletes
/// one picture (and the photo it was made from), or one child with
/// everything theirs, after saying yes once more.
void main() {
  late AppDatabase db;
  late ArtworkStore store;

  Future<void> settle(WidgetTester tester, [int times = 8]) async {
    for (var i = 0; i < times; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Two children; the first has two pictures (one sent to the park), the
  /// second one.
  Future<({Child first, Child second, List<Artwork> art})> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    store = ArtworkStore(Directory.systemTemp.createTempSync('kp_delete'));
    final made = (await tester.runAsync(() async {
      await SettingsRepository(db).setWelcomed();
      final children = ChildRepository(db);
      final first = await children.ensureDefault();
      final second = await children.add('rabbit');
      final service = ArtworkService(ArtworkRepository(db), store);
      final art = <Artwork>[];
      for (final c in [first, first, second]) {
        final a = await service.saveBlank(childId: c.id);
        final page = await service.load(a.id);
        page.document.fill(300, 400, 0xFFFF9AAE);
        await service.send(page, await PlaceRepository(db).defaultPlace(c.id, PlaceKind.park));
        art.add(a);
      }
      return (first: first, second: second, art: art);
    }))!;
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
    await settle(tester);
    ParentPass.grant();
    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
    router.push('/parent');
    await settle(tester);
    router.push('/parent/privacy');
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('delete-some-row')));
    await settle(tester);
    expect(find.text(Strings.deleteSomeTitle), findsOneWidget);
    return made;
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('one picture goes, with its files; saying no keeps it', (tester) async {
    final made = await pumpApp(tester);
    final gone = made.art.first;
    expect(store.open(gone.folder).dir.existsSync(), isTrue);

    await tester.tap(find.byKey(ValueKey('delete-pick-${gone.id}')));
    await settle(tester, 3);
    expect(find.text(Strings.deletePictureConfirm), findsOneWidget);
    await tester.tap(find.text(Strings.cancel));
    await settle(tester, 3);
    expect(find.byKey(ValueKey('delete-pick-${gone.id}')), findsOneWidget, reason: 'not deleted');

    await tester.tap(find.byKey(ValueKey('delete-pick-${gone.id}')));
    await settle(tester, 3);
    await tester.tap(find.byKey(const ValueKey('delete-sure')));
    await settle(tester);
    expect(find.text(Strings.deletedPicture), findsOneWidget);
    expect(find.byKey(ValueKey('delete-pick-${gone.id}')), findsNothing);
    final left = await tester.runAsync(() => db.select(db.artworks).get());
    expect([for (final a in left!) a.id], [made.art[1].id, made.art[2].id]);
    expect(store.open(gone.folder).dir.existsSync(), isFalse, reason: 'its photo and pictures are gone');
    await unmount(tester);
  });

  testWidgets('one child goes with everything theirs; the last one cannot', (tester) async {
    final made = await pumpApp(tester);
    expect(find.byKey(ValueKey('delete-child-${made.first.id}')), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('delete-child-${made.first.id}')));
    await settle(tester, 3);
    expect(find.text(Strings.deleteChildConfirm(Strings.townOf(made.first.townName))), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('delete-sure')));
    await settle(tester);
    expect(find.text(Strings.deletedChild), findsOneWidget);

    final (children, artworks, places) = (await tester.runAsync(
      () async => (await db.select(db.children).get(), await db.select(db.artworks).get(), await db.select(db.places).get()),
    ))!;
    expect([for (final c in children) c.id], [made.second.id]);
    expect([for (final a in artworks) a.childId], [made.second.id]);
    expect([for (final p in places) p.childId], [made.second.id]);
    expect(store.open(made.art[0].folder).dir.existsSync() || store.open(made.art[1].folder).dir.existsSync(), isFalse);
    expect(store.open(made.art[2].folder).dir.existsSync(), isTrue, reason: 'the other child keeps theirs');

    // Only one child left: deleting everything is the way to start over.
    expect(find.byKey(ValueKey('delete-child-${made.second.id}')), findsNothing);
    await unmount(tester);
  });
}
