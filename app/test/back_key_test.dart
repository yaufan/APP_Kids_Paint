import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'package:kids_paint/features/album/album_screen.dart';
import 'package:kids_paint/features/album/replay_screen.dart';
import 'package:kids_paint/features/town/town_screen.dart';

/// 2.2.2: the phone's back key never closes the app. On the town it does
/// nothing; elsewhere it does what the screen's own back button does, also
/// on a screen that was opened on its own (after sending, moving in).
void main() {
  late int artworkId;
  late List<MethodCall> system;

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final store = ArtworkStore(Directory.systemTemp.createTempSync('kp_back'));
    artworkId = (await tester.runAsync(() async {
      await SettingsRepository(db).setWelcomed();
      final child = await ChildRepository(db).ensureDefault();
      final service = ArtworkService(ArtworkRepository(db), store);
      final art = await service.saveBlank(childId: child.id);
      final page = await service.load(art.id);
      page.document.fill(300, 400, 0xFFFF9AAE);
      await service.send(page, await PlaceRepository(db).defaultPlace(child.id, PlaceKind.park));
      return art.id;
    }))!;
    system = [];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      system.add(call);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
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
    await settle(tester, 15);
  }

  GoRouter router(WidgetTester tester) => GoRouter.of(tester.element(find.byType(Scaffold).first));

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await settle(tester);
  }

  bool closedTheApp() => system.any((c) => c.method == 'SystemNavigator.pop');

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('on the town the back key does nothing', (tester) async {
    await pumpApp(tester);
    expect(find.byType(TownScreen), findsOneWidget);
    await back(tester);
    await back(tester);
    expect(find.byType(TownScreen), findsOneWidget);
    expect(closedTheApp(), isFalse);
    await unmount(tester);
  });

  testWidgets('a place opened on its own (a creature just moved in) goes back to the town', (tester) async {
    await pumpApp(tester);
    router(tester).go('/scene/zoo');
    await settle(tester);
    expect(find.bySemanticsLabel(Strings.backToTown), findsOneWidget);
    await back(tester);
    expect(find.byType(TownScreen), findsOneWidget);
    expect(closedTheApp(), isFalse);
    await unmount(tester);
  });

  testWidgets('「寄出囉」 goes on to the town; the camera page, the album and the replay go back like their buttons', (tester) async {
    await pumpApp(tester);
    router(tester).go('/sent/$artworkId?kind=park');
    await settle(tester, 3);
    await back(tester);
    expect(find.byType(TownScreen), findsOneWidget);

    router(tester).push('/scene/zoo');
    await settle(tester);
    router(tester).push('/capture');
    await settle(tester);
    await back(tester);
    expect(find.byType(TownScreen), findsOneWidget, reason: 'its button goes back to the map');

    router(tester).go('/replay/$artworkId');
    await settle(tester, 10);
    expect(find.byType(ReplayScreen), findsOneWidget);
    await back(tester);
    expect(find.byType(AlbumScreen), findsOneWidget);
    await back(tester);
    expect(find.byType(TownScreen), findsOneWidget);
    expect(closedTheApp(), isFalse);
    await unmount(tester);
  });
}

Future<void> settle(WidgetTester tester, [int times = 8]) async {
  for (var i = 0; i < times; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}
