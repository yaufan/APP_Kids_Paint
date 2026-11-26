import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kids_paint/app/app.dart';
import 'package:kids_paint/app/strings.dart';
import 'package:kids_paint/core/artwork_service.dart';
import 'package:kids_paint/core/db/database.dart';
import 'package:kids_paint/core/providers.dart';
import 'package:kids_paint/core/repositories.dart';
import 'package:kids_paint/core/sounds.dart';
import 'package:kids_paint/core/storage/artwork_store.dart';
import 'package:kids_paint/core/voice.dart';
import 'package:kids_paint/features/canvas/coloring.dart';

/// 2.2.2: a phone held sideways (about 850 × 390 points). Every color can
/// be reached, 「畫好了」 is on the screen, and the places to send to show.
void main() {
  final shotKey = GlobalKey();

  /// Real fonts instead of the test font's boxes, for the screenshots.
  Future<void> loadFonts() async {
    final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '';
    for (final MapEntry(key: family, value: path) in {
      'MaterialIcons': '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      'Huninn': 'assets/fonts/jf-openhuninn-2.1.ttf',
      'Roboto': 'assets/fonts/jf-openhuninn-2.1.ttf',
    }.entries) {
      if (!File(path).existsSync()) continue;
      await (FontLoader(family)..addFont(File(path).readAsBytes().then(ByteData.sublistView))).load();
    }
  }

  /// build/screenshots/phone-landscape/[name].png
  Future<void> shot(WidgetTester tester, String name) async {
    await tester.runAsync(() async {
      final boundary = shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('build/screenshots/phone-landscape/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  testWidgets('sideways phone: the tools scroll, 「畫好了」 stays, the places fit beside Gugu', (tester) async {
    await tester.runAsync(loadFonts);
    tester.view.physicalSize = const Size(2340, 1080);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final store = ArtworkStore(Directory.systemTemp.createTempSync('kp_side'));
    final artworkId = (await tester.runAsync(() async {
      await SettingsRepository(db).setWelcomed();
      final childId = (await ChildRepository(db).ensureDefault()).id;
      final png = await File('assets/pages/elephant.png').readAsBytes();
      // Not a creature's own page: a photo-like page that is sent somewhere.
      return (await ArtworkService(ArtworkRepository(db), store).saveTemplate(childId: childId, template: 'christmas', png: png)).id;
    }))!;
    await tester.pumpWidget(RepaintBoundary(
      key: shotKey,
      child: ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        artworkStoreProvider.overrideWithValue(store),
        clockProvider.overrideWithValue(() => DateTime(2026, 11, 26, 10)),
        systemVoiceProvider.overrideWithValue(const SilentVoice()),
        systemSoundsProvider.overrideWithValue(const SilentSounds()),
      ],
      child: const KidsPaintApp(),
    ),
    ));
    await tester.pump();
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/canvas/$artworkId');
    final page = find.byKey(const ValueKey('page'));
    for (var i = 0; i < 100 && page.evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(page, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));

    bool onScreen(Rect r) => r.top >= 0 && r.left >= 0 && r.bottom <= screen.height + 0.5 && r.right <= screen.width + 0.5;
    final done = find.bySemanticsLabel(Strings.done);

    // Color something first.
    await tester.tap(find.bySemanticsLabel(Strings.bucket));
    await tester.pump(const Duration(milliseconds: 300));
    final rect = tester.getRect(page);
    await tester.tapAt(rect.topLeft + Offset(rect.width * 0.08, rect.height * 0.08));
    await tester.pump(const Duration(milliseconds: 300));

    // The crayon shows its seven pens too; the last color is reached by scrolling.
    await tester.tap(find.bySemanticsLabel(Strings.crayon));
    await tester.pump(const Duration(milliseconds: 300));
    expect(onScreen(tester.getRect(done)), isTrue, reason: '「畫好了」 on the screen: ${tester.getRect(done)} in $screen');
    final last = find.byKey(ValueKey('swatch-${kidPalette.last}'));
    await tester.scrollUntilVisible(last, 60,
        scrollable: find.descendant(of: find.byKey(const ValueKey('tool-column')), matching: find.byType(Scrollable)).first);
    await tester.pump();
    expect(onScreen(tester.getRect(last)), isTrue);
    await tester.tap(last);
    await tester.pump(const Duration(milliseconds: 300));
    await shot(tester, 'canvas_crayon');

    // Send it.
    expect(onScreen(tester.getRect(done)), isTrue);
    await tester.tap(done);
    final cards = find.bySemanticsLabel(RegExp('^寄到'));
    for (var i = 0; i < 400 && cards.evaluate().length < 4; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(cards, findsNWidgets(4));
    for (var i = 0; i < 4; i++) {
      final r = tester.getRect(cards.at(i));
      expect(onScreen(r) && r.height > 80, isTrue, reason: 'a whole place card: $r');
    }
    expect(onScreen(tester.getRect(find.bySemanticsLabel(Strings.morePlaces))), isTrue);
    await tester.pump(const Duration(milliseconds: 600));
    await shot(tester, 'send');

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 100));
  });
}
