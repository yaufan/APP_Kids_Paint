import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/providers.dart';
import '../features/rest/rest_curtain.dart';
import 'router.dart';
import 'strings.dart';
import 'theme.dart';

class KidsPaintApp extends ConsumerStatefulWidget {
  const KidsPaintApp({super.key});

  @override
  ConsumerState<KidsPaintApp> createState() => _KidsPaintAppState();
}

class _KidsPaintAppState extends ConsumerState<KidsPaintApp> {
  final GoRouter _router = buildRouter();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _recoverPhoto());
  }

  /// A photo taken while the phone closed the app to make room for the
  /// camera (2.2.2): the child goes on with it instead of losing it. Old
  /// copies the picker left behind are deleted too.
  Future<void> _recoverPhoto() async {
    final photo = await ref.read(photoPickerProvider).lost();
    if (photo == null || !mounted) return;
    _router.push(photo.paper ? '/paper' : '/styles', extra: photo.bytes);
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: Strings.appName,
      debugShowCheckedModeBanner: false,
      theme: KidTheme.light(),
      locale: const Locale('zh', 'TW'),
      supportedLocales: const [Locale('zh', 'TW')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: _router,
      builder: (context, child) => RestCurtain(router: _router, child: child!),
    );
  }
}
