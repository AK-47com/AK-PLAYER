import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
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

class AkLogo extends StatelessWidget {
  final double size;
  const AkLogo({super.key, this.size = 46});

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: Ak.goldGradient,
          borderRadius: BorderRadius.circular(size * 0.26),
        ),
        child: Text('AK',
            style: TextStyle(color: Ak.bg, fontSize: size * 0.39, fontWeight: FontWeight.w900)),
      ),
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
          style: const TextStyle(fontSize: 14, color: Ak.muted, letterSpacing: 1)),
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
            style: const TextStyle(color: Ak.muted, fontSize: 14),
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
              ]),
            ),
            const SizedBox(height: 14),
            _DrawerButton(
              icon: Icons.refresh_rounded,
              label: 'Refresh channels, movies and series',
              onTap: () => Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => HomeScreen(client: session.client)),
                (_) => false,
              ),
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
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 240,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(color: Ak.panel.withOpacity(0.6), borderRadius: BorderRadius.circular(18)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SideItem(
          label: '‹  $title',
          bold: true,
          textColor: accent.last,
          onTap: () => Navigator.of(context).maybePop(),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
          child: TvTextField(
            onChanged: onSearch,
            decoration: InputDecoration(
              hintText: searchHint,
              prefixIcon: const Icon(Icons.search_rounded),
              isDense: true,
              filled: true,
              fillColor: Ak.bg,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ),
        Expanded(
          child: ListView(children: [
            SideItem(
              label: allLabel,
              selected: selectedId == null,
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
  const SideItem({
    super.key,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.bold = false,
    this.accent,
    this.textColor,
    this.autofocus = false,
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
        child: Container(
          height: 44,
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            gradient: selected && accent != null ? Ak.gradient(accent!) : null,
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: textColor ?? Colors.white,
              fontSize: bold ? 15 : 14,
              letterSpacing: bold ? 2 : 0,
              fontWeight: bold || selected ? FontWeight.w800 : FontWeight.w400,
            ),
          ),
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
  const CoverImage({
    super.key,
    required this.url,
    required this.name,
    required this.colors,
    this.fontSize = 28,
    this.fit = BoxFit.cover,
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
    return Image.network(u, fit: fit, errorBuilder: (_, __, ___) => fallback);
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

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.select || key == LogicalKeyboardKey.gameButtonA) {
      SystemChannels.textInput.invokeMethod('TextInput.show');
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

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      focusNode: _node,
      controller: widget.controller,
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

/// Category id used for the "★ Favorites" entry in every sidebar.
const kFavoritesId = '__favorites__';

/// Wraps anything you can select. Whatever the TV remote (or mouse) is on
/// gets a thick white border, grows a little and glows, so you always
/// know where you are.
class AkFocus extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double radius;
  final double scale;
  final bool autofocus;
  final FocusNode? focusNode;
  final ValueChanged<bool>? onFocusChange;

  const AkFocus({
    super.key,
    required this.child,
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
    return AnimatedScale(
      scale: lit ? widget.scale : 1.0,
      duration: const Duration(milliseconds: 140),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.radius + 3),
          border: Border.all(color: _focused ? Colors.white : (_hovered ? Colors.white54 : Colors.transparent), width: 3),
          boxShadow: _focused
              ? const [BoxShadow(color: Color(0x80FFFFFF), blurRadius: 22, spreadRadius: 1)]
              : const [],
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
            child: ClipRRect(borderRadius: r, child: widget.child),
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
  const AkButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.colors,
    this.autofocus = false,
    this.focusNode,
  });

  @override
  Widget build(BuildContext context) {
    final c = colors;
    return AkFocus(
      onTap: onTap,
      autofocus: autofocus,
      focusNode: focusNode,
      radius: 12,
      scale: 1.05,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        decoration: BoxDecoration(
          gradient: c == null ? null : Ak.gradient(c),
          color: c == null ? Ak.panel : null,
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, color: Colors.white), const SizedBox(width: 8)],
          Text(label, style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.5)),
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
          decoration: BoxDecoration(gradient: Ak.gradient(colors), borderRadius: BorderRadius.circular(3)),
        ),
      ),
    );
  }
}
