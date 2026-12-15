import 'package:flutter/material.dart';

/// Shown on the login screen and in Settings so you can tell which version is installed.
const kAppVersion = 'v0.3.2';

/// AK Player colors, matching the approved preview ("Vivid").
class Ak {
  static const bg = Color(0xFF070B17);
  static const panel = Color(0xFF16325C);
  static const panelDark = Color(0xFF0F2547);
  static const border = Color(0xFF2E4A75);
  static const gold = Color(0xFFF5B700);
  static const goldLight = Color(0xFFFFD24D);
  static const goldDark = Color(0xFFE08A00);
  static const muted = Color(0xFFB8C6DB);
  static const dim = Color(0xFF8FA3C0);
  static const danger = Color(0xFFBE123C);

  static const live = [Color(0xFFFF0080), Color(0xFFFF4D4D), Color(0xFFFF8C00)];
  static const movies = [Color(0xFFC026D3), Color(0xFF7C3AED), Color(0xFF3B82F6)];
  static const series = [Color(0xFF00DFD8), Color(0xFF00B4D8), Color(0xFF007CF0)];
  static const all = [live, movies, series];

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
