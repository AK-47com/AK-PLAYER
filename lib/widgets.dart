import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/themes_screen.dart';
import 'storage.dart';
import 'theme.dart';
import 'xtream_api.dart';

/// Every logged-in screen: background, header (logo, clock, settings), drawer.
class AkScaffold extends StatelessWidget {
  final Session session;
  final Widget body;
  const AkScaffold({super.key, required this.session, required this.body});

  @override
  Widget build(BuildContext context) {
    if (Ak.black) {
      // Inside the top menu the menu draws everything around it. Pages opened
      // on top (one movie, one series) use the full screen.
      if (context.findAncestorWidgetOfExactType<InShell>() != null) return body;
      return Scaffold(backgroundColor: Ak.bg, body: SafeArea(child: body));
    }
    return Scaffold(
      backgroundColor: Ak.bg,
      endDrawer: SettingsDrawer(session: session),
      body: AkBackground(
        child: SafeArea(
          child: Column(children: [
            const AkHeader(),
            Expanded(child: body),
          ]),
        ),
      ),
    );
  }
}

/// Marks everything shown under the Black theme's top menu.
class InShell extends StatelessWidget {
  final Widget child;
  const InShell({super.key, required this.child});
  @override
  Widget build(BuildContext context) => child;
}

/// The gold square with AK in it.
class AkBadge extends StatelessWidget {
  final double size;
  const AkBadge({super.key, this.size = 46});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: Ak.goldGradient,
          borderRadius: BorderRadius.circular(size * 0.26),
        ),
        child: Text('AK', style: TextStyle(color: Ak.ink, fontSize: size * 0.39, fontWeight: FontWeight.w900)),
      );
}

class AkLogo extends StatelessWidget {
  final double size;
  const AkLogo({super.key, this.size = 46});

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      AkBadge(size: size),
      SizedBox(width: size * 0.26),
      Text('PLAYER',
          style: TextStyle(
              color: Ak.gold, fontSize: size * 0.56, fontWeight: FontWeight.w900, letterSpacing: 4)),
    ]);
  }
}

class AkClock extends StatefulWidget {
  const AkClock({super.key});
  @override
  State<AkClock> createState() => _AkClockState();
}

class _AkClockState extends State<AkClock> {
  late Timer _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => setState(() => _now = DateTime.now()));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text(formatTime(_now), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
      Text(formatDayDate(_now),
          style: TextStyle(fontSize: 14, color: Ak.muted, letterSpacing: 1)),
    ]);
  }
}

class AkHeader extends StatelessWidget {
  const AkHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(36, 22, 36, 8),
      child: Row(children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => Navigator.of(context).popUntil((r) => r.isFirst),
              child: const Padding(padding: EdgeInsets.all(4), child: AkLogo()),
            ),
          ),
        ),
        const AkClock(),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: Material(
              color: Ak.panel.withOpacity(0.8),
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => Scaffold.of(context).openEndDrawer(),
                child: const SizedBox(
                  width: 52,
                  height: 52,
                  child: Icon(Icons.settings_rounded, color: Ak.gold, size: 28, semanticLabel: 'Settings'),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class SettingsDrawer extends StatelessWidget {
  final Session session;
  const SettingsDrawer({super.key, required this.session});

  @override
  Widget build(BuildContext context) {
    final a = session.account;
    Widget line(String label, String value, [Color color = Colors.white]) => Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text.rich(TextSpan(
            text: '$label: ',
            style: TextStyle(color: Ak.muted, fontSize: 14),
            children: [TextSpan(text: value, style: TextStyle(color: color, fontWeight: FontWeight.w700))],
          )),
        );

    return Drawer(
      width: 380,
      backgroundColor: Ak.panelDark,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const Text('Settings', style: TextStyle(color: Ak.gold, fontSize: 24, fontWeight: FontWeight.w900)),
              const Spacer(),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ]),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Ak.panel, borderRadius: BorderRadius.circular(14)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('ACCOUNT',
                    style: TextStyle(color: Ak.gold, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 2)),
                line('Logged in as', a.username),
                line('Status', a.status, a.status.toLowerCase() == 'active' ? const Color(0xFF34D399) : Colors.orange),
                line('Expires', a.expiresAt == null ? 'Unlimited' : formatLongDate(a.expiresAt!)),
                line('Connections', '${a.activeConnections} of ${a.maxConnections} in use'),
                line('App version', kAppVersion),
              ]),
            ),
            const SizedBox(height: 14),
            _DrawerButton(
              icon: Icons.refresh_rounded,
              label: 'Refresh channels, movies and series',
              onTap: () => Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => HomeScreen(client: session.client..clearCache())),
                (_) => false,
              ),
            ),
            const SizedBox(height: 10),
            _DrawerButton(
              icon: Icons.palette_rounded,
              label: 'Themes',
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => ThemesScreen(client: session.client))),
            ),
            const Spacer(),
            SizedBox(
              height: 52,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Ak.danger,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () async {
                  await LoginStorage.clear();
                  if (!context.mounted) return;
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                    (_) => false,
                  );
                },
                child: const Text('LOG OUT', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _DrawerButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _DrawerButton({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Ak.panel,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(children: [
            Icon(icon, color: Ak.gold),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
          ]),
        ),
      ),
    );
  }
}

/// One of the three big home tiles. Lifts up on hover / remote focus.
class BigTile extends StatefulWidget {
  final String label;
  final IconData icon;
  final List<Color> colors;
  final VoidCallback onTap;
  final bool autofocus;
  final FocusNode? focusNode;
  const BigTile({
    super.key,
    required this.label,
    required this.icon,
    required this.colors,
    required this.onTap,
    this.autofocus = false,
    this.focusNode,
  });

  @override
  State<BigTile> createState() => _BigTileState();
}

class _BigTileState extends State<BigTile> {
  bool _lit = false;

  @override
  Widget build(BuildContext context) {
    final glow = widget.colors[widget.colors.length ~/ 2];
    return AnimatedScale(
      scale: _lit ? 1.03 : 1.0,
      duration: const Duration(milliseconds: 180),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: Ak.gradient(widget.colors),
          border: Border.all(color: _lit ? Colors.white : Colors.white24, width: _lit ? 3 : 1),
          boxShadow: [
            BoxShadow(
              color: glow.withOpacity(_lit ? 0.65 : 0.45),
              blurRadius: _lit ? 70 : 60,
              offset: const Offset(0, 20),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            autofocus: widget.autofocus,
            focusNode: widget.focusNode,
            borderRadius: BorderRadius.circular(28),
            onTap: widget.onTap,
            onHover: (v) => setState(() => _lit = v),
            onFocusChange: (v) => setState(() => _lit = v),
            child: Stack(children: [
              // soft shine in the top corner
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.all(Radius.circular(28)),
                    gradient: RadialGradient(
                      center: Alignment(-0.56, -0.76),
                      radius: 0.8,
                      colors: [Color(0x59FFFFFF), Color(0x00FFFFFF)],
                    ),
                  ),
                ),
              ),
              Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(widget.icon, size: 112, color: Colors.white),
                  const SizedBox(height: 18),
                  Text(widget.label,
                      style: const TextStyle(
                        fontSize: 38,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 8,
                        color: Colors.white,
                        shadows: [Shadow(blurRadius: 12, color: Colors.black26)],
                      )),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Left menu inside Live / Movies / Series.
class CategorySidebar extends StatelessWidget {
  final String title;
  final List<Color> accent;
  final String allLabel;
  final List<XCategory> categories;
  final String? selectedId;
  final ValueChanged<String?> onSelect;
  final ValueChanged<String> onSearch;
  final String searchHint;
  final String query; // what is being searched right now, '' = nothing

  const CategorySidebar({
    super.key,
    required this.title,
    required this.accent,
    required this.allLabel,
    required this.categories,
    required this.selectedId,
    required this.onSelect,
    required this.onSearch,
    required this.searchHint,
    required this.query,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 240,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(color: Ak.panel.withOpacity(0.6), borderRadius: BorderRadius.circular(18)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!Ak.black)
          SideItem(
          label: '‹  $title',
          bold: true,
          textColor: accent.last,
          onTap: () => Navigator.of(context).maybePop(),
        ),
        SideItem(
          label: query.isEmpty ? 'Search' : query,
          icon: Icons.search_rounded,
          selected: query.isNotEmpty,
          accent: accent,
          // The keyboard opens only when this is pressed, never just by moving onto it.
          onTap: () async {
            final text = await showTvKeyboard(context, initial: query, label: searchHint, arabic: true);
            if (text != null) onSearch(text.trim());
          },
        ),
        Expanded(
          child: ListView(children: [
            SideItem(
              label: allLabel,
              autofocus: !Ak.black, // in Black the top menu has the remote first
              selected: selectedId == null && query.isEmpty,
              accent: accent,
              onTap: () => onSelect(null),
            ),
            SideItem(
              label: '★  Favorites',
              selected: selectedId == kFavoritesId,
              accent: accent,
              onTap: () => onSelect(kFavoritesId),
            ),
            for (final c in categories)
              SideItem(
                label: c.name,
                selected: selectedId == c.id,
                accent: accent,
                onTap: () => onSelect(c.id),
              ),
          ]),
        ),
      ]),
    );
  }
}

class SideItem extends StatelessWidget {
  final String label;
  final bool selected;
  final bool bold;
  final List<Color>? accent;
  final Color? textColor;
  final VoidCallback onTap;
  final bool autofocus;
  final IconData? icon;
  const SideItem({
    super.key,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.bold = false,
    this.accent,
    this.textColor,
    this.autofocus = false,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: AkFocus(
        onTap: onTap,
        autofocus: autofocus,
        scale: 1.03,
        radius: 10,
        builder: (on) => Container(
          height: Ak.black ? 48 : 44,
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: Ak.black ? (on ? Colors.white : (selected ? const Color(0xFF333333) : null)) : null,
            gradient: !Ak.black && selected && accent != null ? Ak.gradient(accent!) : null,
          ),
          child: Row(children: [
            if (icon != null) ...[Icon(icon, size: 20, color: Ak.black && on ? Colors.black : Colors.white), const SizedBox(width: 10)],
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Ak.black && on ? Colors.black : (textColor ?? Colors.white),
                  fontSize: Ak.black ? 17 : (bold ? 15 : 14),
                  letterSpacing: bold ? 2 : 0,
                  fontWeight: bold || (selected && !Ak.black) ? FontWeight.w800 : (Ak.black ? FontWeight.w500 : FontWeight.w400),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Square logo or poster with a colored fallback when there's no picture.
class CoverImage extends StatelessWidget {
  final String? url;
  final String name;
  final List<Color> colors;
  final double fontSize;
  final BoxFit fit;
  final int cacheWidth; // pictures are shrunk to this many pixels to save memory
  const CoverImage({
    super.key,
    required this.url,
    required this.name,
    required this.colors,
    this.fontSize = 28,
    this.fit = BoxFit.cover,
    this.cacheWidth = 400,
  });

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      decoration: BoxDecoration(gradient: Ak.gradient(colors)),
      alignment: Alignment.center,
      child: Text(initials(name),
          style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w900, color: Colors.white)),
    );
    final u = url;
    if (u == null) return fallback;
    return Image.network(u, fit: fit, cacheWidth: cacheWidth, errorBuilder: (_, __, ___) => fallback);
  }
}

/// Centered spinner or error with a retry button.
class LoadState extends StatelessWidget {
  final String? error;
  final VoidCallback onRetry;
  const LoadState({super.key, required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final e = error;
    if (e == null) return const Center(child: CircularProgressIndicator(color: Ak.gold));
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(e, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        FilledButton(onPressed: onRetry, child: const Text('Try again')),
      ]),
    );
  }
}

/// A text field that works with a TV remote:
/// - pressing the middle (OK / Select) button opens the on-screen keyboard
/// - pressing Up / Down moves to the next item instead of getting stuck
/// Works the same as a normal TextField on phones and laptops.
class TvTextField extends StatefulWidget {
  final TextEditingController? controller;
  final InputDecoration? decoration;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool obscureText;
  final bool autofocus;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;

  const TvTextField({
    super.key,
    this.controller,
    this.decoration,
    this.onChanged,
    this.onSubmitted,
    this.obscureText = false,
    this.autofocus = false,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
  });

  @override
  State<TvTextField> createState() => _TvTextFieldState();
}

class _TvTextFieldState extends State<TvTextField> {
  late final FocusNode _node = FocusNode(onKeyEvent: _onKey);
  TextEditingController? _own;
  TextEditingController get _ctrl => widget.controller ?? (_own ??= TextEditingController());
  bool _open = false;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    // TV remote OK button: open AK Player's own keyboard.
    if (key == LogicalKeyboardKey.select || key == LogicalKeyboardKey.gameButtonA) {
      _openKeyboard();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      node.focusInDirection(TraversalDirection.down);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      node.focusInDirection(TraversalDirection.up);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _openKeyboard() async {
    if (_open) return;
    _open = true;
    final result = await showTvKeyboard(
      context,
      initial: _ctrl.text,
      label: widget.decoration?.labelText ?? widget.decoration?.hintText ?? '',
      obscure: widget.obscureText,
    );
    _open = false;
    if (!mounted) return;
    _node.requestFocus();
    if (result == null) return;
    _ctrl.value = TextEditingValue(text: result, selection: TextSelection.collapsed(offset: result.length));
    widget.onChanged?.call(result);
    // Move to the next box, like pressing "Next" on a normal keyboard.
    if (widget.textInputAction == TextInputAction.next) {
      _node.nextFocus();
    } else if (widget.textInputAction == TextInputAction.done) {
      widget.onSubmitted?.call(result);
    }
  }

  @override
  void dispose() {
    _node.dispose();
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      focusNode: _node,
      controller: _ctrl,
      decoration: widget.decoration,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      obscureText: widget.obscureText,
      autofocus: widget.autofocus,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      autofillHints: widget.autofillHints,
    );
  }
}

/// AK Player's own on-screen keyboard for the TV remote.
/// Arrows move, OK types the key. Returns the text, or null if cancelled with Back.
Future<String?> showTvKeyboard(BuildContext context,
    {required String initial, String label = '', bool obscure = false, bool arabic = false}) {
  return showDialog<String>(
    context: context,
    barrierColor: Colors.black87,
    builder: (_) => _TvKeyboard(initial: initial, label: label, obscure: obscure, arabic: arabic),
  );
}

class _TvKeyboard extends StatefulWidget {
  final String initial;
  final String label;
  final bool obscure;
  final bool arabic; // show the button that switches to Arabic letters
  const _TvKeyboard({required this.initial, required this.label, required this.obscure, required this.arabic});

  @override
  State<_TvKeyboard> createState() => _TvKeyboardState();
}

class _TvKeyboardState extends State<_TvKeyboard> {
  late String _text = widget.initial;
  bool _shift = false;
  bool _ar = false;
  late bool _hide = widget.obscure;

  static const _arabicRows = [
    ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0'],
    ['ض', 'ص', 'ث', 'ق', 'ف', 'غ', 'ع', 'ه', 'خ', 'ح'],
    ['ش', 'س', 'ي', 'ب', 'ل', 'ا', 'ت', 'ن', 'م', 'ك'],
    ['ئ', 'ء', 'ؤ', 'ر', 'ى', 'ة', 'و', 'ز', 'ظ', 'ط'],
    ['ج', 'د', 'ذ', 'أ', 'إ', 'آ', '.', '-', '،', '؟'],
  ];

  static const _rows = [
    ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0'],
    ['q', 'w', 'e', 'r', 't', 'y', 'u', 'i', 'o', 'p'],
    ['a', 's', 'd', 'f', 'g', 'h', 'j', 'k', 'l', '@'],
    ['z', 'x', 'c', 'v', 'b', 'n', 'm', '.', '-', '_'],
    [':', '/', '?', '=', '&', '!', '#', r'$', '%', '*'],
  ];

  void _type(String k) => setState(() => _text += _shift ? k.toUpperCase() : k);

  void _erase() {
    if (_text.isNotEmpty) setState(() => _text = _text.substring(0, _text.length - 1));
  }

  /// Lets you type on a laptop keyboard too.
  KeyEventResult _onHardwareKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    if (e.logicalKey == LogicalKeyboardKey.backspace) {
      _erase();
      return KeyEventResult.handled;
    }
    final c = e.character;
    if (c == null || c.isEmpty || c.codeUnitAt(0) < 32 || c.codeUnitAt(0) == 127) return KeyEventResult.ignored;
    setState(() => _text += c);
    return KeyEventResult.handled;
  }

  Widget _key(String label, VoidCallback onTap, {double width = 54, bool autofocus = false, List<Color>? colors, IconData? icon}) {
    return Padding(
      padding: const EdgeInsets.all(3),
      child: AkFocus(
        radius: 10,
        scale: 1.12,
        autofocus: autofocus,
        onTap: onTap,
        child: Container(
          width: width,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: colors == null ? null : Ak.gradient(colors),
            color: colors == null ? Ak.panel : null,
          ),
          child: icon != null
              ? Icon(icon, size: 22)
              : Text(label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shown = _hide ? '•' * _text.length : _text;
    final rows = _ar ? _arabicRows : _rows;
    return Dialog(
      backgroundColor: Ak.panelDark,
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: _onHardwareKey,
        child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (widget.label.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(widget.label, style: TextStyle(color: Ak.muted)),
            ),
          Container(
            width: 600,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Ak.bg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Ak.gold, width: 2),
            ),
            child: Text(
              shown.isEmpty ? ' ' : shown,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.left,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 12),
          for (var r = 0; r < rows.length; r++)
            Row(mainAxisSize: MainAxisSize.min, children: [
              for (var c = 0; c < rows[r].length; c++)
                _key(_shift ? rows[r][c].toUpperCase() : rows[r][c], () => _type(rows[r][c]),
                    autofocus: r == 1 && c == 0),
            ]),
          Row(mainAxisSize: MainAxisSize.min, children: [
            _key('ABC', () => setState(() => _shift = !_shift), width: 84, colors: _shift ? Ak.series : null),
            if (widget.arabic)
              _key(_ar ? 'English' : 'عربي', () => setState(() {
                    _ar = !_ar;
                    _shift = false;
                  }), width: 84),
            _key('space', () => setState(() => _text += ' '), width: widget.arabic ? 110 : 150),
            _key('', _erase,
                width: 84, icon: Icons.backspace_outlined),
            _key('Clear', () => setState(() => _text = ''), width: 84),
            if (widget.obscure)
              _key('', () => setState(() => _hide = !_hide), width: 60, icon: _hide ? Icons.visibility : Icons.visibility_off),
            _key('Done', () => Navigator.of(context).pop(_text), width: 96, colors: Ak.goldGradient.colors),
          ]),
          const SizedBox(height: 8),
          Text('Arrows to move  •  OK to type  •  Back to cancel', style: TextStyle(color: Ak.dim, fontSize: 12)),
        ]),
      ),
      ),
    );
  }
}

/// Category id used for the "★ Favorites" entry in every sidebar.
const kFavoritesId = '__favorites__';

/// Wraps anything you can select. Whatever the TV remote (or mouse) is on
/// gets a white border and grows a little, so you always know where you are.
class AkFocus extends StatefulWidget {
  final Widget? child;

  /// Use instead of [child] when the look changes while selected. In the Black
  /// theme such items turn white themselves, so no border is drawn.
  final Widget Function(bool selected)? builder;
  final VoidCallback? onTap;
  final double radius;
  final double scale;
  final bool autofocus;
  final FocusNode? focusNode;
  final ValueChanged<bool>? onFocusChange;

  const AkFocus({
    super.key,
    this.child,
    this.builder,
    this.onTap,
    this.radius = 14,
    this.scale = 1.06,
    this.autofocus = false,
    this.focusNode,
    this.onFocusChange,
  });

  @override
  State<AkFocus> createState() => _AkFocusState();
}

class _AkFocusState extends State<AkFocus> {
  bool _focused = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final lit = _focused || _hovered;
    final r = BorderRadius.circular(widget.radius);
    final invert = Ak.black && widget.builder != null;
    return AnimatedScale(
      scale: lit && !Ak.black ? widget.scale : 1.0,
      duration: const Duration(milliseconds: 140),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.radius + 3),
          border: Border.all(color: invert
                  ? Colors.transparent
                  : (_focused ? Colors.white : (_hovered ? Colors.white54 : Colors.transparent)),
              width: 3),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            focusNode: widget.focusNode,
            autofocus: widget.autofocus,
            borderRadius: r,
            focusColor: Colors.transparent,
            hoverColor: Colors.white10,
            onTap: widget.onTap,
            onHover: (v) => setState(() => _hovered = v),
            onFocusChange: (v) {
              setState(() => _focused = v);
              widget.onFocusChange?.call(v);
            },
            child: ClipRRect(borderRadius: r, child: widget.builder?.call(lit) ?? widget.child),
          ),
        ),
      ),
    );
  }
}

/// A rounded button that uses the same white focus highlight.
class AkButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback onTap;
  final List<Color>? colors; // gradient; null = dark button
  final bool autofocus;
  final FocusNode? focusNode;
  final bool small;
  const AkButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.colors,
    this.autofocus = false,
    this.focusNode,
    this.small = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = colors;
    return AkFocus(
      onTap: onTap,
      autofocus: autofocus,
      focusNode: focusNode,
      radius: Ak.black ? 9 : 12,
      scale: 1.05,
      builder: (on) => Container(
        padding: small
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 7)
            : const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        decoration: BoxDecoration(
          gradient: c == null || Ak.black ? null : Ak.gradient(c),
          color: Ak.black ? (on ? Colors.white : const Color(0xFF2B2B2B)) : (c == null ? Ak.panel : null),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, color: Ak.black && on ? Colors.black : Colors.white), const SizedBox(width: 8)],
          Text(label, style: TextStyle(
                  color: Ak.black && on ? Colors.black : Colors.white,
                  fontSize: small ? 14 : (Ak.black ? 17 : null),
                  fontWeight: FontWeight.w800, letterSpacing: small ? 0 : 0.5)),
        ]),
      ),
    );
  }
}

/// Thin progress bar for Continue Watching.
class WatchedBar extends StatelessWidget {
  final double fraction;
  final List<Color> colors;
  const WatchedBar({super.key, required this.fraction, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 5,
      decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(3)),
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: fraction.clamp(0.02, 1.0),
        child: Container(
          decoration: BoxDecoration(gradient: Ak.gradient(Ak.bar(colors)), borderRadius: BorderRadius.circular(3)),
        ),
      ),
    );
  }
}

/// The remote's OK button (and its relatives on keyboards and game controllers).
bool isOkKey(LogicalKeyboardKey k) =>
    k == LogicalKeyboardKey.select ||
    k == LogicalKeyboardKey.enter ||
    k == LogicalKeyboardKey.numpadEnter ||
    k == LogicalKeyboardKey.gameButtonA ||
    k == LogicalKeyboardKey.space;

/// A wide picture of a movie or series. Without one, the whole poster stands on
/// the right over a dark copy of itself, so nobody's head is cut off.
class PosterBackdrop extends StatelessWidget {
  final String? wide;
  final String? cover;
  final String name;
  const PosterBackdrop({super.key, required this.wide, required this.cover, required this.name});

  @override
  Widget build(BuildContext context) {
    final poster = Stack(fit: StackFit.expand, children: [
      CoverImage(url: cover, name: '', colors: Ak.movies),
      const ColoredBox(color: Color(0xB3000000)),
      Align(
        alignment: Alignment.centerRight,
        child: AspectRatio(
          aspectRatio: 2 / 3,
          child: CoverImage(url: cover, name: name, colors: Ak.movies),
        ),
      ),
    ]);
    final w = wide;
    if (w == null) return poster;
    return Stack(fit: StackFit.expand, children: [
      poster,
      Image.network(
        w,
        fit: BoxFit.cover,
        cacheWidth: 1280,
        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
        // Fades in over the poster when it has loaded.
        frameBuilder: (_, child, frame, already) => already
            ? child
            : AnimatedOpacity(
                opacity: frame == null ? 0 : 1, duration: const Duration(milliseconds: 220), child: child),
      ),
    ]);
  }
}

/// Poster with the name and year under it (Movies, Series and Search).
class PosterTile extends StatelessWidget {
  final VodItem item;
  final List<Color> colors;
  final bool favorite;
  const PosterTile({super.key, required this.item, required this.colors, this.favorite = false});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: Stack(children: [
          Positioned.fill(child: CoverImage(url: item.cover, name: item.name, colors: colors)),
          if (favorite)
            const Positioned(
              top: 6,
              right: 6,
              child: Icon(Icons.star_rounded, color: Ak.goldLight, size: 24, shadows: [Shadow(blurRadius: 6)]),
            ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(item.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          if (item.subtitle.isNotEmpty) Text(item.subtitle, style: TextStyle(fontSize: 12, color: Ak.dim)),
        ]),
      ),
    ]);
  }
}

/// Full page of one movie or series in the Black theme: picture on the right,
/// fading to black behind [child].
class BlackDetailPage extends StatelessWidget {
  final VodItem item;
  final TitleDetails? details;
  final Widget child;
  const BlackDetailPage({super.key, required this.item, required this.details, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Positioned.fill(
        child: Align(
          alignment: Alignment.centerRight,
          child: FractionallySizedBox(
            widthFactor: 0.62,
            heightFactor: 1,
            child: PosterBackdrop(wide: details?.backdrop, cover: item.cover, name: item.name),
          ),
        ),
      ),
      const Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(stops: [0.4, 0.85], colors: [Color(0xFF000000), Color(0x33000000)]),
          ),
        ),
      ),
      Positioned.fill(child: child),
    ]);
  }
}

/// "Movie • Action • 2026 • 1h 52m" and the description.
class TitleFacts extends StatelessWidget {
  final String kind;
  final VodItem item;
  final TitleDetails? details;
  final int plotLines;
  const TitleFacts({super.key, required this.kind, required this.item, required this.details, this.plotLines = 5});

  @override
  Widget build(BuildContext context) {
    final d = details;
    final facts = [
      kind,
      d?.genre ?? '',
      (d?.year ?? '').isNotEmpty ? d!.year : item.subtitle,
      d?.length ?? '',
    ].where((x) => x.isNotEmpty).join('  •  ');
    final plot = d?.plot ?? '';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(facts, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      if (plot.isNotEmpty) ...[
        const SizedBox(height: 10),
        Text(plot,
            maxLines: plotLines,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 18, height: 1.35, color: Color(0xFFE2E2E2))),
      ],
    ]);
  }
}

/// Runs [action] after the next picture is drawn, and makes sure one is drawn.
void afterFrame(VoidCallback action) {
  WidgetsBinding.instance.addPostFrameCallback((_) => action());
  WidgetsBinding.instance.ensureVisualUpdate();
}

/// The logo in the Black theme's top left corner.
class BlackLogo extends StatelessWidget {
  const BlackLogo({super.key});

  @override
  Widget build(BuildContext context) => const Row(mainAxisSize: MainAxisSize.min, children: [
        AkBadge(),
        SizedBox(width: 12),
        Text('PLAYER', style: TextStyle(color: Ak.gold, fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 3)),
      ]);
}

/// Video links contain the username and password, so never show one.
String hideLinks(String s) => s.replaceAll(RegExp(r'[a-z]+://\S+', caseSensitive: false), '(link hidden)');
