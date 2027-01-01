import 'package:flutter/material.dart';

import '../storage.dart';
import '../theme.dart';
import '../widgets.dart';
import '../xtream_api.dart';
import 'intro_animation.dart';
import 'black_shell.dart';
import 'live_screen.dart';
import 'login_screen.dart';
import 'vod_screen.dart';

/// Logs in, then shows the three big tiles: LIVE, MOVIES, SERIES.
class HomeScreen extends StatefulWidget {
  final XtreamClient client;
  const HomeScreen({super.key, required this.client});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  XtreamAccount? _account;
  String? _error;
  final _liveFocus = FocusNode(debugLabel: 'live-tile');

  @override
  void initState() {
    super.initState();
    introDone.addListener(_focusLive);
    _load();
  }

  @override
  void dispose() {
    introDone.removeListener(_focusLive);
    _liveFocus.dispose();
    super.dispose();
  }

  /// Put the remote on the LIVE tile when the screen is ready.
  void _focusLive() {
    if (!introDone.value || _account == null || !mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _liveFocus.requestFocus();
    });
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      // Log in again every launch: checks the account still works and
      // picks the best live stream format.
      final account = await widget.client.loginOrEarly();
      if (mounted) setState(() => _account = account);
      _focusLive();
    } on XtreamException catch (e) {
      if (e.message.startsWith('Wrong username')) {
        await LoginStorage.clear();
        if (!mounted) return;
        Navigator.of(context).pushReplacement(MaterialPageRoute(
          builder: (_) => const LoginScreen(errorMessage: 'Your login no longer works. Please log in again.'),
        ));
        return;
      }
      if (mounted) setState(() => _error = e.message);
    }
  }

  void _open(Widget screen) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final account = _account;
    if (account == null && Ak.black) {
      // Same logo in the same place, so it doesn't blink after the opening.
      return Scaffold(
        backgroundColor: Ak.bg,
        body: SafeArea(
          child: Column(children: [
            const SizedBox(
              height: 88,
              child: Padding(
                padding: EdgeInsets.only(left: 44),
                child: Align(alignment: Alignment.centerLeft, child: BlackLogo()),
              ),
            ),
            Expanded(child: LoadState(error: _error, onRetry: _load)),
          ]),
        ),
      );
    }
    if (account == null) {
      return Scaffold(body: AkBackground(child: LoadState(error: _error, onRetry: _load)));
    }
    final session = Session(widget.client, account);
    if (Ak.black) return BlackShell(session: session);

    Widget info(String label, String value) => Text.rich(TextSpan(
          text: '$label: ',
          style: TextStyle(color: Ak.muted, fontSize: 17),
          children: [TextSpan(text: value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))],
        ));

    return AkScaffold(
      session: session,
      body: Padding(
        padding: const EdgeInsets.fromLTRB(36, 24, 36, 24),
        child: Column(children: [
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200, maxHeight: 580),
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(
                    child: BigTile(
                      label: 'LIVE',
                      icon: Icons.live_tv_rounded,
                      colors: Ak.live,
                      autofocus: true,
                      focusNode: _liveFocus,
                      onTap: () => _open(LiveScreen(session: session)),
                    ),
                  ),
                  const SizedBox(width: 28),
                  Expanded(
                    child: BigTile(
                      label: 'MOVIES',
                      icon: Icons.play_circle_fill_rounded,
                      colors: Ak.movies,
                      onTap: () => _open(VodScreen(session: session, isSeries: false)),
                    ),
                  ),
                  const SizedBox(width: 28),
                  Expanded(
                    child: BigTile(
                      label: 'SERIES',
                      icon: Icons.video_library_rounded,
                      colors: Ak.series,
                      onTap: () => _open(VodScreen(session: session, isSeries: true)),
                    ),
                  ),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 40),
          Row(children: [
            info('Expiration', account.expiresAt == null ? 'Unlimited' : formatLongDate(account.expiresAt!)),
            const Spacer(),
            info('Logged in as', account.username),
          ]),
        ]),
      ),
    );
  }
}
