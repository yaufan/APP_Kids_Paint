import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kids_paint/app/app.dart';
import 'package:kids_paint/app/strings.dart';
import 'package:kids_paint/core/db/database.dart';
import 'package:kids_paint/core/photo_picker.dart';
import 'package:kids_paint/core/providers.dart';
import 'package:kids_paint/core/repositories.dart';
import 'package:kids_paint/core/sounds.dart';
import 'package:kids_paint/core/storage/artwork_store.dart';
import 'package:kids_paint/core/voice.dart';
import 'package:kids_paint/features/lineart/style_picker_screen.dart';

/// A pretend camera and album.
class FakePicker implements PhotoPicker {
  FakePicker({this.lostPhoto, this.unavailable = false});

  final PickedPhoto? lostPhoto;
  final bool unavailable;
  var cleared = 0;

  @override
  Future<Uint8List?> pick({required bool camera, required bool paper}) async {
    if (unavailable) throw const PickerUnavailable();
    return null;
  }

  @override
  Future<PickedPhoto?> lost() async {
    cleared++;
    return lostPhoto;
  }

  @override
  Future<void> clearLeftovers() async => cleared++;
}

/// 2.2.2: a photo taken while the phone closed the app comes back; the
/// picker's own copies (with where the photo was taken) are deleted; a
/// camera that will not open is explained.
void main() {
  group('the picker\'s copies', () {
    late Directory cache;
    setUp(() => cache = Directory.systemTemp.createTempSync('kp_cache'));
    tearDown(() => cache.deleteSync(recursive: true));

    test('only what image_picker left goes; everything else in the cache stays', () async {
      const uuid = '0b6f7c1e-2f3a-4b5c-8d9e-0123456789ab';
      File touch(String path) => File('${cache.path}/$path')
        ..createSync(recursive: true)
        ..writeAsBytesSync([1, 2, 3]);
      final gone = [
        touch('scaled_IMG_2041.jpg'), // a scaled copy
        touch('${uuid}1234567890.jpg'), // a photo taken (Android)
        touch('$uuid/IMG_2041.HEIC'), // a photo picked from the album (Android)
        touch('image_picker_${uuid.toUpperCase()}.jpg'), // iOS
      ];
      final kept = [
        touch('share/畫畫小鎮-20261126.png'),
        touch('notes.txt'),
        touch('sounds/tap.wav'),
        touch('${uuid}x/IMG_1.jpg'),
        touch('0b6f7c1e-2f3a-4b5c-8d9e-0123456789cd/data.bin'),
        touch('scaled_notes.txt'),
      ];
      expect(await clearPickerLeftovers([cache, Directory('${cache.path}/missing')]), 4);
      for (final f in gone) {
        expect(f.existsSync(), isFalse, reason: f.path);
      }
      expect(Directory('${cache.path}/$uuid').existsSync(), isFalse);
      for (final f in kept) {
        expect(f.existsSync(), isTrue, reason: f.path);
      }
    });
  });

  Future<AppDatabase> pumpApp(WidgetTester tester, FakePicker picker) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.runAsync(() async {
      await SettingsRepository(db).setWelcomed();
      await ChildRepository(db).ensureDefault();
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        artworkStoreProvider.overrideWithValue(ArtworkStore(Directory.systemTemp.createTempSync('kp_pick'))),
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 26, 10)),
        systemVoiceProvider.overrideWithValue(const SilentVoice()),
        systemSoundsProvider.overrideWithValue(const SilentSounds()),
        photoPickerProvider.overrideWithValue(picker),
      ],
      child: const KidsPaintApp(),
    ));
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    return db;
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('a drawing photographed while the phone closed the app comes back to be cleaned up', (tester) async {
    final photo = File('test/assets/paper_drawing.jpg').readAsBytesSync();
    final picker = FakePicker(lostPhoto: (bytes: photo, paper: true));
    await pumpApp(tester, picker);
    final styles = find.byType(StylePickerScreen);
    expect(styles, findsOneWidget);
    expect(tester.widget<StylePickerScreen>(styles).paper, isTrue);
    expect(tester.widget<StylePickerScreen>(styles).photo, photo);
    expect(picker.cleared, greaterThan(0));
    // It goes on onto the canvas, like a drawing just photographed.
    final page = find.byKey(const ValueKey('page'));
    for (var i = 0; i < 200 && page.evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(page, findsOneWidget);
    await unmount(tester);
  });

  testWidgets('nothing lost: the app opens on the town as always', (tester) async {
    await pumpApp(tester, FakePicker());
    expect(find.byType(StylePickerScreen), findsNothing);
    expect(find.bySemanticsLabel(Strings.takePhoto), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('a camera that will not open: the buddy asks for a grown-up', (tester) async {
    await pumpApp(tester, FakePicker(unavailable: true));
    GoRouter.of(tester.element(find.byType(Scaffold).first)).push('/capture');
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text(Strings.captureHint), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(Strings.camera));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(Strings.cameraUnavailable), findsOneWidget);
    await unmount(tester);
  });
}
