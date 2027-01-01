import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'theme.dart';

/// Saves the login on this device so you don't type it every time.
///
/// NOTE: shared_preferences is NOT encrypted. Fine for a personal app on
/// your own phone/TV. Before publishing, switch to flutter_secure_storage.
class SavedLogin {
  final String server;
  final String username;
  final String password;
  SavedLogin(this.server, this.username, this.password);
}

class LoginStorage {
  static const _kServer = 'server';
  static const _kUser = 'username';
  static const _kPass = 'password';

  static Future<SavedLogin?> load() async {
    final p = await SharedPreferences.getInstance();
    final s = p.getString(_kServer);
    final u = p.getString(_kUser);
    final pw = p.getString(_kPass);
    if (s == null || u == null || pw == null) return null;
    return SavedLogin(s, u, pw);
  }

  static Future<void> save(SavedLogin login) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kServer, login.server);
    await p.setString(_kUser, login.username);
    await p.setString(_kPass, login.password);
  }

  static Future<void> clear() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_kServer);
    await p.remove(_kUser);
    await p.remove(_kPass);
  }
}

/// One item in "Continue Watching".
/// kind 'movie': id = movie id.  kind 'series': id = series id, plus the episode.
class WatchEntry {
  final String kind;
  final String id;
  final String name;
  final String? cover;
  final String ext; // movie file type
  final String episodeId;
  final int season;
  final int episode;
  final int posMs;
  final int durMs;
  final int updated;

  const WatchEntry({
    required this.kind,
    required this.id,
    required this.name,
    this.cover,
    this.ext = '',
    this.episodeId = '',
    this.season = 0,
    this.episode = 0,
    this.posMs = 0,
    this.durMs = 0,
    this.updated = 0,
  });

  /// Key used for the saved position of this exact movie / episode.
  String get progressKey => kind == 'movie' ? 'movie:$id' : 'episode:$episodeId';
  String get listKey => '$kind:$id';
  double get fraction => durMs <= 0 ? 0 : (posMs / durMs).clamp(0.0, 1.0);

  WatchEntry withProgress(int pos, int dur) => WatchEntry(
        kind: kind,
        id: id,
        name: name,
        cover: cover,
        ext: ext,
        episodeId: episodeId,
        season: season,
        episode: episode,
        posMs: pos,
        durMs: dur,
        updated: DateTime.now().millisecondsSinceEpoch,
      );

  Map<String, dynamic> toJson() => {
        'kind': kind,
        'id': id,
        'name': name,
        'cover': cover,
        'ext': ext,
        'episodeId': episodeId,
        'season': season,
        'episode': episode,
        'posMs': posMs,
        'durMs': durMs,
        'updated': updated,
      };

  static WatchEntry fromJson(Map<String, dynamic> j) => WatchEntry(
        kind: '${j['kind']}',
        id: '${j['id']}',
        name: '${j['name']}',
        cover: j['cover'] as String?,
        ext: '${j['ext'] ?? ''}',
        episodeId: '${j['episodeId'] ?? ''}',
        season: (j['season'] as num?)?.toInt() ?? 0,
        episode: (j['episode'] as num?)?.toInt() ?? 0,
        posMs: (j['posMs'] as num?)?.toInt() ?? 0,
        durMs: (j['durMs'] as num?)?.toInt() ?? 0,
        updated: (j['updated'] as num?)?.toInt() ?? 0,
      );
}

/// Favorites, watch progress, Continue Watching and intro lengths.
/// Kept in memory and saved on the device. Call [AkStore.init] once at startup.
class AkStore {
  static late SharedPreferences _p;
  static Set<String> _favorites = {};
  static Map<String, int> _positions = {};
  static Map<String, WatchEntry> _continue = {};
  static Map<String, int> _intro = {};
  static Map<String, int> _next = {};

  static Future<void> init() async {
    _p = await SharedPreferences.getInstance();
    akBlackTheme.value = _p.getString('theme') != 'classic';
    _favorites = (_p.getStringList('favorites') ?? []).toSet();
    try {
      _positions = Map<String, int>.from(
          (jsonDecode(_p.getString('positions') ?? '{}') as Map).map((k, v) => MapEntry('$k', (v as num).toInt())));
    } catch (_) {
      _positions = {};
    }
    try {
      final raw = jsonDecode(_p.getString('continue') ?? '{}') as Map;
      _continue = raw.map((k, v) => MapEntry('$k', WatchEntry.fromJson(Map<String, dynamic>.from(v as Map))));
    } catch (_) {
      _continue = {};
    }
    try {
      _intro = Map<String, int>.from(
          (jsonDecode(_p.getString('intro') ?? '{}') as Map).map((k, v) => MapEntry('$k', (v as num).toInt())));
    } catch (_) {
      _intro = {};
    }
    try {
      _next = Map<String, int>.from(
          (jsonDecode(_p.getString('next') ?? '{}') as Map).map((k, v) => MapEntry('$k', (v as num).toInt())));
    } catch (_) {
      _next = {};
    }
  }

  static Future<void> setBlackTheme(bool black) async {
    akBlackTheme.value = black;
    await _p.setString('theme', black ? 'black' : 'classic');
  }

  /// Favorite ids of one kind ('movie', 'series', 'live'), newest first.
  static List<String> favoriteIds(String kind) => _favorites
      .where((k) => k.startsWith('$kind:'))
      .map((k) => k.substring(kind.length + 1))
      .toList()
      .reversed
      .toList();

  // ----- Favorites: keys like 'live:123', 'movie:45', 'series:9' -----
  static bool isFavorite(String key) => _favorites.contains(key);

  static Future<bool> toggleFavorite(String key) async {
    final now = !_favorites.contains(key);
    now ? _favorites.add(key) : _favorites.remove(key);
    await _p.setStringList('favorites', _favorites.toList());
    return now;
  }

  // ----- Watch progress -----
  static int positionMs(String progressKey) => _positions[progressKey] ?? 0;

  /// Saves where you stopped. Finished items (95%+) leave Continue Watching.
  static Future<void> saveProgress(WatchEntry template, int posMs, int durMs) async {
    if (durMs <= 0) return;
    final finished = posMs >= durMs * 0.95;
    final key = template.progressKey;
    if (finished) {
      _positions.remove(key);
    } else if (posMs > 10000) {
      _positions[key] = posMs;
    }
    if (finished && template.kind == 'movie') {
      _continue.remove(template.listKey);
    } else if (posMs > 10000 || template.kind == 'series') {
      _continue[template.listKey] = template.withProgress(finished ? 0 : posMs, durMs);
    }
    // keep the list small
    if (_continue.length > 40) {
      final sorted = _continue.values.toList()..sort((a, b) => a.updated.compareTo(b.updated));
      for (final e in sorted.take(_continue.length - 40)) {
        _continue.remove(e.listKey);
      }
    }
    await _p.setString('positions', jsonEncode(_positions));
    await _p.setString('continue', jsonEncode(_continue.map((k, v) => MapEntry(k, v.toJson()))));
  }

  static List<WatchEntry> continueWatching(String kind) {
    final list = _continue.values.where((e) => e.kind == kind).toList()
      ..sort((a, b) => b.updated.compareTo(a.updated));
    return list;
  }

  static Future<void> removeContinue(WatchEntry e) async {
    _continue.remove(e.listKey);
    await _p.setString('continue', jsonEncode(_continue.map((k, v) => MapEntry(k, v.toJson()))));
  }

  // ----- Intro length per series (seconds) -----
  static int introSeconds(String seriesId) => _intro[seriesId] ?? 0;

  static Future<void> setIntroSeconds(String seriesId, int seconds) async {
    if (seconds <= 0) {
      _intro.remove(seriesId);
    } else {
      _intro[seriesId] = seconds;
    }
    await _p.setString('intro', jsonEncode(_intro));
  }

  // ----- How long before the end the "next episode" box shows, per series (seconds) -----
  static int nextSeconds(String seriesId) => _next[seriesId] ?? 30;

  static Future<void> setNextSeconds(String seriesId, int seconds) async {
    _next[seriesId] = seconds;
    await _p.setString('next', jsonEncode(_next));
  }
}
