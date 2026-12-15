import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

/// Opening animation (about 2.6 seconds, any button or tap skips it):
/// 1. "Abdalla Kafafi" appears in the middle.
/// 2. Every letter except the A and the K fades and shrinks away, so A and K slide together.
/// 3. The gold AK badge forms around them.
/// 4. The badge flies to the top-left corner where the logo sits, while the app fades in.
/// Becomes true when the opening animation has finished (or was skipped),
/// so screens underneath know they can take the remote's focus.
final introDone = ValueNotifier<bool>(false);

class IntroAnimation extends StatefulWidget {
  final Widget next;
  final bool flyToCorner; // false on the login screen (logo is centered there)
  const IntroAnimation({super.key, required this.next, this.flyToCorner = true});

  @override
  State<IntroAnimation> createState() => _IntroAnimationState();
}

class _IntroAnimationState extends State<IntroAnimation> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        HardwareKeyboard.instance.removeHandler(_onKey);
        WidgetsBinding.instance.addPostFrameCallback((_) => introDone.value = true);
      }
    });

  @override
  void initState() {
    super.initState();
    // While the animation plays, any remote button just skips it
    // (and doesn't click anything on the screen underneath).
    HardwareKeyboard.instance.addHandler(_onKey);
    _c.forward();
  }

  bool _onKey(KeyEvent e) {
    if (!_c.isAnimating) return false;
    if (e is KeyDownEvent) _skip();
    return true;
  }

  // badge sizes: big in the middle, 46 px in the header (same as AkLogo)
  static const _big = 118.0;
  static const _small = 46.0;
  // where the header logo's badge sits (AkHeader padding 36 + InkWell padding 4, top 22 + 4)
  static const _cornerLeft = 40.0;
  static const _cornerTop = 26.0;

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _c.dispose();
    super.dispose();
  }

  void _skip() {
    if (_c.isAnimating) _c.value = 1;
  }

  double _phase(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          final appear = Curves.easeOut.transform(_phase(t, 0.0, 0.18));
          final squeeze = Curves.easeInOutCubic.transform(_phase(t, 0.22, 0.46));
          final badge = Curves.easeOut.transform(_phase(t, 0.44, 0.62));
          final fly = Curves.easeInOutCubic.transform(_phase(t, 0.68, 0.96));
          final done = t >= 1.0;

          return Stack(children: [
            // the app underneath fades in during the fly phase
            Positioned.fill(
              child: Opacity(
                opacity: done ? 1 : fly,
                child: IgnorePointer(ignoring: !done, child: widget.next),
              ),
            ),
            if (!done)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _skip,
                  child: Opacity(
                    opacity: 1 - fly, // dark backdrop fades away
                    child: const ColoredBox(color: Ak.bg),
                  ),
                ),
              ),
            if (!done)
              LayoutBuilder(builder: (context, box) {
                final center = Offset(box.maxWidth / 2, box.maxHeight / 2);
                final corner = widget.flyToCorner
                    ? const Offset(_cornerLeft + _small / 2, _cornerTop + _small / 2)
                    : center;
                final pos = Offset.lerp(center, corner, fly)!;
                final scale = widget.flyToCorner ? 1 + (_small / _big - 1) * fly : 1.0;
                final fadeOut = widget.flyToCorner ? 1.0 : 1 - fly;
                return Stack(children: [
                  Positioned(
                    left: pos.dx - 400,
                    top: pos.dy - _big / 2,
                    width: 800,
                    height: _big,
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: appear * fadeOut,
                        child: Transform.scale(
                          scale: scale * (0.92 + 0.08 * appear),
                          child: Center(child: _word(squeeze, badge)),
                        ),
                      ),
                    ),
                  ),
                ]);
              }),
          ]);
        },
      ),
    );
  }

  /// "A" + "bdalla " + "K" + "afafi": the middle parts shrink to nothing,
  /// so A and K meet in the middle, then the gold badge appears around them.
  Widget _word(double squeeze, double badge) {
    const style = TextStyle(fontSize: 46, fontWeight: FontWeight.w900, letterSpacing: 1, height: 1);
    final letterColor = Color.lerp(Colors.white, Ak.bg, badge)!;

    Widget vanish(String s) => ClipRect(
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: 1 - squeeze,
            child: Opacity(opacity: (1 - squeeze * 1.6).clamp(0.0, 1.0), child: Text(s, style: style.copyWith(color: Colors.white))),
          ),
        );

    final word = Row(mainAxisSize: MainAxisSize.min, children: [
      Text('A', style: style.copyWith(color: letterColor)),
      vanish('bdalla '),
      Text('K', style: style.copyWith(color: letterColor)),
      vanish('afafi'),
    ]);

    return SizedBox(
      width: _big + 400 * (1 - squeeze),
      height: _big,
      child: Stack(alignment: Alignment.center, children: [
        Opacity(
          opacity: badge,
          child: Transform.scale(
            scale: 0.6 + 0.4 * badge,
            child: Container(
              width: _big,
              height: _big,
              decoration: BoxDecoration(
                gradient: Ak.goldGradient,
                borderRadius: BorderRadius.circular(_big * 0.26),
                boxShadow: [BoxShadow(color: Ak.gold.withOpacity(0.5 * badge), blurRadius: 40)],
              ),
            ),
          ),
        ),
        word,
      ]),
    );
  }
}
