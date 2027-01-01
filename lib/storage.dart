import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'theme.dart';

class SavedLogin {
  final String server;
  final String username;
  final String password;
  SavedLogin(this.server, this.username, this.password);
}

/// Keeps the login on this device, encrypted. The key that opens it is kept by
/// Android itself (Android Keystore), so other apps can't read it.
///
/// If a device can't do encryption, nothing is saved: the person types the
/// login again next time. It is never written down unprotected.
class LoginStorage {
  static const _secure = FlutterSecureStorage();
  static const _kLogin = 'ak_login';
  static const _oldKeys = ['server', 'username', 'password']; // before v0.6, not encrypted

  static Future<SavedLogin?> load() async {
    await _protectOldLogin();
    try {
      final raw = await _secure.read(key: _kLogin);
      if (raw == null) return null;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return SavedLogin('${j['s']}', '${j['u']}', '${j['p']}');
    } catch (_) {
      return null; // can't be opened: log in again
    }
  }

  /// False if this device couldn't save it safely.
  static Future<bool> save(SavedLogin login) async {
    try {
      await _secure.write(
        key: _kLogin,
        value: jsonEncode({'s': login.server, 'u': login.username, 'p': login.password}),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> clear() async {
    try {
      await _secure.delete(key: _kLogin);
    } catch (_) {
      // Nothing was saved.
    }
    await _eraseOld();
  }

  /// Moves a login saved by an older version into encrypted storage.
  static Future<void> _protectOldLogin() async {
    final p = await SharedPreferences.getInstance();
    final old = [for (final k in _oldKeys) p.getString(k)];
    if (old.every((v) => v == null)) return;
    if (old.every((v) => v != null)) await save(SavedLogin(old[0]!, old[1]!, old[2]!));
    await _eraseOld();
  }

  static Future<void> _eraseOld() async {
    final p = await SharedPreferences.getInstance();
    for (final k in _oldKeys) {
      await p.remove(k);
    }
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
/// Kept in memory and saved on the device. Call [AkStore.init] once at startup and
/// [AkStore.useAccount] after login: every account has its own favorites,
/// progress and Home rows, so two people on one TV don't see each other's.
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
  }

  static const _accountKeys = ['favorites', 'positions', 'continue', 'intro', 'next', 'rows'];
  static String _account = '';
  static String _k(String name) => '$_account.$name';

  /// A short code for the account, so the username isn't part of the file.
  static String _codeFor(String server, String username) {
    var h = 0x811c9dc5;
    for (final c in '$server|$username'.toLowerCase().codeUnits) {
      h = ((h ^ c) * 0x01000193) & 0xFFFFFFFF;
    }
    return 'a${h.toRadixString(16)}';
  }

  static Future<void> useAccount(String server, String username) async {
    _account = _codeFor(server, username);
    // Before v0.6 there was one set for everybody: give it to this account.
    final oldFavorites = _p.getStringList('favorites');
    if (oldFavorites != null) {
      if (_p.getStringList(_k('favorites')) == null) await _p.setStringList(_k('favorites'), oldFavorites);
      await _p.remove('favorites');
    }
    for (final name in ['positions', 'continue', 'intro', 'next']) {
      final old = _p.getString(name);
      if (old == null) continue;
      if (_p.getString(_k(name)) == null) await _p.setString(_k(name), old);
      await _p.remove(name);
    }
    _read();
  }

  /// Deletes this account's favorites, progress and Home rows from the device.
  static Future<void> eraseAccount() async {
    for (final name in _accountKeys) {
      await _p.remove(_k(name));
    }
    _read();
  }

  // ----- Home rows: null = automatic -----
  static List<Map<String, dynamic>>? homeRows() {
    try {
      final raw = _p.getString(_k('rows'));
      if (raw == null) return null;
      return [for (final x in jsonDecode(raw) as List) Map<String, dynamic>.from(x as Map)];
    } catch (_) {
      return null;
    }
  }

  static Future<void> setHomeRows(List<Map<String, dynamic>>? rows) async {
    if (rows == null) {
      await _p.remove(_k('rows'));
    } else {
      await _p.setString(_k('rows'), jsonEncode(rows));
    }
  }

  static void _read() {
    _favorites = (_p.getStringList(_k('favorites')) ?? []).toSet();
    try {
      _positions = Map<String, int>.from(
          (jsonDecode(_p.getString(_k('positions')) ?? '{}') as Map).map((k, v) => MapEntry('$k', (v as num).toInt())));
    } catch (_) {
      _positions = {};
    }
    try {
      final raw = jsonDecode(_p.getString(_k('continue')) ?? '{}') as Map;
      _continue = raw.map((k, v) => MapEntry('$k', WatchEntry.fromJson(Map<String, dynamic>.from(v as Map))));
    } catch (_) {
      _continue = {};
    }
    try {
      _intro = Map<String, int>.from(
          (jsonDecode(_p.getString(_k('intro')) ?? '{}') as Map).map((k, v) => MapEntry('$k', (v as num).toInt())));
    } catch (_) {
      _intro = {};
    }
    try {
      _next = Map<String, int>.from(
          (jsonDecode(_p.getString(_k('next')) ?? '{}') as Map).map((k, v) => MapEntry('$k', (v as num).toInt())));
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
    await _p.setStringList(_k('favorites'), _favorites.toList());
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
    await _p.setString(_k('positions'), jsonEncode(_positions));
    await _p.setString(_k('continue'), jsonEncode(_continue.map((k, v) => MapEntry(k, v.toJson()))));
  }

  static List<WatchEntry> continueWatching(String kind) {
    final list = _continue.values.where((e) => e.kind == kind).toList()
      ..sort((a, b) => b.updated.compareTo(a.updated));
    return list;
  }

  static Future<void> removeContinue(WatchEntry e) async {
    _continue.remove(e.listKey);
    await _p.setString(_k('continue'), jsonEncode(_continue.map((k, v) => MapEntry(k, v.toJson()))));
  }

  // ----- Intro length per series (seconds) -----
  static int introSeconds(String seriesId) => _intro[seriesId] ?? 0;

  static Future<void> setIntroSeconds(String seriesId, int seconds) async {
    if (seconds <= 0) {
      _intro.remove(seriesId);
    } else {
      _intro[seriesId] = seconds;
    }
    await _p.setString(_k('intro'), jsonEncode(_intro));
  }

  // ----- How long before the end the "next episode" box shows, per series (seconds) -----
  static int nextSeconds(String seriesId) => _next[seriesId] ?? 30;

  static Future<void> setNextSeconds(String seriesId, int seconds) async {
    _next[seriesId] = seconds;
    await _p.setString(_k('next'), jsonEncode(_next));
  }
}
