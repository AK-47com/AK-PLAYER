import 'package:flutter/material.dart';

/// Shown on the login screen and in Settings so you can tell which version is installed.
const kAppVersion = 'v0.5.0';

/// Which theme is on. true = Black (new), false = Classic (the blue one).
final akBlackTheme = ValueNotifier<bool>(true);

/// AK Player colors. Most of them change with the theme.
class Ak {
  static bool get black => akBlackTheme.value;
  static Color _c(int dark, int classic) => Color(black ? dark : classic);

  static Color get bg => _c(0xFF000000, 0xFF070B17);
  static Color get panel => _c(0xFF262626, 0xFF16325C);
  static Color get panelDark => _c(0xFF161616, 0xFF0F2547);
  static Color get muted => _c(0xFFB3B3B3, 0xFFB8C6DB);
  static Color get dim => _c(0xFF9A9A9A, 0xFF8FA3C0);

  /// Highlighted words: plain white in Black, gold in Classic.
  static Color get hi => _c(0xFFFFFFFF, 0xFFFFD24D);

  static const ink = Color(0xFF0B0B0B); // dark letters on gold
  static const gold = Color(0xFFF5B700);
  static const goldLight = Color(0xFFFFD24D);
  static const goldDark = Color(0xFFE08A00);
  static const danger = Color(0xFFBE123C);

  static const _grey = [Color(0xFF333333), Color(0xFF333333), Color(0xFF333333)];
  static List<Color> get live =>
      black ? _grey : const [Color(0xFFFF0080), Color(0xFFFF4D4D), Color(0xFFFF8C00)];
  static List<Color> get movies =>
      black ? _grey : const [Color(0xFFC026D3), Color(0xFF7C3AED), Color(0xFF3B82F6)];
  static List<Color> get series =>
      black ? _grey : const [Color(0xFF00DFD8), Color(0xFF00B4D8), Color(0xFF007CF0)];
  static List<List<Color>> get all => [live, movies, series];

  /// Progress bars: gold in Black, the section's color in Classic.
  static List<Color> bar(List<Color> classic) => black ? const [gold, gold] : classic;

  static const goldGradient = LinearGradient(
    colors: [goldLight, goldDark],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static LinearGradient gradient(List<Color> c) =>
      LinearGradient(colors: c, begin: Alignment.topLeft, end: Alignment.bottomRight);
}

const _weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _months = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December'
];

String formatTime(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final m = d.minute.toString().padLeft(2, '0');
  return '$h:$m ${d.hour < 12 ? 'AM' : 'PM'}';
}

String formatLongDate(DateTime d) => '${_months[d.month - 1]} ${d.day}, ${d.year}';

String formatDayDate(DateTime d) => '${_weekdays[d.weekday - 1]}, ${formatLongDate(d)}';

String initials(String s) {
  final words = s.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  return words.map((w) => w[0]).take(2).join().toUpperCase();
}

/// Dark background with soft pink and blue light in the corners.
class AkBackground extends StatelessWidget {
  final Widget child;
  const AkBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    if (Ak.black) return ColoredBox(color: Ak.bg, child: child);
    return Container(
      color: Ak.bg,
      child: Stack(children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(-0.8, -1.0),
                radius: 1.0,
                colors: [Color(0x29FF0080), Color(0x00FF0080)],
              ),
            ),
          ),
        ),
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0.8, 1.0),
                radius: 1.0,
                colors: [Color(0x2E007CF0), Color(0x00007CF0)],
              ),
            ),
          ),
        ),
        Positioned.fill(child: child),
      ]),
    );
  }
}

/// 1:05:09 or 12:03
String formatDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(h > 0 ? 2 : 1, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}
