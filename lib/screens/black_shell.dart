import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../storage.dart';
import '../theme.dart';
import '../widgets.dart';
import '../xtream_api.dart';
import 'black_home.dart';
import 'home_rows_screen.dart';
import 'home_screen.dart';
import 'intro_animation.dart';
import 'live_screen.dart';
import 'login_screen.dart';
import 'search_screen.dart';
import 'themes_screen.dart';
import 'vod_screen.dart';

/// The Black theme: gold logo, top menu, and the chosen page under it.
///
/// Remote: Left / Right move in the menu, Down goes into the page,
/// Up from the top of a page (or Back) returns to the menu.
class BlackShell extends StatefulWidget {
  final Session session;
  const BlackShell({super.key, required this.session});

  @override
  State<BlackShell> createState() => _BlackShellState();
}

class _BlackShellState extends State<BlackShell> {
  static const _names = ['Search', 'Home', 'Live', 'Movies', 'Series', 'AK PLAYER'];
  static const _home = 1;

  final _tabNodes = [for (final n in _names) FocusNode(debugLabel: 'tab-$n')];
  final _homeNode = FocusNode(debugLabel: 'black-home');
  final _page = FocusScopeNode(debugLabel: 'page');
  int _tab = _home; // the page that is open
  Timer? _switchTimer;

  @override
  void initState() {
    super.initState();
    for (final n in _tabNodes) {
      n.addListener(_repaint);
    }
    introDone.addListener(_start);
    _start();
  }

  @override
  void dispose() {
    introDone.removeListener(_start);
    _switchTimer?.cancel();
    for (final n in _tabNodes) {
      n.dispose();
    }
    _homeNode.dispose();
    _page.dispose();
    super.dispose();
  }

  void _repaint() {
    if (mounted) setState(() {});
  }

  /// When the opening is over, the remote starts on the first picture.
  void _start() {
    if (!introDone.value) return;
    afterFrame(() {
      if (mounted && _tab == _home) _homeNode.requestFocus();
    });
  }

  void _show(int tab) {
    _switchTimer?.cancel();
    if (tab != _tab) setState(() => _tab = tab);
  }

  void _toMenu() => _tabNodes[_tab].requestFocus();

  void _intoPage(int tab) {
    _show(tab);
    afterFrame(() {
      if (!mounted) return;
      if (tab == _home) {
        _homeNode.requestFocus();
        return;
      }
      final last = _page.focusedChild;
      if (last != null) {
        last.requestFocus();
        return;
      }
      // First visit: the item at the top left of the page.
      final items = _page.traversalDescendants.where((n) => n.context != null && !n.rect.isEmpty).toList()
        ..sort((a, b) {
          final x = a.rect.left.compareTo(b.rect.left);
          return x != 0 ? x : a.rect.top.compareTo(b.rect.top);
        });
      if (items.isEmpty) return; // still loading
      // Live, Movies and Series: start on "All", just under Search.
      final skipSearch = tab >= 2 && tab <= 4 && items.length > 1;
      items[skipSearch ? 1 : 0].requestFocus();
    });
  }

  KeyEventResult _onTabKey(int i, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.arrowRight) {
      final to = (i + (k == LogicalKeyboardKey.arrowLeft ? -1 : 1)).clamp(0, _names.length - 1).toInt();
      _tabNodes[to].requestFocus();
      // Open the page after a short stop, so passing over a tab doesn't load it.
      _switchTimer?.cancel();
      _switchTimer = Timer(const Duration(milliseconds: 220), () {
        if (mounted) _show(to);
      });
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowDown || isOkKey(k)) {
      if (e is KeyDownEvent) _intoPage(i);
      return KeyEventResult.handled;
    }
    return k == LogicalKeyboardKey.arrowUp ? KeyEventResult.handled : KeyEventResult.ignored;
  }

  /// Up inside a page: move up, or go to the menu when nothing is above.
  KeyEventResult _onPageKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    if (e.logicalKey != LogicalKeyboardKey.arrowUp) return KeyEventResult.ignored;
    final now = FocusManager.instance.primaryFocus;
    final moved = now != null && now.focusInDirection(TraversalDirection.up);
    if (!moved && e is KeyDownEvent) _toMenu();
    return KeyEventResult.handled;
  }

  void _back() {
    if (_page.hasFocus) {
      _toMenu();
    } else if (_tab != _home) {
      _show(_home);
      _tabNodes[_home].requestFocus();
    } else {
      SystemNavigator.pop(); // leaves the app
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: Ak.bg,
        body: SafeArea(
          child: Column(children: [
            SizedBox(height: 88, child: _menu()),
            Expanded(
              child: InShell(
                child: FocusScope(
                  node: _page,
                  onKeyEvent: _onPageKey,
                  child: KeyedSubtree(key: ValueKey(_tab), child: _pageFor(_tab)),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _pageFor(int tab) {
    final s = widget.session;
    switch (tab) {
      case 0:
        return SearchBody(session: s);
      case 2:
        return LiveScreen(session: s);
      case 3:
        return VodScreen(session: s, isSeries: false);
      case 4:
        return VodScreen(session: s, isSeries: true);
      case 5:
        return _AccountBody(session: s);
      default:
        return BlackHome(session: s, focusNode: _homeNode, onLeaveUp: _toMenu);
    }
  }

  Widget _menu() {
    return LayoutBuilder(builder: (context, box) {
      final roomy = box.maxWidth >= 1000;
      final tabs = Row(mainAxisSize: MainAxisSize.min, children: [for (var i = 0; i < _names.length; i++) _tabButton(i)]);
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: roomy ? 44 : 14),
        child: Row(children: [
          if (roomy)
            const SizedBox(width: 200, child: Align(alignment: Alignment.centerLeft, child: BlackLogo()))
          else
            const Padding(padding: EdgeInsets.only(right: 8), child: AkBadge(size: 38)),
          Expanded(
            child: roomy ? Center(child: tabs) : SingleChildScrollView(scrollDirection: Axis.horizontal, child: tabs),
          ),
          if (roomy) const SizedBox(width: 200, child: Align(alignment: Alignment.centerRight, child: _SmallClock())),
        ]),
      );
    });
  }

  Widget _tabButton(int i) {
    final on = _tabNodes[i].hasFocus;
    final fg = on ? Colors.black : Colors.white;
    return Focus(
      focusNode: _tabNodes[i],
      onKeyEvent: (_, e) => _onTabKey(i, e),
      child: GestureDetector(
        onTap: () {
          _tabNodes[i].requestFocus();
          _show(i);
        },
        child: Container(
          height: 46,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? Colors.white : (_tab == i ? const Color(0xFF333333) : Colors.transparent),
            borderRadius: BorderRadius.circular(23),
          ),
          child: i == 0
              ? Icon(Icons.search_rounded, color: fg, size: 26, semanticLabel: 'Search')
              : Text(_names[i], style: TextStyle(color: fg, fontSize: 19, fontWeight: FontWeight.w500)),
        ),
      ),
    );
  }
}

class _SmallClock extends StatefulWidget {
  const _SmallClock();
  @override
  State<_SmallClock> createState() => _SmallClockState();
}

class _SmallClockState extends State<_SmallClock> {
  late final Timer _timer = Timer.periodic(const Duration(seconds: 15), (_) => setState(() {}));

  @override
  void initState() {
    super.initState();
    _timer.isActive; // starts the clock
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Text(formatTime(DateTime.now()), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w500));
}

/// The AK PLAYER page: settings on the left, account on the right.
class _AccountBody extends StatelessWidget {
  final Session session;
  const _AccountBody({required this.session});

  @override
  Widget build(BuildContext context) {
    final a = session.account;
    void replace(Widget screen) => Navigator.of(context)
        .pushAndRemoveUntil(MaterialPageRoute(builder: (_) => screen), (_) => false);

    Widget setting(String name, String value, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: AkFocus(
            radius: 10,
            onTap: onTap,
            builder: (on) {
              final style = TextStyle(color: on ? Colors.black : Colors.white, fontSize: 19, fontWeight: FontWeight.w500);
              return Container(
                height: 60,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                color: on ? Colors.white : Ak.panelDark,
                child: Row(children: [Text(name, style: style), const Spacer(), Text(value, style: style)]),
              );
            },
          ),
        );

    Widget line(String name, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 15),
          child: Row(children: [
            Text(name, style: TextStyle(color: Ak.muted, fontSize: 19)),
            const SizedBox(width: 16),
            Expanded(
              child: Text(value,
                  textAlign: TextAlign.right, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 19)),
            ),
          ]),
        );

    const title = TextStyle(fontSize: 26, fontWeight: FontWeight.w700);
    final settings = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Padding(padding: EdgeInsets.only(left: 3), child: Text('Settings', style: title)),
      const SizedBox(height: 16),
      setting('Themes', 'Black', () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => ThemesScreen(client: session.client)))),
      setting('Home rows', '', () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => HomeRowsScreen(client: session.client)))),
      setting('Refresh channels and movies', '', () => replace(HomeScreen(client: session.client..clearCache()))),
      setting('Play opening again', '', () {
        introDone.value = false;
        replace(IntroAnimation(next: HomeScreen(client: session.client)));
      }),
      setting('Log out', '', () async {
        final choice = await _askLogOut(context);
        if (choice == null) return;
        if (choice == _LogOut.erase) await AkStore.eraseAccount();
        session.client.clearCache();
        await LoginStorage.clear();
        if (context.mounted) replace(const LoginScreen());
      }),
    ]);
    final account = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('Account', style: title),
      const SizedBox(height: 19),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
        decoration: BoxDecoration(color: Ak.panelDark, borderRadius: BorderRadius.circular(12)),
        child: Column(children: [
          line('User', a.username),
          line('Status', a.status),
          line('Expiration', a.expiresAt == null ? 'Unlimited' : formatLongDate(a.expiresAt!)),
          line('Connections', '${a.activeConnections} of ${a.maxConnections} in use'),
          line('Server connection', session.client.isEncrypted ? 'Protected (https)' : 'Not protected (http)'),
          line('Version', kAppVersion),
        ]),
      ),
    ]);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: LayoutBuilder(builder: (context, box) {
            if (box.maxWidth < 700) {
              return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [settings, const SizedBox(height: 24), account]);
            }
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: settings),
              const SizedBox(width: 40),
              Expanded(child: account),
            ]);
          }),
        ),
      ),
    );
  }
}

enum _LogOut { keep, erase }

Future<_LogOut?> _askLogOut(BuildContext context) => showDialog<_LogOut>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Ak.panelDark,
        title: const Text('Log out?'),
        content: const Text('Your favorites and progress can stay on this TV for next time, or be erased.'),
        actions: [
          AkButton(label: 'Cancel', autofocus: true, onTap: () => Navigator.of(ctx).pop()),
          AkButton(label: 'Log out', onTap: () => Navigator.of(ctx).pop(_LogOut.keep)),
          AkButton(label: 'Log out and erase', onTap: () => Navigator.of(ctx).pop(_LogOut.erase)),
        ],
      ),
    );
