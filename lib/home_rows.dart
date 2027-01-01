import 'storage.dart';
import 'xtream_api.dart';

/// One picture on the Black theme's Home.
class HomeItem {
  final String kind; // 'movie', 'series' or 'live'
  final String id;
  final String title;
  final String? cover;
  final String label; // for channels: the name of their list
  final VodItem? vod;
  final LiveChannel? channel;
  final WatchEntry? entry; // only in Continue watching

  const HomeItem._(this.kind, this.id, this.title, this.cover, {this.label = '', this.vod, this.channel, this.entry});

  factory HomeItem.vod(VodItem v, {required bool series}) =>
      HomeItem._(series ? 'series' : 'movie', v.id, v.name, v.cover, vod: v);
  factory HomeItem.live(LiveChannel c, String list) =>
      HomeItem._('live', '${c.streamId}', c.name, c.icon, label: list, channel: c);
  factory HomeItem.watching(WatchEntry e) => HomeItem._(e.kind, e.id, e.name, e.cover, entry: e);

  /// The movie or series this is about, also for Continue watching.
  VodItem get asVod =>
      vod ?? VodItem(id: id, name: title, cover: cover, categoryId: '', ext: entry?.ext ?? '', subtitle: '');
}

class HomeRow {
  final String title;
  final List<HomeItem> items;
  const HomeRow(this.title, this.items);
}

/// Everything Home needs, downloaded once.
class HomeData {
  final List<XCategory> liveCats, movieCats, seriesCats;
  final List<LiveChannel> channels;
  final List<VodItem> movies, series;
  const HomeData(this.liveCats, this.movieCats, this.seriesCats, this.channels, this.movies, this.series);

  static Future<HomeData> load(XtreamClient c) async {
    // One list failing shouldn't empty the whole Home.
    Object? firstError;
    Future<List<T>> safe<T>(Future<List<T>> f) => f.catchError((Object e) {
          firstError ??= e;
          return <T>[];
        });
    final liveCats = safe(c.liveCategories());
    final movieCats = safe(c.movieCategories());
    final seriesCats = safe(c.seriesCategories());
    final channels = safe(c.liveChannels());
    final movies = safe(c.movies());
    final series = safe(c.series());
    final data =
        HomeData(await liveCats, await movieCats, await seriesCats, await channels, await movies, await series);
    final e = firstError;
    if (e != null && data.channels.isEmpty && data.movies.isEmpty && data.series.isEmpty) throw e;
    return data;
  }

  /// Categories whose name has one word from every group,
  /// e.g. [['arabic', 'عربي'], ['2026']].
  static List<XCategory> _find(List<XCategory> cats, List<List<String>> groups) => cats.where((c) {
        final n = c.name.toLowerCase();
        return groups.every((words) => words.any(n.contains));
      }).toList();

  /// Newest year first, for lists like "RAMADAN 2024", "RAMADAN 2025".
  static int _yearOf(XCategory c) => int.tryParse(RegExp(r'20\d{2}').firstMatch(c.name)?[0] ?? '') ?? 0;

  List<HomeItem> _vod(List<List<String>> words, {bool inMovies = false, bool inSeries = false}) {
    final out = <HomeItem>[];
    void add(List<XCategory> cats, List<VodItem> all, bool isSeries) {
      final found = _find(cats, words)..sort((a, b) => _yearOf(b).compareTo(_yearOf(a)));
      for (final c in found) {
        out.addAll(all.where((v) => v.categoryId == c.id).map((v) => HomeItem.vod(v, series: isSeries)));
      }
    }

    if (inMovies) add(movieCats, movies, false);
    if (inSeries) add(seriesCats, series, true);
    return out.take(300).toList();
  }

  List<HomeItem> _sports() {
    var cats = _find(liveCats, [
      ['bein'],
      ['8k']
    ]);
    if (cats.isEmpty) cats = _find(liveCats, [['bein']]).take(1).toList();
    return [
      for (final c in cats)
        ...channels.where((x) => x.categoryId == c.id).map((x) => HomeItem.live(x, c.name)),
    ];
  }

  List<HomeItem> _recent() {
    final l = movies.where((m) => m.added > 0).toList()..sort((a, b) => b.added.compareTo(a.added));
    return (l.isEmpty ? movies : l).take(40).map((m) => HomeItem.vod(m, series: false)).toList();
  }

  /// The slow part: looks through every movie and series. Done once.
  List<HomeRow> fixedRows() => [
        HomeRow('Recently added', _recent()),
        HomeRow('Arabic movies 2026', _vod([['arab', 'عرب'], ['2026']], inMovies: true)),
        HomeRow('beIN Sports', _sports()),
        HomeRow('IMDb Top 250 movies', _vod([['imdb', 'top 250']], inMovies: true)),
        HomeRow('Disney + Bel Masry', _vod([['disney', 'ديزني'], ['masr', 'مصر']], inMovies: true, inSeries: true)),
        HomeRow('Ramadan, all years', _vod([['ramadan', 'رمضان']], inSeries: true)),
        HomeRow('Netflix series', _vod([['netflix', 'نتفل']], inSeries: true)),
        HomeRow('Fresh Arabic series', _vod([['fresh', 'new', 'جديد'], ['arab', 'عرب']], inSeries: true)),
      ];

  List<HomeItem> _watchlist() {
    final m = {for (final v in movies) v.id: v};
    final s = {for (final v in series) v.id: v};
    return [
      for (final id in AkStore.favoriteIds('series'))
        if (s[id] != null) HomeItem.vod(s[id]!, series: true),
      for (final id in AkStore.favoriteIds('movie'))
        if (m[id] != null) HomeItem.vod(m[id]!, series: false),
    ];
  }

  /// [fixed] plus the rows that change while you use the app. Empty rows are hidden.
  List<HomeRow> rows(List<HomeRow> fixed) {
    final watching = [...AkStore.continueWatching('movie'), ...AkStore.continueWatching('series')]
      ..sort((a, b) => b.updated.compareTo(a.updated));
    return [
      fixed.first,
      HomeRow('Continue watching', watching.map(HomeItem.watching).toList()),
      ...fixed.skip(1).take(2),
      HomeRow('Your watchlist', _watchlist()),
      ...fixed.skip(3),
    ].where((r) => r.items.isNotEmpty).toList();
  }
}
