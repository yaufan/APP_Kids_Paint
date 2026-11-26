import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kids_paint/features/parent/parent_gate.dart';

/// No pages opened by other apps, parent mode only through the gate
/// (docs/safety-privacy.md).
void main() {
  test('the app takes no links from other apps and asks for no network', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, isNot(contains('android.permission.INTERNET')));
    expect(manifest, contains('android:name="flutter_deeplinking_enabled" android:value="false"'));
    expect(File('ios/Runner/Info.plist').readAsStringSync(), contains('<key>FlutterDeepLinkingEnabled</key>\n\t<false/>'));
    expect(File('lib/app/router.dart').readAsStringSync(), contains('overridePlatformDefaultLocation: true'));
  });

  test('the phone\'s speech engine can be found on Android 11 and later', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, matches(RegExp(r'<queries>[\s\S]*android\.intent\.action\.TTS_SERVICE[\s\S]*</queries>')));
    // No other app is offered from the town name box (2.2.2).
    expect(manifest, isNot(contains('android.intent.action.PROCESS_TEXT')));
  });

  test('nothing goes to a phone backup or a new phone: it all stays on this phone', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, contains('android:allowBackup="false"'));
    expect(manifest, contains('android:fullBackupContent="false"'));
    expect(manifest, contains('android:dataExtractionRules="@xml/data_extraction_rules"'));
    final rules = File('android/app/src/main/res/xml/data_extraction_rules.xml').readAsStringSync();
    for (final part in ['cloud-backup', 'device-transfer']) {
      final section = RegExp('<$part>([\\s\\S]*?)</$part>').firstMatch(rules)?.group(1) ?? '';
      for (final domain in ['root', 'file', 'database', 'sharedpref', 'external']) {
        expect(section, contains('<exclude domain="$domain" path="." />'), reason: '$part $domain');
      }
      expect(section, isNot(contains('<include')));
    }
  });

  test('the built app is checked for camera, microphone, contacts and photo permissions too', () {
    for (final workflow in ['../.github/workflows/app.yml', '../.github/workflows/release.yml']) {
      final check = RegExp(r"grep -E '([^']+)' permissions\.txt").firstMatch(File(workflow).readAsStringSync())!.group(1)!.split('|');
      expect(check, containsAll(['INTERNET', 'LOCATION', 'AD_ID', 'CAMERA', 'RECORD_AUDIO', 'READ_CONTACTS', 'READ_MEDIA_', 'READ_EXTERNAL_STORAGE']),
          reason: workflow);
      // Saving to the album on old phones is allowed.
      expect(check.any('android.permission.WRITE_EXTERNAL_STORAGE'.contains), isFalse);
    }
  });

  test('a right answer at the gate opens parent mode once', () {
    expect(ParentPass.take(), isFalse);
    ParentPass.grant();
    expect(ParentPass.take(), isTrue);
    expect(ParentPass.take(), isFalse, reason: 'used up');
  });
}
