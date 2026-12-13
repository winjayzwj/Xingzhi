import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'app/app_state.dart';
import 'app/glisse_app.dart';
import 'android/panda_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final android = defaultTargetPlatform == TargetPlatform.android;
  if (android) {
    const dir = 'assets/android/fonts';
    final rounded = FontLoader('PandaRound')
      ..addFont(rootBundle.load('$dir/PandaRound-Regular.ttf'))
      ..addFont(rootBundle.load('$dir/PandaRound-Medium.ttf'));
    await rounded.load();
    LicenseRegistry.addLicense(() async* {
      yield LicenseEntryWithLineBreaks([
        'Panda Round',
      ], await rootBundle.loadString('$dir/OFL.txt'));
    });
  }
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Noto Serif SC',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  final state = AppState();
  runApp(android ? PandaApp(state: state) : GlisseApp(state: state));
}
