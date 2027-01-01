import 'dart:async';

import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../storage.dart';
import '../theme.dart';
import '../widgets.dart';
import '../xtream_api.dart';
import 'player_screen.dart';

/// Categories on the left, channels in the middle, preview on the right.
/// OK on a channel = play it in the preview. OK again on the same channel = full screen.
/// On narrow screens (phone), OK goes straight to full screen.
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
  bool _previewError = false;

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

  String _favKey(LiveChannel c) => 'live:${c.streamId}';

  List<LiveChannel> get _visible {
    final q = _search.toLowerCase();
    return _all.where((c) {
      if (_catId == kFavoritesId) {
        if (!AkStore.isFavorite(_favKey(c))) return false;
      } else if (_catId != null && !c.lists.contains(_catId)) {
        return false;
      }
      if (q.isNotEmpty && !c.name.toLowerCase().contains(q)) return false;
      return true;
    }).toList();
  }

  void _preview(LiveChannel c) {
    if (_player == null) {
      final p = Player(configuration: const PlayerConfiguration(bufferSize: 32 * 1024 * 1024));
      _player = p;
      _controller = VideoController(p);
      _errorSub = p.stream.error.listen((_) {
        if (mounted) setState(() => _previewError = true);
      });
    }
    _player!.open(Media(_client.liveUrl(c.streamId)));
    setState(() {
      _current = c;
      _previewError = false;
    });
  }

  Future<void> _fullScreen(LiveChannel c) async {
    final list = _visible;
    var index = list.indexWhere((x) => x.streamId == c.streamId);
    if (index < 0) return;
    // Stop the preview first: most accounts allow only 1 connection at a time.
    await _player?.stop();
    if (!mounted) return;
    final result = await Navigator.of(context).push<int>(MaterialPageRoute(
      builder: (_) => PlayerScreen(
        mode: PlayMode.live,
        index: index,
        items: [for (final ch in list) PlayItem(title: ch.name, url: _client.liveUrl(ch.streamId))],
      ),
    ));
    if (!mounted) return;
    if (result != null && result >= 0 && result < list.length) index = result;
    // Back from full screen: keep watching the same channel in the preview.
    if (_player != null) _preview(list[index]);
  }

  void _onChannel(LiveChannel c, {required bool wide}) {
    if (!wide || _current?.streamId == c.streamId) {
      _fullScreen(c);
    } else {
      _preview(c);
    }
  }

  Future<void> _toggleFavorite(LiveChannel c) async {
    await AkStore.toggleFavorite(_favKey(c));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return AkScaffold(
      session: widget.session,
      body: !_loaded
          ? LoadState(error: _error, onRetry: _load)
          : LayoutBuilder(builder: (context, box) {
              final wide = box.maxWidth >= 900;
              final list = _channelList(wide: wide);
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
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _sidebar(),
                  const SizedBox(width: 16),
                  SizedBox(width: 330, child: list),
                  const SizedBox(width: 16),
                  Expanded(child: _previewPane()),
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
        onSelect: (id) => setState(() {
          _catId = id;
          _search = '';
        }),
        // Searches everything in this section, not only the open category.
        onSearch: (v) => setState(() {
          _search = v;
          _catId = null;
        }),
        query: _search,
        searchHint: 'Search channels',
      );

  Widget _channelList({required bool wide}) {
    final channels = _visible;
    return Container(
      decoration: BoxDecoration(color: Ak.panel.withOpacity(0.35), borderRadius: BorderRadius.circular(18)),
      padding: const EdgeInsets.all(8),
      child: channels.isEmpty
          ? Center(
              child: Text(
                _catId == kFavoritesId
                    ? 'No favorite channels yet.\nPlay a channel and press "Add to favorites".'
                    : 'No channels here.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Ak.muted),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(4),
              itemCount: channels.length,
              itemBuilder: (context, i) {
                final c = channels[i];
                final active = _current?.streamId == c.streamId;
                final fav = AkStore.isFavorite(_favKey(c));
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: AkFocus(
                    radius: 10,
                    scale: 1.03,
                    onTap: () => _onChannel(c, wide: wide),
                    builder: (on) => Container(
                      padding: const EdgeInsets.all(8),
                      color: Ak.black
                          ? (on ? Colors.white : (active ? const Color(0xFF333333) : Colors.transparent))
                          : (active ? Ak.live[1].withOpacity(0.25) : Colors.transparent),
                      child: Row(children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            width: 40,
                            height: 40,
                            child: CoverImage(url: c.icon, name: c.name, colors: Ak.live, fontSize: 13, fit: BoxFit.contain),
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
                              color: Ak.black && on ? Colors.black : (active ? Ak.hi : Colors.white),
                            ),
                          ),
                        ),
                        if (fav) const Icon(Icons.star_rounded, color: Ak.goldLight, size: 20),
                        if (active) const Icon(Icons.equalizer_rounded, color: Ak.goldLight, size: 20),
                      ]),
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _previewPane() {
    final controller = _controller;
    final c = _current;
    return SingleChildScrollView(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AspectRatio(
          aspectRatio: 16 / 9,
          child: GestureDetector(
            onTap: c == null ? null : () => _fullScreen(c),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(18),
                boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 40, offset: Offset(0, 16))],
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(children: [
                if (controller == null)
                  Center(child: Icon(Icons.play_circle_outline_rounded, size: 80, color: Ak.live[2]))
                else
                  Positioned.fill(child: Video(controller: controller, controls: NoVideoControls)),
                if (_previewError)
                  const Center(
                    child: Text('This channel is not working right now.',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          c?.name ?? 'Pick a channel',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Ak.hi),
        ),
        const SizedBox(height: 6),
        Text(
          c == null ? 'Press OK on a channel to watch it here.' : 'Press OK on the channel again for full screen.',
          style: TextStyle(fontSize: 13, color: Ak.dim),
        ),
        if (c != null) ...[
          const SizedBox(height: 14),
          Wrap(spacing: 12, runSpacing: 12, children: [
            AkButton(label: 'Full screen', icon: Icons.fullscreen_rounded, colors: Ak.live, onTap: () => _fullScreen(c)),
            AkButton(
              label: AkStore.isFavorite(_favKey(c)) ? 'In favorites' : 'Add to favorites',
              icon: AkStore.isFavorite(_favKey(c)) ? Icons.star_rounded : Icons.star_border_rounded,
              onTap: () => _toggleFavorite(c),
            ),
          ]),
        ],
      ]),
    );
  }
}
