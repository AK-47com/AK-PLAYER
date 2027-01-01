import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets.dart';
import '../xtream_api.dart';
import 'player_screen.dart';
import 'series_detail_screen.dart';
import 'vod_screen.dart';

/// Search in the top menu: looks in movies, series and channels together.
class SearchBody extends StatefulWidget {
  final Session session;
  const SearchBody({super.key, required this.session});

  @override
  State<SearchBody> createState() => _SearchBodyState();
}

class _SearchBodyState extends State<SearchBody> {
  static const _max = 42; // results shown per section

  String _query = '';
  bool _busy = false;
  String? _error;
  List<VodItem> _movies = [];
  List<VodItem> _series = [];
  List<LiveChannel> _channels = [];

  XtreamClient get _client => widget.session.client;

  Future<void> _ask() async {
    final text = await showTvKeyboard(context,
        initial: _query, label: 'Search movies, series and channels', arabic: true);
    if (text == null || !mounted) return;
    final q = text.trim().toLowerCase();
    setState(() {
      _query = text.trim();
      _busy = q.isNotEmpty;
      _error = null;
      _movies = [];
      _series = [];
      _channels = [];
    });
    if (q.isEmpty) return;
    try {
      final movies = await _client.movies();
      final series = await _client.series();
      final channels = await _client.liveChannels();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _movies = movies.where((v) => v.name.toLowerCase().contains(q)).take(_max).toList();
        _series = series.where((v) => v.name.toLowerCase().contains(q)).take(_max).toList();
        _channels = channels.where((c) => c.name.toLowerCase().contains(q)).take(_max).toList();
      });
    } on XtreamException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  void _push(Widget screen) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final nothing = _movies.isEmpty && _series.isEmpty && _channels.isEmpty;
    return Column(children: [
      const SizedBox(height: 16),
      SizedBox(
        width: 640,
        child: AkFocus(
          radius: 12,
          onTap: _ask,
          builder: (on) => Container(
            height: 60,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            color: on ? Colors.white : Ak.panelDark,
            child: Row(children: [
              Icon(Icons.search_rounded, color: on ? Colors.black : Colors.white),
              const SizedBox(width: 14),
              Expanded(
                child: Text(_query.isEmpty ? 'Press OK to type' : _query,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: on ? Colors.black : Colors.white, fontSize: 20)),
              ),
            ]),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Expanded(
        child: _busy
            ? const Center(child: CircularProgressIndicator(color: Ak.gold))
            : nothing
                ? Padding(
                    padding: const EdgeInsets.only(top: 40),
                    child: Text(
                        _error ??
                            (_query.isEmpty ? 'Search movies, series and channels' : 'Nothing found for "$_query".'),
                        style: TextStyle(color: Ak.muted, fontSize: 19)),
                  )
                : CustomScrollView(slivers: [
                    if (_movies.isNotEmpty) ..._posters('Movies', _movies, false),
                    if (_series.isNotEmpty) ..._posters('Series', _series, true),
                    if (_channels.isNotEmpty) ..._channelTiles(),
                    const SliverToBoxAdapter(child: SizedBox(height: 24)),
                  ]),
      ),
    ]);
  }

  Widget _title(String t) => SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(47, 16, 44, 10),
          child: Text(t, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        ),
      );

  List<Widget> _posters(String title, List<VodItem> items, bool series) => [
        _title(title),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 44),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 170,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: 0.55,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, i) {
                final v = items[i];
                return AkFocus(
                  radius: 10,
                  onTap: () => _push(series
                      ? SeriesDetailScreen(session: widget.session, series: v)
                      : MovieDetailScreen(session: widget.session, movie: v)),
                  child: PosterTile(item: v, colors: Ak.movies),
                );
              },
              childCount: items.length,
            ),
          ),
        ),
      ];

  List<Widget> _channelTiles() => [
        _title('Channels'),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 44),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 320,
              mainAxisExtent: 62,
              crossAxisSpacing: 10,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, i) => AkFocus(
                radius: 9,
                onTap: () => _push(PlayerScreen(
                  mode: PlayMode.live,
                  index: i,
                  items: [for (final c in _channels) PlayItem(title: c.name, url: _client.liveUrl(c.streamId))],
                )),
                builder: (on) => Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.centerLeft,
                  color: on ? Colors.white : Ak.panelDark,
                  child: Text(_channels[i].name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: on ? Colors.black : Colors.white, fontSize: 17)),
                ),
              ),
              childCount: _channels.length,
            ),
          ),
        ),
      ];
}
