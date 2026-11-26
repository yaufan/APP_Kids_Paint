import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'repositories.dart';

/// A photo the phone's camera or album gave back, and whether it is a
/// drawing on paper (0.18) rather than a photo to make a page from.
typedef PickedPhoto = ({Uint8List bytes, bool paper});

/// The phone's camera and photo album; tests use a pretend one.
abstract interface class PhotoPicker {
  /// Opens the camera or the album; null when nothing was picked. Throws
  /// [PickerUnavailable] when it cannot open (a camera locked by a parental
  /// control, a tablet without a camera app).
  Future<Uint8List?> pick({required bool camera, required bool paper});

  /// A photo taken while the phone closed the app to make room for the
  /// camera (phones with little memory do): it comes back once, when the
  /// app opens again (Android only). The picker's old copies are deleted
  /// either way.
  Future<PickedPhoto?> lost();

  /// Deletes the copies the picker left in the app's cache.
  Future<void> clearLeftovers();
}

class PickerUnavailable implements Exception {
  const PickerUnavailable();
}

/// Through `image_picker`. The photo is read into memory and the picker's
/// own copies are deleted right away: they keep the photo's metadata (where
/// it was taken), which the app's copy does not (docs/safety-privacy.md).
class SystemPhotoPicker implements PhotoPicker {
  SystemPhotoPicker(this._settings);

  final SettingsRepository _settings;
  final _picker = ImagePicker();

  /// Photos are scaled down on capture; pages are only 1024 px anyway and
  /// full-size photos are slow to decode on low-end phones.
  static const maxPhotoSide = 1600.0;

  @override
  Future<Uint8List?> pick({required bool camera, required bool paper}) async {
    // Remembered in case the phone closes the app while the camera is open.
    await _settings.setPicking(paper ? 'paper' : 'photo');
    XFile? file;
    try {
      file = await _picker.pickImage(
        source: camera ? ImageSource.camera : ImageSource.gallery,
        maxWidth: maxPhotoSide,
        maxHeight: maxPhotoSide,
        imageQuality: 90,
      );
    } on PlatformException {
      throw const PickerUnavailable();
    } finally {
      await _settings.setPicking(null);
    }
    try {
      return await file?.readAsBytes();
    } finally {
      await clearLeftovers();
    }
  }

  @override
  Future<PickedPhoto?> lost() async {
    try {
      if (!Platform.isAndroid) return null;
      final response = await _picker.retrieveLostData();
      final what = await _settings.picking();
      await _settings.setPicking(null);
      final file = response.file;
      if (response.isEmpty || file == null) return null;
      return (bytes: await file.readAsBytes(), paper: what == 'paper');
    } catch (_) {
      return null;
    } finally {
      await clearLeftovers();
    }
  }

  @override
  Future<void> clearLeftovers() async {
    // Only on the phones: a computer running the tests keeps its own files.
    if (!Platform.isAndroid && !Platform.isIOS) return;
    try {
      // Android keeps them in the cache folder, iOS in the temporary one.
      await clearPickerLeftovers([await getTemporaryDirectory(), if (Platform.isIOS) Directory.systemTemp]);
    } catch (_) {
      // No folder to look in (tests): nothing was left there either.
    }
  }
}

final _uuid = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}', caseSensitive: false);
final _uuidOnly = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', caseSensitive: false);
final _image = RegExp(r'\.(jpe?g|png|gif|webp|heic|heif|bmp)$', caseSensitive: false);

/// Deletes what `image_picker` leaves directly in [folders] and returns how
/// many it deleted: on Android the photo taken (`<uuid><number>.jpg`), the
/// copy of one picked from the album (a `<uuid>` folder holding it) and
/// their scaled copies (`scaled_<name>`); on iOS `image_picker_<uuid>.jpg`.
/// Anything else in the folders stays.
Future<int> clearPickerLeftovers(List<Directory> folders) async {
  var deleted = 0;
  for (final dir in folders) {
    if (!await dir.exists()) continue;
    for (final entry in await dir.list(followLinks: false).toList()) {
      final name = p.basename(entry.path);
      try {
        if (entry is File) {
          if (_image.hasMatch(name) && (name.startsWith('scaled_') || name.startsWith('image_picker') || _uuid.hasMatch(name))) {
            await entry.delete();
            deleted++;
          }
        } else if (entry is Directory && _uuidOnly.hasMatch(name)) {
          final inside = await entry.list(recursive: true, followLinks: false).toList();
          if (inside.every((e) => e is File && _image.hasMatch(e.path))) {
            await entry.delete(recursive: true);
            deleted++;
          }
        }
      } on FileSystemException {
        // In use or gone already: the next sweep tries again.
      }
    }
  }
  return deleted;
}
