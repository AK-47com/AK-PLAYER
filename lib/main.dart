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
  runApp(AkPlayerApp(saved: saved));
}

class AkPlayerApp extends StatelessWidget {
  final SavedLogin? saved;
  const AkPlayerApp({super.key, this.saved});

  @override
  Widget build(BuildContext context) {
    final login = saved;
    return MaterialApp(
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
        ),
        // Clear highlight so you can see what's selected with a TV remote or keyboard
        focusColor: Colors.white24,
      ),
      home: IntroAnimation(
        flyToCorner: login != null,
        next: login == null
            ? const LoginScreen()
            : HomeScreen(
                client: XtreamClient(
                  server: login.server,
                  username: login.username,
                  password: login.password,
                ),
              ),
      ),
    );
  }
}
