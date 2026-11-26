import 'dart:typed_data';

import 'package:go_router/go_router.dart';

import '../core/creatures.dart';
import '../core/places.dart';
import '../features/album/album_screen.dart';
import '../features/album/replay_screen.dart';
import '../features/canvas/canvas_screen.dart';
import '../features/capture/capture_screen.dart';
import '../features/lineart/style_picker_screen.dart';
import '../features/parent/delete_screen.dart';
import '../features/parent/notes_screen.dart';
import '../features/parent/parent_gate.dart';
import '../features/parent/parent_screen.dart';
import '../features/parent/print_screen.dart';
import '../features/parent/privacy_screen.dart';
import '../features/parent/share_screen.dart';
import '../features/scene/scene_screen.dart';
import '../features/send/send_screen.dart';
import '../features/send/sent_screen.dart';
import '../features/town/town_screen.dart';

PlaceKind? _kind(String? name) => name == null ? null : PlaceKind.byName(name);

GoRouter buildRouter() => GoRouter(
      // Always start at the town, whatever page another app asks the phone
      // to open; parent mode only right after the parent gate.
      initialLocation: '/',
      overridePlatformDefaultLocation: true,
      redirect: (_, state) => state.matchedLocation == '/parent' && !ParentPass.take() ? '/' : null,
      routes: [
        // The town map; after sending, ?focus=park (and &grow=park the first time).
        GoRoute(
          path: '/',
          builder: (_, state) => TownScreen(
            key: state.pageKey,
            focus: _kind(state.uri.queryParameters['focus']),
            grow: _kind(state.uri.queryParameters['grow']),
          ),
        ),
        GoRoute(path: '/capture', builder: (_, _) => const CaptureScreen()),
        GoRoute(
          path: '/styles',
          // The photo travels in memory; without it (e.g. after a restart) start over.
          redirect: (_, state) => state.extra is Uint8List ? null : '/capture',
          builder: (_, state) => StylePickerScreen(photo: state.extra! as Uint8List),
        ),
        // A drawing on paper, photographed (0.18): cleaned up, then onto the canvas.
        GoRoute(
          path: '/paper',
          redirect: (_, state) => state.extra is Uint8List ? null : '/capture',
          builder: (_, state) => StylePickerScreen(photo: state.extra! as Uint8List, paper: true),
        ),
        GoRoute(
          path: '/canvas/:id',
          builder: (_, state) => CanvasScreen(artworkId: int.parse(state.pathParameters['id']!)),
        ),
        GoRoute(
          path: '/send/:id',
          builder: (_, state) => SendScreen(artworkId: int.parse(state.pathParameters['id']!)),
        ),
        GoRoute(
          path: '/sent/:id',
          builder: (_, state) => SentScreen(
            artworkId: int.parse(state.pathParameters['id']!),
            kind: PlaceKind.byName(state.uri.queryParameters['kind'] ?? 'home'),
            isNew: state.uri.queryParameters['new'] == '1',
          ),
        ),
        GoRoute(path: '/album', builder: (_, _) => const AlbumScreen()),
        // A picture colored again, as a time-lapse (0.17).
        GoRoute(
          path: '/replay/:id',
          builder: (_, state) => ReplayScreen(artworkId: int.parse(state.pathParameters['id']!)),
        ),
        // Inside the zoo or the aquarium; ?new=<artwork id> welcomes a creature that just moved in.
        GoRoute(
          path: '/scene/:habitat',
          redirect: (_, state) => Habitat.byName(state.pathParameters['habitat']) == null ? '/' : null,
          builder: (_, state) => SceneScreen(
            key: state.pageKey,
            habitat: Habitat.byName(state.pathParameters['habitat'])!,
            arrived: int.tryParse(state.uri.queryParameters['new'] ?? ''),
          ),
        ),
        // Only reached through the parent gate.
        GoRoute(path: '/parent', builder: (_, _) => const ParentScreen()),
        GoRoute(path: '/parent/privacy', builder: (_, _) => const PrivacyScreen()),
        GoRoute(path: '/parent/share', builder: (_, _) => const ShareScreen()),
        GoRoute(path: '/parent/notes', builder: (_, _) => const NotesScreen()),
        GoRoute(path: '/parent/print', builder: (_, _) => const PrintScreen()),
        GoRoute(path: '/parent/delete', builder: (_, _) => const DeleteScreen()),
      ],
    );
