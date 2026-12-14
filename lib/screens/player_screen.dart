import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../theme.dart';

/// Full-screen player for a channel, movie or episode.
/// Back arrow (or Back on a remote) closes it.
class PlayerScreen extends StatefulWidget {
  final String title;
  final String url;
  const PlayerScreen({super.key, required this.title, required this.url});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  late final Player _player = Player(
    configuration: const PlayerConfiguration(
      // Bigger buffer = fewer stutters (32 MB)
      bufferSize: 32 * 1024 * 1024,
    ),
  );
  late final VideoController _controller = VideoController(_player);
  StreamSubscription<String>? _errorSub;
  String? _error;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _errorSub = _player.stream.error.listen((e) {
      if (mounted) setState(() => _error = 'Could not play this.\n$e');
    });
    _player.open(Media(widget.url));
  }

  @override
  void dispose() {
    _errorSub?.cancel();
    _player.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _retry() {
    setState(() => _error = null);
    _player.open(Media(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        Positioned.fill(
          child: Video(controller: _controller, controls: AdaptiveVideoControls),
        ),
        Positioned(
          top: 20,
          left: 20,
          child: SafeArea(
            child: Row(children: [
              Material(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(12),
                child: IconButton(
                  tooltip: 'Back',
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.arrow_back_rounded, color: Ak.goldLight),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                widget.title,
                style: const TextStyle(
                  color: Ak.goldLight,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  shadows: [Shadow(blurRadius: 6, color: Colors.black)],
                ),
              ),
            ]),
          ),
        ),
        if (_error != null)
          Center(
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: Ak.panelDark, borderRadius: BorderRadius.circular(16)),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton(autofocus: true, onPressed: _retry, child: const Text('Retry')),
              ]),
            ),
          ),
      ]),
    );
  }
}
