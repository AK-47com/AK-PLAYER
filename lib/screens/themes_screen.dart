import 'package:flutter/material.dart';

import '../storage.dart';
import '../theme.dart';
import '../widgets.dart';
import '../xtream_api.dart';
import 'home_screen.dart';

/// Pick a theme: two small pictures, OK on one switches to it.
class ThemesScreen extends StatelessWidget {
  final XtreamClient client;
  const ThemesScreen({super.key, required this.client});

  Future<void> _pick(BuildContext context, bool black) async {
    final nav = Navigator.of(context);
    if (black == Ak.black) {
      nav.pop();
      return;
    }
    await AkStore.setBlackTheme(black);
    nav.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => HomeScreen(client: client)), (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Ak.bg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Themes', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 24),
                  Row(children: [
                    Expanded(child: _choice(context, black: true)),
                    const SizedBox(width: 36),
                    Expanded(child: _choice(context, black: false)),
                  ]),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _choice(BuildContext context, {required bool black}) {
    final inUse = black == Ak.black;
    Widget block(Color c, {int flex = 1, double radius = 6}) => Expanded(
          flex: flex,
          child: Container(
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(radius)),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      AkFocus(
        autofocus: inUse,
        onTap: () => _pick(context, black),
        child: AspectRatio(
          aspectRatio: 16 / 10,
          child: Container(
            color: black ? const Color(0xFF0A0A0A) : const Color(0xFF0B1F4A),
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const AkBadge(size: 30),
              const SizedBox(height: 18),
              Expanded(
                child: Row(children: [
                  if (black) ...[
                    block(const Color(0xFF8A2B1A), flex: 5),
                    block(const Color(0xFF3C6E8F), flex: 2),
                    block(const Color(0xFF1F5D57), flex: 2),
                  ] else ...[
                    block(const Color(0xFFFF4D4D), radius: 12),
                    block(const Color(0xFF7C3AED), radius: 12),
                    block(const Color(0xFF00B4D8), radius: 12),
                  ],
                ]),
              ),
            ]),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Text(black ? 'Black' : 'Classic', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        const Spacer(),
        if (inUse) Text('In use', style: TextStyle(fontSize: 18, color: Ak.muted)),
      ]),
    ]);
  }
}
