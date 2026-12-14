import 'dart:async';

import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../theme.dart';
import '../widgets.dart';
import '../xtream_api.dart';
import 'player_screen.dart';

/// Categories on the left, channels in the middle, player on the right.
/// On narrow screens (phone), tapping a channel opens the full-screen player.
class LiveScreen extends StatefulWidget {
  final Session session;
  const LiveScreen({super.key, required this.session});

  @override
  State<LiveScreen> createState() => _LiveScreenState();
}

class _LiveScreenState extends State<LiveScreen> {
  List<XCategory> _cats = [];
  List<LiveChannel> _all = [];
  String? _catId;
  String _search = '';
  bool _loaded = false;
  String? _error;

  Player? _player;
  VideoController? _controller;
  StreamSubscription<String>? _errorSub;
  LiveChannel? _current;

  XtreamClient get _client => widget.session.client;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _errorSub?.cancel();
    _player?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      _loaded = false;
    });
    try {
      final results = await Future.wait([_client.liveCategories(), _client.liveChannels()]);
      if (!mounted) return;
      setState(() {
        _cats = results[0] as List<XCategory>;
        _all = results[1] as List<LiveChannel>;
        _loaded = true;
      });
    } on XtreamException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  List<LiveChannel> get _visible {
    final q = _search.toLowerCase();
    return _all.where((c) {
      if (_catId != null && c.categoryId != _catId) return false;
      if (q.isNotEmpty && !c.name.toLowerCase().contains(q)) return false;
      return true;
    }).toList();
  }

  void _play(LiveChannel c, {required bool inline}) {
    final url = _client.liveUrl(c.streamId);
    if (!inline) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => PlayerScreen(title: c.name, url: url)));
      return;
    }
    if (_player == null) {
      final p = Player(configuration: const PlayerConfiguration(bufferSize: 32 * 1024 * 1024));
      _player = p;
      _controller = VideoController(p);
      _errorSub = p.stream.error.listen((e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not play this channel: $e')));
      });
    }
    _player!.open(Media(url));
    setState(() => _current = c);
  }

  @override
  Widget build(BuildContext context) {
    return AkScaffold(
      session: widget.session,
      body: !_loaded
          ? LoadState(error: _error, onRetry: _load)
          : LayoutBuilder(builder: (context, box) {
              final wide = box.maxWidth >= 900;
              final list = _channelList(inline: wide);
              if (!wide) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (box.maxWidth >= 600) ...[_sidebar(), const SizedBox(width: 12)],
                    Expanded(child: list),
                  ]),
                );
              }
              return Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _sidebar(),
                  const SizedBox(width: 16),
                  SizedBox(width: 340, child: list),
                  const SizedBox(width: 16),
                  Expanded(child: _playerPane()),
                ]),
              );
            }),
    );
  }

  Widget _sidebar() => CategorySidebar(
        title: 'LIVE',
        accent: Ak.live,
        allLabel: 'All channels',
        categories: _cats,
        selectedId: _catId,
        onSelect: (id) => setState(() => _catId = id),
        onSearch: (v) => setState(() => _search = v),
        searchHint: 'Search channels',
      );

  Widget _channelList({required bool inline}) {
    final channels = _visible;
    return Container(
      decoration: BoxDecoration(color: Ak.panel.withOpacity(0.35), borderRadius: BorderRadius.circular(18)),
      padding: const EdgeInsets.all(8),
      child: channels.isEmpty
          ? const Center(child: Text('No channels here.', style: TextStyle(color: Ak.muted)))
          : ListView.builder(
              itemCount: channels.length,
              itemBuilder: (context, i) {
                final c = channels[i];
                final active = _current?.streamId == c.streamId;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Material(
                    color: active ? Ak.live[1].withOpacity(0.22) : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => _play(c, inline: inline),
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Row(children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: SizedBox(
                              width: 40,
                              height: 40,
                              child: CoverImage(
                                url: c.icon,
                                name: c.name,
                                colors: Ak.live,
                                fontSize: 13,
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              c.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                                color: active ? Ak.goldLight : Colors.white,
                              ),
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _playerPane() {
    final controller = _controller;
    return SingleChildScrollView(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AspectRatio(
          aspectRatio: 16 / 9,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 40, offset: Offset(0, 16))],
            ),
            clipBehavior: Clip.antiAlias,
            child: controller == null
                ? Center(child: Icon(Icons.play_circle_outline_rounded, size: 80, color: Ak.live[2]))
                : Video(controller: controller, controls: AdaptiveVideoControls),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          _current?.name ?? 'Pick a channel',
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Ak.goldLight),
        ),
        const SizedBox(height: 6),
        const Text(
          'Tip: double-click the video for full screen.',
          style: TextStyle(fontSize: 13, color: Ak.dim),
        ),
      ]),
    );
  }
}
