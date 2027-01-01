import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';

import 'screens/home_screen.dart';
import 'screens/intro_animation.dart';
import 'screens/login_screen.dart';
import 'storage.dart';
import 'theme.dart';
import 'xtream_api.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  await AkStore.init();
  final saved = await LoginStorage.load();
  if (saved != null) await AkStore.useAccount(saved.server, saved.username);
  final client = saved == null
      ? null
      : (XtreamClient(server: saved.server, username: saved.username, password: saved.password)..loginEarly());
  runApp(AkPlayerApp(client: client));
}

class AkPlayerApp extends StatelessWidget {
  final XtreamClient? client; // null = nobody is logged in yet
  const AkPlayerApp({super.key, this.client});

  @override
  Widget build(BuildContext context) {
    final c = client;
    return ValueListenableBuilder<bool>(
      valueListenable: akBlackTheme,
      builder: (context, black, _) => MaterialApp(
        title: 'AK Player',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          scaffoldBackgroundColor: Ak.bg,
          colorScheme: ColorScheme.fromSeed(
            seedColor: Ak.gold,
            brightness: Brightness.dark,
            primary: Ak.gold,
            surface: Ak.bg,
            onSurface: Colors.white,
          ),
          // Clear highlight so you can see what's selected with a TV remote or keyboard
          focusColor: Colors.white24,
        ),
        builder: (context, child) => black ? _TvSize(child: child!) : child!,
        home: IntroAnimation(
          flyToCorner: c != null,
          next: c == null ? const LoginScreen() : HomeScreen(client: c),
        ),
      ),
    );
  }
}

/// TVs report a small screen (usually 960 wide), which makes everything huge.
/// The Black theme is drawn for 1280 wide and scaled to fit, like the preview.
class _TvSize extends StatelessWidget {
  final Widget child;
  const _TvSize({required this.child});

  static const _width = 1280.0;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final w = mq.size.width;
    if (w < 900 || w >= _width || mq.size.height >= w) return child;
    final scale = w / _width;
    final size = Size(_width, mq.size.height / scale);
    return FittedBox(
      fit: BoxFit.fill,
      child: SizedBox(
        width: size.width,
        height: size.height,
        child: MediaQuery(
          data: mq.copyWith(
            size: size,
            padding: mq.padding / scale,
            viewPadding: mq.viewPadding / scale,
            viewInsets: mq.viewInsets / scale,
            devicePixelRatio: mq.devicePixelRatio * scale,
          ),
          child: child,
        ),
      ),
    );
  }
}
