import 'dart:convert';

import 'package:http/http.dart' as http;

/// Account details returned by the Xtream server after login.
class XtreamAccount {
  final String username;
  final String status;
  final DateTime? expiresAt;
  final int maxConnections;
  final int activeConnections;
  final List<String> outputFormats;

  XtreamAccount({
    required this.username,
    required this.status,
    required this.expiresAt,
    required this.maxConnections,
    required this.activeConnections,
    required this.outputFormats,
  });
}

/// A category of live channels, movies or series.
class XCategory {
  final String id;
  final String name;
  XCategory(this.id, this.name);
}

class LiveChannel {
  final int streamId;
  final String name;
  final String? icon;
  final String categoryId;
  LiveChannel({
    required this.streamId,
    required this.name,
    required this.icon,
    required this.categoryId,
  });
}

/// A movie or a series (series open a seasons/episodes page).
class VodItem {
  final String id;
  final String name;
  final String? cover;
  final String categoryId;
  final String ext; // file type for movies, e.g. mp4 / mkv
  final String subtitle; // year or release date if the server gives one
  VodItem({
    required this.id,
    required this.name,
    required this.cover,
    required this.categoryId,
    required this.ext,
    required this.subtitle,
  });
}

class Episode {
  final String id;
  final int season;
  final int number;
  final String title;
  final String ext;
  Episode({
    required this.id,
    required this.season,
    required this.number,
    required this.title,
    required this.ext,
  });
}

/// Many providers send the file name instead of a real episode title, like
/// "Some.Site.Show.S01E03.720p.WEB-DL". Show "Episode 3" instead of that.
String cleanEpisodeTitle(String raw, int number) {
  final t = raw.trim();
  final looksLikeFile = RegExp(
    r'(s\d{1,2}\s*[._ -]?\s*e\d{1,3}|\d{3,4}p\b|web-?dl|webrip|blu-?ray|x26[45]|https?:|www\.|\.com\b|\.(mkv|mp4|avi)$|\S+\.\S+\.\S+)',
    caseSensitive: false,
  ).hasMatch(t);
  return t.isEmpty || looksLikeFile ? 'Episode $number' : t;
}

/// Everything a logged-in screen needs.
class Session {
  final XtreamClient client;
  final XtreamAccount account;
  const Session(this.client, this.account);
}

class XtreamException implements Exception {
  final String message;
  XtreamException(this.message);
  @override
  String toString() => message;
}

/// Small client for the Xtream Codes "player_api.php" API.
class XtreamClient {
  final String baseUrl; // e.g. http://example.com:8080 (no trailing slash)
  final String username;
  final String password;

  /// 'ts' or 'm3u8' for live TV, picked after login from what the server allows.
  String streamFormat = 'm3u8';

  XtreamClient({
    required String server,
    required this.username,
    required this.password,
  }) : baseUrl = normalizeServer(server);

  /// Accepts "example.com:8080", "http://example.com:8080/", etc.
  static String normalizeServer(String input) {
    var s = input.trim();
    if (!s.startsWith('http://') && !s.startsWith('https://')) {
      s = 'http://$s';
    }
    while (s.endsWith('/')) {
      s = s.substring(0, s.length - 1);
    }
    return s;
  }

  Uri _api([Map<String, String> extra = const {}]) {
    return Uri.parse('$baseUrl/player_api.php').replace(queryParameters: {
      'username': username,
      'password': password,
      ...extra,
    });
  }

  Future<dynamic> _get(Map<String, String> extra) async {
    final http.Response res;
    try {
      res = await http.get(_api(extra)).timeout(const Duration(seconds: 30));
    } catch (e) {
      throw XtreamException('Could not reach the server. Check the URL and your internet.');
    }
    if (res.statusCode != 200) {
      throw XtreamException('Server answered with error ${res.statusCode}.');
    }
    try {
      return jsonDecode(res.body);
    } catch (_) {
      throw XtreamException('Server sent something that is not Xtream data.');
    }
  }

  static int _int(dynamic v) => int.tryParse('${v ?? ''}') ?? 0;
  static String _str(dynamic v) => v == null ? '' : '$v'.trim();
  static String? _url(dynamic v) {
    final s = _str(v);
    return s.startsWith('http') ? s : null;
  }

  /// Logs in and returns account info. Throws XtreamException on failure.
  Future<XtreamAccount> login() async {
    final data = await _get({});
    if (data is! Map || data['user_info'] is! Map) {
      throw XtreamException('Unexpected login response.');
    }
    final info = data['user_info'] as Map;
    if (_int(info['auth']) != 1) {
      throw XtreamException('Wrong username or password.');
    }

    final formats = (info['allowed_output_formats'] is List)
        ? (info['allowed_output_formats'] as List).map((e) => '$e').toList()
        : <String>[];
    // libmpv handles raw TS very well and it usually starts faster;
    // fall back to HLS (m3u8) if TS isn't allowed.
    streamFormat = formats.contains('ts') ? 'ts' : 'm3u8';

    final exp = _int(info['exp_date']);
    return XtreamAccount(
      username: username,
      status: _str(info['status']).isEmpty ? 'Unknown' : _str(info['status']),
      expiresAt: exp > 0 ? DateTime.fromMillisecondsSinceEpoch(exp * 1000) : null,
      maxConnections: _int(info['max_connections']),
      activeConnections: _int(info['active_cons']),
      outputFormats: formats,
    );
  }

  Future<List<XCategory>> _categories(String action) async {
    final data = await _get({'action': action});
    if (data is! List) return [];
    return data
        .whereType<Map>()
        .map((c) => XCategory(_str(c['category_id']), _str(c['category_name'])))
        .toList();
  }

  Future<List<XCategory>> liveCategories() => _categories('get_live_categories');
  Future<List<XCategory>> movieCategories() => _categories('get_vod_categories');
  Future<List<XCategory>> seriesCategories() => _categories('get_series_categories');

  Future<List<LiveChannel>> liveChannels() async {
    final data = await _get({'action': 'get_live_streams'});
    if (data is! List) return [];
    return data.whereType<Map>().map((c) {
      return LiveChannel(
        streamId: _int(c['stream_id']),
        name: _str(c['name']),
        icon: _url(c['stream_icon']),
        categoryId: _str(c['category_id']),
      );
    }).where((c) => c.streamId != 0).toList();
  }

  Future<List<VodItem>> movies() async {
    final data = await _get({'action': 'get_vod_streams'});
    if (data is! List) return [];
    return data.whereType<Map>().map((c) {
      final ext = _str(c['container_extension']);
      return VodItem(
        id: _str(c['stream_id']),
        name: _str(c['name']),
        cover: _url(c['stream_icon']),
        categoryId: _str(c['category_id']),
        ext: ext.isEmpty ? 'mp4' : ext,
        subtitle: _str(c['year']),
      );
    }).where((m) => m.id.isNotEmpty).toList();
  }

  Future<List<VodItem>> series() async {
    final data = await _get({'action': 'get_series'});
    if (data is! List) return [];
    return data.whereType<Map>().map((c) {
      final release = _str(c['releaseDate'] ?? c['release_date']);
      return VodItem(
        id: _str(c['series_id']),
        name: _str(c['name']),
        cover: _url(c['cover']),
        categoryId: _str(c['category_id']),
        ext: '',
        subtitle: release.length >= 4 ? release.substring(0, 4) : release,
      );
    }).where((s) => s.id.isNotEmpty).toList();
  }

  /// Season number -> episodes, sorted.
  Future<Map<int, List<Episode>>> seriesEpisodes(String seriesId) async {
    final data = await _get({'action': 'get_series_info', 'series_id': seriesId});
    final result = <int, List<Episode>>{};
    if (data is! Map) return result;
    final raw = data['episodes'];

    void addSeason(int season, dynamic list) {
      if (list is! List) return;
      final eps = list.whereType<Map>().map((e) {
        final n = _int(e['episode_num']);
        final ext = _str(e['container_extension']);
        final title = _str(e['title']);
        return Episode(
          id: _str(e['id']),
          season: season,
          number: n,
          title: cleanEpisodeTitle(title, n),
          ext: ext.isEmpty ? 'mp4' : ext,
        );
      }).where((e) => e.id.isNotEmpty).toList()
        ..sort((a, b) => a.number.compareTo(b.number));
      if (eps.isNotEmpty) result[season] = eps;
    }

    if (raw is Map) {
      raw.forEach((k, v) => addSeason(_int(k), v));
    } else if (raw is List) {
      // Some servers send a list of seasons instead of a map.
      for (var i = 0; i < raw.length; i++) {
        addSeason(i + 1, raw[i]);
      }
    }
    final sorted = result.keys.toList()..sort();
    return {for (final k in sorted) k: result[k]!};
  }

  String liveUrl(int streamId) => '$baseUrl/live/$username/$password/$streamId.$streamFormat';
  String movieUrl(VodItem m) => '$baseUrl/movie/$username/$password/${m.id}.${m.ext}';
  String episodeUrl(Episode e) => '$baseUrl/series/$username/$password/${e.id}.${e.ext}';
}
