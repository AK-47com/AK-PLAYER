import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';
import '../widgets.dart';

/// Becomes true when the opening has finished (or was skipped), so the screens
/// underneath know they can take the remote.
final introDone = ValueNotifier<bool>(false);

/// The opening, about 1.6 seconds; any button or tap skips it:
/// the gold logo fades in on black, waits a moment, then glides to its place in
/// the top left corner. The app itself is only built at the end, so nothing
/// else is working while the logo moves.
class IntroAnimation extends StatefulWidget {
  final Widget next;
  final bool flyToCorner; // false on the login screen: the logo just fades away
  const IntroAnimation({super.key, required this.next, this.flyToCorner = true});

  @override
  State<IntroAnimation> createState() => _IntroAnimationState();
}

class _IntroAnimationState extends State<IntroAnimation> with SingleTickerProviderStateMixin {
  static const _big = 124.0;
  static const _small = 46.0;

  bool _done = false;

  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..addStatusListener(_onStatus);

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
    // Start after the first picture is on the screen, so the start isn't cut off.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _c.dispose();
    super.dispose();
  }

  void _onStatus(AnimationStatus s) {
    if (s != AnimationStatus.completed || _done) return;
    HardwareKeyboard.instance.removeHandler(_onKey);
    setState(() => _done = true);
    WidgetsBinding.instance.addPostFrameCallback((_) => introDone.value = true);
  }

  /// While the opening plays, any button skips it and does nothing else.
  bool _onKey(KeyEvent e) {
    if (_done) return false;
    if (e is KeyDownEvent) _skip();
    return true;
  }

  void _skip() {
    if (_c.isAnimating) _c.value = 1;
  }

  static double _part(double t, double from, double to, Curve curve) =>
      curve.transform(((t - from) / (to - from)).clamp(0.0, 1.0).toDouble());

  @override
  Widget build(BuildContext context) {
    if (_done) return widget.next;
    // Where the logo sits in the header of each theme.
    final corner = Ak.black ? const Offset(44, 21) : const Offset(40, 26);
    return Material(
      color: Ak.bg,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _skip,
        child: LayoutBuilder(builder: (context, box) {
          final middle = Offset(box.maxWidth / 2, box.maxHeight / 2);
          final end = widget.flyToCorner ? corner + const Offset(_small / 2, _small / 2) : middle;
          return AnimatedBuilder(
            animation: _c,
            // Drawn once, then only moved and scaled.
            child: const RepaintBoundary(child: AkBadge(size: _big)),
            builder: (context, logo) {
              final t = _c.value;
              final appear = _part(t, 0, 0.28, Curves.easeOut);
              final glide = _part(t, 0.52, 1, Curves.easeInOutCubic);
              final at = Offset.lerp(middle, end, glide)!;
              final size = widget.flyToCorner ? 1 + (_small / _big - 1) * glide : 1.0;
              return Stack(children: [
                Positioned(
                  left: at.dx - _big / 2,
                  top: at.dy - _big / 2,
                  width: _big,
                  height: _big,
                  child: Opacity(
                    opacity: widget.flyToCorner ? appear : appear * (1 - glide),
                    child: Transform.scale(scale: (0.92 + 0.08 * appear) * size, child: logo),
                  ),
                ),
              ]);
            },
          );
        }),
      ),
    );
  }
}
