import 'package:flutter/material.dart';

import '../storage.dart';
import '../theme.dart';
import '../widgets.dart';
import '../xtream_api.dart';
import 'player_screen.dart';
import 'series_detail_screen.dart';

/// Movies or Series: categories on the left, Continue Watching on top,
/// then a grid of posters. Whatever the remote is on is highlighted.
class VodScreen extends StatefulWidget {
  final Session session;
  final bool isSeries;
  const VodScreen({super.key, required this.session, required this.isSeries});

  @override
  State<VodScreen> createState() => _VodScreenState();
}

class _VodScreenState extends State<VodScreen> {
  List<XCategory> _cats = [];
  List<VodItem> _all = [];
  String? _catId;
  String _search = '';
  bool _loaded = false;
  String? _error;

  XtreamClient get _client => widget.session.client;
  List<Color> get _accent => widget.isSeries ? Ak.series : Ak.movies;
  String get _kind => widget.isSeries ? 'series' : 'movie';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      _loaded = false;
    });
    try {
      final results = widget.isSeries
          ? await Future.wait([_client.seriesCategories(), _client.series()])
          : await Future.wait([_client.movieCategories(), _client.movies()]);
      if (!mounted) return;
      setState(() {
        _cats = results[0] as List<XCategory>;
        _all = results[1] as List<VodItem>;
        _loaded = true;
      });
    } on XtreamException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  List<VodItem> get _visible {
    final q = _search.toLowerCase();
    return _all.where((v) {
      if (_catId == kFavoritesId) {
        if (!AkStore.isFavorite('$_kind:${v.id}')) return false;
      } else if (_catId != null && v.categoryId != _catId) {
        return false;
      }
      if (q.isNotEmpty && !v.name.toLowerCase().contains(q)) return false;
      return true;
    }).toList();
  }

  Future<void> _open(VodItem item) async {
    final screen = widget.isSeries
        ? SeriesDetailScreen(session: widget.session, series: item)
        : MovieDetailScreen(session: widget.session, movie: item);
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    if (mounted) setState(() {}); // refresh Continue Watching and favorites
  }

  Future<void> _continue(WatchEntry e) async {
    await continueWatching(context, widget.session, e);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isSeries ? 'SERIES' : 'MOVIES';
    return AkScaffold(
      session: widget.session,
      body: !_loaded
          ? LoadState(error: _error, onRetry: _load)
          : LayoutBuilder(builder: (context, box) {
              final showSidebar = box.maxWidth >= 700;
              final cont = (_catId == null && _search.isEmpty) ? AkStore.continueWatching(_kind) : <WatchEntry>[];
              return Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (showSidebar) ...[
                    CategorySidebar(
                      title: title,
                      accent: _accent,
                      allLabel: widget.isSeries ? 'All series' : 'All movies',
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
                      searchHint: widget.isSeries ? 'Search series' : 'Search movies',
                    ),
                    const SizedBox(width: 16),
                  ],
                  Expanded(child: _content(cont)),
                ]),
              );
            }),
    );
  }

  Widget _content(List<WatchEntry> cont) {
    final items = _visible;
    return CustomScrollView(slivers: [
      if (cont.isNotEmpty) ...[
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(6, 4, 6, 10),
            child: Text('Continue Watching', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 150,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              itemCount: cont.length,
              separatorBuilder: (_, __) => const SizedBox(width: 18),
              itemBuilder: (context, i) => _continueCard(cont[i]),
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 14)),
      ],
      if (items.isEmpty)
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Text(
              _catId == kFavoritesId ? 'No favorites yet. Open one and press "Add to favorites".' : 'Nothing here.',
              style: TextStyle(color: Ak.muted),
            ),
          ),
        )
      else
        SliverPadding(
          padding: const EdgeInsets.all(8),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 170,
              mainAxisSpacing: 22,
              crossAxisSpacing: 22,
              childAspectRatio: 0.52,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, i) => _poster(items[i], i),
              childCount: items.length,
            ),
          ),
        ),
    ]);
  }

  Widget _continueCard(WatchEntry e) {
    return AkFocus(
      radius: 14,
      onTap: () => _continue(e),
      child: Container(
        width: 300,
        color: Ak.panel,
        child: Row(children: [
          SizedBox(width: 86, height: 130, child: CoverImage(url: e.cover, name: e.name, colors: _accent)),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(e.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(
                  e.kind == 'series'
                      ? 'S${e.season} E${e.episode}'
                      : '${formatDuration(Duration(milliseconds: e.posMs))} watched',
                  style: TextStyle(color: Ak.muted, fontSize: 12),
                ),
                const SizedBox(height: 10),
                WatchedBar(fraction: e.fraction, colors: _accent),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _poster(VodItem v, int i) {
    final fav = AkStore.isFavorite('$_kind:${v.id}');
    return AkFocus(
      radius: 14,
      scale: 1.07,
      onTap: () => _open(v),
      child: PosterTile(item: v, colors: Ak.all[i % 3], favorite: fav),
    );
  }
}

/// Plays something from Continue Watching.
Future<void> continueWatching(BuildContext context, Session session, WatchEntry e) async {
  if (e.kind == 'movie') {
    await playMovie(context, session,
        VodItem(id: e.id, name: e.name, cover: e.cover, categoryId: '', ext: e.ext, subtitle: ''));
    return;
  }
  try {
    final all = flattenEpisodes(await session.client.seriesEpisodes(e.id));
    if (all.isEmpty || !context.mounted) return;
    final index = all.indexWhere((x) => x.id == e.episodeId);
    await playEpisode(context, session,
        seriesId: e.id, name: e.name, cover: e.cover, all: all, index: index < 0 ? 0 : index);
  } on XtreamException catch (err) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err.message)));
  }
}

/// Plays a movie, asking Resume / Start over if you watched part of it.
Future<void> playMovie(BuildContext context, Session session, VodItem m) async {
  final entry = WatchEntry(kind: 'movie', id: m.id, name: m.name, cover: m.cover, ext: m.ext);
  final start = await askResume(context, entry);
  if (start == null || !context.mounted) return;
  await Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => PlayerScreen(
      mode: PlayMode.movie,
      index: 0,
      startAt: start,
      items: [PlayItem(title: m.name, subtitle: m.subtitle, url: session.client.movieUrl(m), entry: entry)],
    ),
  ));
}

/// One movie: poster, title, PLAY, favorites.
class MovieDetailScreen extends StatefulWidget {
  final Session session;
  final VodItem movie;
  const MovieDetailScreen({super.key, required this.session, required this.movie});

  @override
  State<MovieDetailScreen> createState() => _MovieDetailScreenState();
}

class _MovieDetailScreenState extends State<MovieDetailScreen> {
  TitleDetails? _details;

  @override
  void initState() {
    super.initState();
    widget.session.client.movieDetails(widget.movie.id).then((d) {
      if (mounted) setState(() => _details = d);
    }, onError: (_) {}); // no details: the page just shows less
  }

  Widget _buttons({required bool fav, required int watchedMs, required String favKey}) {
    return Wrap(spacing: Ak.black ? 8 : 14, runSpacing: Ak.black ? 8 : 14, children: [
      AkButton(
        label: watchedMs > 30000 ? 'PLAY / RESUME' : 'PLAY',
        icon: Icons.play_arrow_rounded,
        colors: Ak.movies,
        autofocus: true,
        onTap: () async {
          await playMovie(context, widget.session, widget.movie);
          if (mounted) setState(() {});
        },
      ),
      AkButton(
        label: Ak.black ? (fav ? 'In watchlist' : 'Add to watchlist') : (fav ? 'In favorites' : 'Add to favorites'),
        icon: fav ? Icons.star_rounded : Icons.star_border_rounded,
        onTap: () async {
          await AkStore.toggleFavorite(favKey);
          if (mounted) setState(() {});
        },
      ),
      AkButton(label: 'Back', icon: Icons.arrow_back_rounded, onTap: () => Navigator.of(context).maybePop()),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.movie;
    final favKey = 'movie:${m.id}';
    final fav = AkStore.isFavorite(favKey);
    final watchedMs = AkStore.positionMs('movie:${m.id}');
    if (Ak.black) {
      return AkScaffold(
        session: widget.session,
        body: BlackDetailPage(
          item: m,
          details: _details,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(64, 90, 24, 40),
            child: Align(
              alignment: Alignment.topLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(m.name,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 48, height: 1.08, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 16),
                  TitleFacts(kind: 'Movie', item: m, details: _details, plotLines: 7),
                  if (watchedMs > 30000) ...[
                    const SizedBox(height: 14),
                    Text('You stopped at ${formatDuration(Duration(milliseconds: watchedMs))}',
                        style: TextStyle(color: Ak.muted, fontSize: 17)),
                  ],
                  const SizedBox(height: 28),
                  _buttons(fav: fav, watchedMs: watchedMs, favKey: favKey),
                ]),
              ),
            ),
          ),
        ),
      );
    }
    return AkScaffold(
      session: widget.session,
      body: Padding(
        padding: const EdgeInsets.fromLTRB(48, 20, 48, 32),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(width: 240, height: 360, child: CoverImage(url: m.cover, name: m.name, colors: Ak.movies)),
          ),
          const SizedBox(width: 40),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SizedBox(height: 10),
              Text(m.name, style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              TitleFacts(kind: 'Movie', item: m, details: _details),
              if (watchedMs > 30000) ...[
                const SizedBox(height: 14),
                Text('You stopped at ${formatDuration(Duration(milliseconds: watchedMs))}',
                    style: TextStyle(color: Ak.hi)),
              ],
              const SizedBox(height: 28),
              _buttons(fav: fav, watchedMs: watchedMs, favKey: favKey),
            ]),
          ),
        ]),
      ),
    );
  }
}
