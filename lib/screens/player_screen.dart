import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../storage.dart';
import '../theme.dart';
import '../widgets.dart';

enum PlayMode { live, movie, series }

/// One thing the player can play: a channel, a movie or an episode.
class PlayItem {
  final String title;
  final String subtitle;
  final String url;
  final WatchEntry? entry; // null for live TV (no progress saved)
  const PlayItem({required this.title, required this.url, this.subtitle = '', this.entry});
}

/// Asks "Resume or Start over?" if you stopped part-way through before.
/// Returns where to start, or null if the person backed out.
Future<Duration?> askResume(BuildContext context, WatchEntry entry) async {
  final ms = AkStore.positionMs(entry.progressKey);
  if (ms < 30000) return Duration.zero;
  final resume = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Ak.panelDark,
      title: const Text('Continue watching?'),
      content: Text('You stopped at ${formatDuration(Duration(milliseconds: ms))}.'),
      actions: [
        AkButton(label: 'Start over', onTap: () => Navigator.of(ctx).pop(false)),
        AkButton(
          label: 'Resume',
          icon: Icons.play_arrow_rounded,
          colors: Ak.goldGradient.colors,
          autofocus: true,
          onTap: () => Navigator.of(ctx).pop(true),
        ),
      ],
    ),
  );
  if (resume == null) return null;
  return resume ? Duration(milliseconds: ms) : Duration.zero;
}

/// Full-screen player with TV-remote controls.
///
/// Live TV:   Up / Down = change channel, OK = show channel name, Back = exit.
/// Movies / series:
///   OK = pause/play, Left / Right = back / forward 10 seconds (hold to keep going),
///   Down = buttons (previous / next episode), Back = hide controls, then exit.
/// Mouse / touch: tap to show the controls, drag the timeline.
class PlayerScreen extends StatefulWidget {
  final List<PlayItem> items;
  final int index;
  final PlayMode mode;
  final Duration startAt;
  final int introSeconds; // series only: length of the intro to skip

  const PlayerScreen({
    super.key,
    required this.items,
    required this.index,
    required this.mode,
    this.startAt = Duration.zero,
    this.introSeconds = 0,
  });

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  late final Player _player = Player(
    configuration: const PlayerConfiguration(bufferSize: 32 * 1024 * 1024),
  );
  late final VideoController _video = VideoController(_player);

  final _rootFocus = FocusNode(debugLabel: 'player-root');
  final _barFocus = FocusNode(debugLabel: 'timeline');
  final _playFocus = FocusNode(debugLabel: 'play-button');
  final _introFocus = FocusNode(debugLabel: 'skip-intro');
  final _nextFocus = FocusNode(debugLabel: 'next-episode');
  final List<StreamSubscription> _subs = [];

  late int _index = widget.index;
  Duration _pos = Duration.zero;
  Duration _dur = Duration.zero;
  bool _playing = false;
  bool _buffering = true;
  String? _error;

  bool _controls = false;
  Timer? _hideTimer;
  bool _banner = false;
  Timer? _bannerTimer;
  Timer? _saveTimer;

  Duration? _pendingSeek;
  bool _introSkipped = false;
  bool _nextCancelled = false;
  bool _showIntro = false;
  bool _showNext = false;

  PlayItem get _item => widget.items[_index];
  bool get _live => widget.mode == PlayMode.live;
  bool get _series => widget.mode == PlayMode.series;
  bool get _hasNext => _index + 1 < widget.items.length;
  bool get _hasPrev => _index > 0;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _subs.add(_player.stream.position.listen(_onPosition));
    _subs.add(_player.stream.duration.listen((d) {
      _dur = d;
      final seek = _pendingSeek;
      if (seek != null && d > Duration.zero) {
        _pendingSeek = null;
        _player.seek(seek);
      }
      if (mounted) setState(() {});
    }));
    _subs.add(_player.stream.playing.listen((p) {
      if (mounted) setState(() => _playing = p);
    }));
    _subs.add(_player.stream.buffering.listen((b) {
      if (mounted) setState(() => _buffering = b);
    }));
    _subs.add(_player.stream.error.listen((e) {
      if (mounted) setState(() => _error = e);
    }));
    _subs.add(_player.stream.completed.listen((done) {
      if (!done) return;
      _saveProgress();
      if (_series && _hasNext && !_nextCancelled) _goTo(_index + 1);
    }));
    _saveTimer = Timer.periodic(const Duration(seconds: 10), (_) => _saveProgress());
    _open(widget.startAt);
  }

  @override
  void dispose() {
    _saveProgress();
    for (final s in _subs) {
      s.cancel();
    }
    _hideTimer?.cancel();
    _bannerTimer?.cancel();
    _saveTimer?.cancel();
    _player.dispose();
    for (final f in [_rootFocus, _barFocus, _playFocus, _introFocus, _nextFocus]) {
      f.dispose();
    }
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  // ---------------- playback ----------------

  void _open(Duration start) {
    setState(() {
      _error = null;
      _pos = Duration.zero;
      _dur = Duration.zero;
      _introSkipped = false;
      _nextCancelled = false;
      _showIntro = false;
      _showNext = false;
    });
    _pendingSeek = start > Duration.zero ? start : null;
    _player.open(Media(_item.url));
    if (_live) _flashBanner();
  }

  void _goTo(int i) {
    if (i < 0 || i >= widget.items.length) return;
    _saveProgress();
    setState(() => _index = i);
    final e = _item.entry;
    final start = e == null ? Duration.zero : Duration(milliseconds: AkStore.positionMs(e.progressKey));
    _open(_live ? Duration.zero : start);
    _rootFocus.requestFocus();
  }

  void _saveProgress() {
    final e = _item.entry;
    if (e == null || _dur <= Duration.zero) return;
    final pos = _pos.inMilliseconds;
    final dur = _dur.inMilliseconds;
    // Finished an episode? Point Continue Watching at the next one.
    if (_series && pos >= dur * 0.95 && _hasNext) {
      AkStore.saveProgress(e, pos, dur);
      final next = widget.items[_index + 1].entry;
      if (next != null) AkStore.saveProgress(next, 0, 1);
      return;
    }
    AkStore.saveProgress(e, pos, dur);
  }

  void _seekBy(int seconds) {
    if (_live || _dur <= Duration.zero) return;
    var t = _pos + Duration(seconds: seconds);
    if (t < Duration.zero) t = Duration.zero;
    if (t > _dur) t = _dur - const Duration(seconds: 1);
    _player.seek(t);
    setState(() => _pos = t);
  }

  void _togglePlay() => _player.playOrPause();

  void _onPosition(Duration p) {
    _pos = p;
    if (!mounted) return;
    // Skip intro pop-up
    final intro = widget.introSeconds;
    final showIntro = _series &&
        intro > 0 &&
        !_introSkipped &&
        p >= const Duration(seconds: 1) &&
        p < Duration(seconds: intro);
    // Next episode pop-up (last 30 seconds)
    final remaining = _dur - p;
    final showNext = _series &&
        _hasNext &&
        !_nextCancelled &&
        _dur > const Duration(minutes: 1) &&
        remaining <= const Duration(seconds: 30);

    if (showIntro && !_showIntro) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _introFocus.requestFocus());
    }
    if (showNext && !_showNext) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _nextFocus.requestFocus());
    }
    if ((!showIntro && _showIntro && _introFocus.hasFocus) || (!showNext && _showNext && _nextFocus.hasFocus)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _rootFocus.requestFocus());
    }
    setState(() {
      _showIntro = showIntro;
      _showNext = showNext;
    });
  }

  // ---------------- controls visibility ----------------

  void _showControls({bool focusBar = true}) {
    if (_live) return;
    setState(() => _controls = true);
    if (focusBar) WidgetsBinding.instance.addPostFrameCallback((_) => _barFocus.requestFocus());
    _restartHideTimer();
  }

  void _restartHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 5), () {
      if (!mounted || !_playing) return; // stay visible while paused
      _hideControls();
    });
  }

  void _hideControls() {
    _hideTimer?.cancel();
    setState(() => _controls = false);
    _rootFocus.requestFocus();
  }

  void _flashBanner() {
    setState(() => _banner = true);
    _bannerTimer?.cancel();
    _bannerTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _banner = false);
    });
  }

  void _exit() {
    if (_controls) {
      _hideControls();
      return;
    }
    Navigator.of(context).pop(_index);
  }

  // ---------------- keys ----------------

  bool _isOk(LogicalKeyboardKey k) =>
      k == LogicalKeyboardKey.select ||
      k == LogicalKeyboardKey.enter ||
      k == LogicalKeyboardKey.numpadEnter ||
      k == LogicalKeyboardKey.gameButtonA ||
      k == LogicalKeyboardKey.space;

  KeyEventResult _onRootKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.escape) {
      _exit();
      return KeyEventResult.handled;
    }
    if (_error != null && _isOk(k)) {
      _open(_live ? Duration.zero : _pos);
      return KeyEventResult.handled;
    }
    if (_live) {
      if (k == LogicalKeyboardKey.arrowDown || k == LogicalKeyboardKey.channelDown) {
        _goTo((_index + 1) % widget.items.length);
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.channelUp) {
        _goTo((_index - 1 + widget.items.length) % widget.items.length);
        return KeyEventResult.handled;
      }
      if (_isOk(k) || k == LogicalKeyboardKey.info) {
        _flashBanner();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    // movies / series with controls hidden
    if (k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.mediaRewind) {
      _seekBy(-10);
      _showControls();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowRight || k == LogicalKeyboardKey.mediaFastForward) {
      _seekBy(10);
      _showControls();
      return KeyEventResult.handled;
    }
    if (_isOk(k) || k == LogicalKeyboardKey.mediaPlayPause) {
      _togglePlay();
      _showControls();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.arrowDown) {
      _showControls();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  KeyEventResult _onBarKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    _restartHideTimer();
    // Hold the button to keep going: steps get bigger the longer you hold.
    final step = e is KeyRepeatEvent ? 30 : 10;
    if (k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.mediaRewind) {
      _seekBy(-step);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowRight || k == LogicalKeyboardKey.mediaFastForward) {
      _seekBy(step);
      return KeyEventResult.handled;
    }
    if (_isOk(k) || k == LogicalKeyboardKey.mediaPlayPause) {
      _togglePlay();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowDown) {
      _playFocus.requestFocus();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowUp) {
      return KeyEventResult.handled; // stay on the timeline
    }
    return KeyEventResult.ignored;
  }

  KeyEventResult _onButtonsKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    _restartHideTimer();
    if (e.logicalKey == LogicalKeyboardKey.arrowUp) {
      _barFocus.requestFocus();
      return KeyEventResult.handled;
    }
    if (e.logicalKey == LogicalKeyboardKey.arrowDown) return KeyEventResult.handled;
    return KeyEventResult.ignored;
  }

  // ---------------- UI ----------------

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _exit();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Focus(
          focusNode: _rootFocus,
          autofocus: true,
          onKeyEvent: _onRootKey,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              if (_live) {
                _flashBanner();
              } else if (_controls) {
                _hideControls();
              } else {
                _showControls(focusBar: false);
              }
            },
            child: Stack(children: [
              Positioned.fill(child: Video(controller: _video, controls: NoVideoControls)),
              if (_buffering && _error == null)
                const Center(child: CircularProgressIndicator(color: Ak.goldLight)),
              if (_live) _liveBanner(),
              if (!_live) _vodOverlay(),
              if (_showIntro) _skipIntroCard(),
              if (_showNext) _nextEpisodeCard(),
              if (_error != null) _errorCard(),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _liveBanner() {
    return AnimatedOpacity(
      opacity: _banner ? 1 : 0,
      duration: const Duration(milliseconds: 250),
      child: Align(
        alignment: Alignment.topLeft,
        child: Container(
          margin: const EdgeInsets.all(28),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.7),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white24),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(_item.title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Ak.goldLight)),
            const SizedBox(height: 4),
            Text('Channel ${_index + 1} of ${widget.items.length}   •   ▲ ▼ change channel',
                style: const TextStyle(color: Ak.muted, fontSize: 14)),
          ]),
        ),
      ),
    );
  }

  Widget _vodOverlay() {
    final colors = _series ? Ak.series : Ak.movies;
    final frac = _dur.inMilliseconds <= 0 ? 0.0 : (_pos.inMilliseconds / _dur.inMilliseconds).clamp(0.0, 1.0);
    return IgnorePointer(
      ignoring: !_controls,
      child: AnimatedOpacity(
        opacity: _controls ? 1 : 0,
        duration: const Duration(milliseconds: 200),
        child: Stack(children: [
          // top: back + title
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(28, 24, 28, 40),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xCC000000), Color(0x00000000)],
                ),
              ),
              child: Row(children: [
                IconButton(
                  tooltip: 'Back',
                  onPressed: () => Navigator.of(context).pop(_index),
                  icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 30),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                    if (_item.subtitle.isNotEmpty)
                      Text(_item.subtitle, style: const TextStyle(color: Ak.muted)),
                  ]),
                ),
              ]),
            ),
          ),
          // bottom: timeline + buttons
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(40, 60, 40, 28),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [Color(0xE6000000), Color(0x00000000)],
                ),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                _timeline(frac, colors),
                const SizedBox(height: 8),
                Row(children: [
                  Text(formatDuration(_pos), style: const TextStyle(fontWeight: FontWeight.w700)),
                  const Spacer(),
                  Text(formatDuration(_dur), style: const TextStyle(color: Ak.muted)),
                ]),
                const SizedBox(height: 14),
                Focus(
                  canRequestFocus: false,
                  skipTraversal: true,
                  onKeyEvent: _onButtonsKey,
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    if (_series) ...[
                      _ctrlButton(Icons.skip_previous_rounded, 'Previous episode', _hasPrev ? () => _goTo(_index - 1) : null),
                      const SizedBox(width: 18),
                    ],
                    _ctrlButton(Icons.replay_10_rounded, 'Back 10 seconds', () => _seekBy(-10)),
                    const SizedBox(width: 18),
                    _ctrlButton(
                      _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      _playing ? 'Pause' : 'Play',
                      _togglePlay,
                      focusNode: _playFocus,
                      big: true,
                    ),
                    const SizedBox(width: 18),
                    _ctrlButton(Icons.forward_10_rounded, 'Forward 10 seconds', () => _seekBy(10)),
                    if (_series) ...[
                      const SizedBox(width: 18),
                      _ctrlButton(Icons.skip_next_rounded, 'Next episode', _hasNext ? () => _goTo(_index + 1) : null),
                    ],
                  ]),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _timeline(double frac, List<Color> colors) {
    return Focus(
      focusNode: _barFocus,
      onKeyEvent: _onBarKey,
      child: Builder(builder: (context) {
        final focused = Focus.of(context).hasFocus;
        return LayoutBuilder(builder: (context, box) {
          void seekTo(double dx) {
            if (_dur <= Duration.zero) return;
            final f = (dx / box.maxWidth).clamp(0.0, 1.0);
            final t = Duration(milliseconds: (_dur.inMilliseconds * f).round());
            _player.seek(t);
            setState(() => _pos = t);
            _restartHideTimer();
          }

          final h = focused ? 10.0 : 6.0;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => seekTo(d.localPosition.dx),
            onHorizontalDragUpdate: (d) => seekTo(d.localPosition.dx),
            child: SizedBox(
              height: 28,
              child: Stack(alignment: Alignment.centerLeft, clipBehavior: Clip.none, children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  height: h,
                  decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(h)),
                ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  height: h,
                  width: box.maxWidth * frac,
                  decoration: BoxDecoration(gradient: Ak.gradient(colors), borderRadius: BorderRadius.circular(h)),
                ),
                Positioned(
                  left: (box.maxWidth * frac) - (focused ? 12 : 8),
                  child: Container(
                    width: focused ? 24 : 16,
                    height: focused ? 24 : 16,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: focused
                          ? const [BoxShadow(color: Color(0xAAFFFFFF), blurRadius: 16, spreadRadius: 2)]
                          : const [],
                    ),
                  ),
                ),
              ]),
            ),
          );
        });
      }),
    );
  }

  Widget _ctrlButton(IconData icon, String label, VoidCallback? onTap, {FocusNode? focusNode, bool big = false}) {
    final size = big ? 76.0 : 60.0;
    final enabled = onTap != null;
    return Tooltip(
      message: label,
      child: Opacity(
        opacity: enabled ? 1 : 0.35,
        child: AkFocus(
          focusNode: focusNode,
          radius: size / 2,
          scale: 1.12,
          onTap: onTap == null
              ? null
              : () {
                  onTap();
                  _restartHideTimer();
                },
          child: Container(
            width: size,
            height: size,
            color: big ? Colors.white : Colors.white12,
            child: Icon(icon, size: big ? 46 : 34, color: big ? Colors.black : Colors.white, semanticLabel: label),
          ),
        ),
      ),
    );
  }

  Widget _skipIntroCard() {
    return Positioned(
      right: 40,
      bottom: _controls ? 200 : 60,
      child: AkButton(
        label: 'Skip intro',
        icon: Icons.fast_forward_rounded,
        colors: Ak.series,
        focusNode: _introFocus,
        onTap: () {
          setState(() {
            _introSkipped = true;
            _showIntro = false;
          });
          _player.seek(Duration(seconds: widget.introSeconds));
          _rootFocus.requestFocus();
        },
      ),
    );
  }

  Widget _nextEpisodeCard() {
    final next = widget.items[_index + 1];
    final secs = (_dur - _pos).inSeconds.clamp(0, 999);
    return Positioned(
      right: 40,
      bottom: _controls ? 200 : 60,
      child: Container(
        width: 360,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Ak.panelDark.withOpacity(0.95),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white24),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('Next episode in $secs', style: const TextStyle(color: Ak.muted)),
          const SizedBox(height: 4),
          Text(next.subtitle.isNotEmpty ? next.subtitle : next.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          Row(children: [
            AkButton(
              label: 'Play now',
              icon: Icons.play_arrow_rounded,
              colors: Ak.series,
              focusNode: _nextFocus,
              onTap: () => _goTo(_index + 1),
            ),
            const SizedBox(width: 12),
            AkButton(
              label: 'Cancel',
              onTap: () {
                setState(() {
                  _nextCancelled = true;
                  _showNext = false;
                });
                _rootFocus.requestFocus();
              },
            ),
          ]),
        ]),
      ),
    );
  }

  Widget _errorCard() {
    return Center(
      child: Container(
        width: 460,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(color: Ak.panelDark, borderRadius: BorderRadius.circular(18)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_live ? 'This channel is not working right now.' : 'This could not be played.',
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(_error ?? '', textAlign: TextAlign.center, maxLines: 3, style: const TextStyle(color: Ak.dim, fontSize: 12)),
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            AkButton(label: 'Retry', icon: Icons.refresh_rounded, autofocus: true, onTap: () => _open(_pos)),
            if (_live) ...[
              const SizedBox(width: 12),
              AkButton(label: 'Next channel', onTap: () => _goTo((_index + 1) % widget.items.length)),
            ],
          ]),
        ]),
      ),
    );
  }
}
