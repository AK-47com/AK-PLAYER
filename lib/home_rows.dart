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
      vod ?? VodItem(id: id, name: title, cover: cover, ext: entry?.ext ?? '', subtitle: '');
}

class HomeRow {
  final String title;
  final String key; // unique, two lists can have the same name
  final List<HomeItem> items;
  const HomeRow(this.title, this.key, this.items);
}

/// Says what belongs in one Home row. Saved when somebody changes their rows.
class RowSpec {
  final String type; // recentMovies, recentSeries, watching, watchlist, channels or lists
  final String title;
  final List<String> refs; // for 'lists': 'movie:12', 'series:3', 'live:7'
  const RowSpec(this.type, this.title, [this.refs = const []]);
  const RowSpec.lists(this.title, this.refs) : type = 'lists';

  /// The rows that aren't one of the provider's lists.
  static const builtIn = [
    RowSpec('recentMovies', 'Recently added movies'),
    RowSpec('recentSeries', 'Recently added series'),
    RowSpec('watching', 'Continue watching'),
    RowSpec('watchlist', 'Your watchlist'),
    RowSpec('channels', 'Your favorite channels'),
  ];

  String get key => type == 'lists' ? refs.join(',') : type;

  Map<String, dynamic> toJson() => {'type': type, 'title': title, 'refs': refs};
  static RowSpec fromJson(Map<String, dynamic> j) =>
      RowSpec('${j['type']}', '${j['title']}', [for (final x in (j['refs'] as List? ?? const [])) '$x']);
}

/// Everything Home needs, downloaded once.
class HomeData {
  final List<XCategory> liveCats, movieCats, seriesCats;
  final List<LiveChannel> channels;
  final List<VodItem> movies, series;
  HomeData(this.liveCats, this.movieCats, this.seriesCats, this.channels, this.movies, this.series);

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

  // ---------- lists by category ----------

  late final Map<String, List<HomeItem>> _byList = _index();

  /// 'movie:12' -> everything in movie category 12. Built once.
  Map<String, List<HomeItem>> _index() {
    final out = <String, List<HomeItem>>{};
    void put(String key, HomeItem item) => (out[key] ??= []).add(item);
    for (final m in movies) {
      for (final id in m.lists) {
        put('movie:$id', HomeItem.vod(m, series: false));
      }
    }
    for (final s in series) {
      for (final id in s.lists) {
        put('series:$id', HomeItem.vod(s, series: true));
      }
    }
    final names = {for (final c in liveCats) c.id: c.name};
    for (final c in channels) {
      for (final id in c.lists) {
        put('live:$id', HomeItem.live(c, names[id] ?? 'Live'));
      }
    }
    return out;
  }

  int count(String ref) => _byList[ref]?.length ?? 0;

  List<XCategory> categories(String kind) => kind == 'movie' ? movieCats : (kind == 'series' ? seriesCats : liveCats);

  // ---------- names ----------

  /// Lower case, and Arabic letters that people write in different ways made equal.
  static String _plain(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll(RegExp('[\u064B-\u0652\u0640]'), '');

  /// Lists for adults never go on Home by themselves.
  static final _adult = RegExp(r'xxx|adult|porn|\+\s*18|18\s*\+|للكبار');

  /// Lists whose name has one word from every group, newest year first.
  List<String> _find(String kind, List<List<String>> groups) {
    final found = categories(kind).where((c) {
      final n = _plain(c.name);
      return count('$kind:${c.id}') > 0 && !_adult.hasMatch(n) && groups.every((g) => g.any(n.contains));
    }).toList();
    int year(XCategory c) => int.tryParse(RegExp(r'20\d{2}').firstMatch(c.name)?[0] ?? '') ?? 0;
    found.sort((a, b) => year(b).compareTo(year(a)));
    return [for (final c in found) '$kind:${c.id}'];
  }

  String _nameOf(String ref) {
    final kind = ref.substring(0, ref.indexOf(':'));
    final id = ref.substring(kind.length + 1);
    for (final c in categories(kind)) {
      if (c.id == id) return c.name;
    }
    return 'List';
  }

  // ---------- which rows ----------

  /// The rows Home starts with. Known favorites come first when this account has
  /// them; after that the account's own lists fill Home up, whatever they are.
  List<RowSpec> automaticRows() {
    final special = <RowSpec>[];
    void add(String title, List<String> refs) {
      if (refs.isNotEmpty) special.add(RowSpec.lists(title, refs));
    }

    const arabic = ['arab', 'عرب'];
    final arabicMovies = _find('movie', [arabic, ['2026']]);
    add('Arabic movies 2026', arabicMovies);
    var sports = _find('live', [['bein'], ['8k']]);
    if (sports.isEmpty) sports = _find('live', [['bein']]).take(1).toList();
    add('beIN Sports', sports);
    final beforeWatchlist = special.length;
    add('IMDb Top 250 movies', _find('movie', [['imdb', 'top 250', 'top250']]));
    var disney = [..._find('movie', [['disney', 'ديزن'], ['masr', 'مصر']]), ..._find('series', [['disney', 'ديزن'], ['masr', 'مصر']])];
    if (disney.isEmpty) disney = [..._find('movie', [['disney', 'ديزن']]), ..._find('series', [['disney', 'ديزن']])];
    add('Disney + Bel Masry', disney);
    add('Ramadan, all years', _find('series', [['ramadan', 'ramdan', 'rmdan', 'رمضان']]));
    var netflix = _find('series', [['netflix', 'نتفل', 'نيتفل']]);
    if (netflix.isEmpty) netflix = _find('movie', [['netflix', 'نتفل', 'نيتفل']]);
    add('Netflix', netflix);
    add('Fresh Arabic series', _find('series', [['fresh', 'new', 'latest', 'جديد', 'حديث'], arabic]));

    final rows = <RowSpec>[
      const RowSpec('recentMovies', 'Recently added movies'),
      const RowSpec('watching', 'Continue watching'),
      ...special.take(beforeWatchlist),
      const RowSpec('watchlist', 'Your watchlist'),
      ...special.skip(beforeWatchlist),
      const RowSpec('recentSeries', 'Recently added series'),
      const RowSpec('channels', 'Your favorite channels'),
    ];

    // Fill up with this account's own lists: a movie list, a series list, a
    // channel list, and again, until Home has enough to look at.
    final used = {for (final s in special) ...s.refs};
    List<String> free(String kind) => [
          for (final c in categories(kind))
            if (!used.contains('$kind:${c.id}') && count('$kind:${c.id}') >= 4 && !_adult.hasMatch(_plain(c.name)))
              '$kind:${c.id}',
        ];
    final queues = [free('movie'), free('series'), free('live')];
    var lists = special.length;
    for (var i = 0; lists < 9 && queues.any((q) => i < q.length); i++) {
      for (final q in queues) {
        if (i >= q.length || lists >= 9) continue;
        rows.add(RowSpec.lists(_nameOf(q[i]), [q[i]]));
        lists++;
      }
    }
    return rows;
  }

  /// What the person chose, or the automatic rows.
  List<RowSpec> chosenRows() {
    final saved = AkStore.homeRows();
    return saved == null ? automaticRows() : saved.map(RowSpec.fromJson).toList();
  }

  // ---------- what is in them ----------

  List<HomeItem> _recent(List<VodItem> all, bool isSeries) {
    final kind = isSeries ? 'series' : 'movie';
    final hidden = {
      for (final c in categories(kind))
        if (_adult.hasMatch(_plain(c.name))) c.id,
    };
    final ok = all.where((m) => !m.lists.any(hidden.contains));
    final dated = ok.where((m) => m.added > 0).toList()..sort((a, b) => b.added.compareTo(a.added));
    return (dated.isEmpty ? ok : dated).take(40).map((m) => HomeItem.vod(m, series: isSeries)).toList();
  }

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

  final Map<String, List<HomeItem>> _fixed = {}; // rows that don't change while you watch

  List<HomeItem> itemsOf(RowSpec row) {
    switch (row.type) {
      case 'watching':
        final w = [...AkStore.continueWatching('movie'), ...AkStore.continueWatching('series')]
          ..sort((a, b) => b.updated.compareTo(a.updated));
        return w.map(HomeItem.watching).toList();
      case 'watchlist':
        return _watchlist();
      case 'channels':
        final c = {for (final x in channels) '${x.streamId}': x};
        return [
          for (final id in AkStore.favoriteIds('live'))
            if (c[id] != null) HomeItem.live(c[id]!, 'Favorites'),
        ];
      case 'recentMovies':
        return _fixed[row.key] ??= _recent(movies, false);
      case 'recentSeries':
        return _fixed[row.key] ??= _recent(series, true);
      default:
        return _fixed[row.key] ??= [for (final ref in row.refs) ...?_byList[ref]].take(300).toList();
    }
  }

  /// Home, ready to draw. Empty rows are hidden.
  List<HomeRow> rows() => [
        for (final s in chosenRows()) HomeRow(s.title, s.key, itemsOf(s)),
      ].where((r) => r.items.isNotEmpty).toList();
}
