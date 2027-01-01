import 'package:flutter/material.dart';

import '../storage.dart';
import '../theme.dart';
import '../widgets.dart';
import '../xtream_api.dart';
import 'player_screen.dart';

List<Episode> flattenEpisodes(Map<int, List<Episode>> seasons) => [for (final list in seasons.values) ...list];

WatchEntry episodeEntry(String seriesId, String name, String? cover, Episode e) => WatchEntry(
      kind: 'series',
      id: seriesId,
      name: name,
      cover: cover,
      episodeId: e.id,
      season: e.season,
      episode: e.number,
    );

/// Plays an episode (asking Resume / Start over), with every episode of the
/// series queued so Next / Previous and the "Next episode" pop-up work.
Future<void> playEpisode(
  BuildContext context,
  Session session, {
  required String seriesId,
  required String name,
  String? cover,
  required List<Episode> all,
  required int index,
}) async {
  final entries = [for (final e in all) episodeEntry(seriesId, name, cover, e)];
  final start = await askResume(context, entries[index]);
  if (start == null || !context.mounted) return;
  await Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => PlayerScreen(
      mode: PlayMode.series,
      index: index,
      startAt: start,
      introSeconds: AkStore.introSeconds(seriesId),
      nextSeconds: AkStore.nextSeconds(seriesId),
      items: [
        for (var i = 0; i < all.length; i++)
          PlayItem(
            title: name,
            subtitle: 'S${all[i].season} E${all[i].number}',
            url: session.client.episodeUrl(all[i]),
            entry: entries[i],
          ),
      ],
    ),
  ));
}

/// One series: poster and favorites on the left,
/// Seasons, intro length, next episode box and the episodes on the right.
class SeriesDetailScreen extends StatefulWidget {
  final Session session;
  final VodItem series;
  const SeriesDetailScreen({super.key, required this.session, required this.series});

  @override
  State<SeriesDetailScreen> createState() => _SeriesDetailScreenState();
}

class _SeriesDetailScreenState extends State<SeriesDetailScreen> {
  Map<int, List<Episode>>? _seasons;
  TitleDetails? _details;
  int? _season;
  String? _error;

  VodItem get _s => widget.series;
  String get _favKey => 'series:${_s.id}';

  @override
  void initState() {
    super.initState();
    _load();
    widget.session.client.seriesDetails(_s.id).then((d) {
      if (mounted) setState(() => _details = d);
    }, onError: (_) {}); // no details: the page just shows less
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final s = await widget.session.client.seriesEpisodes(_s.id);
      if (!mounted) return;
      // Open on the season you were last watching.
      final cont = AkStore.continueWatching('series').where((e) => e.id == _s.id);
      setState(() {
        _seasons = s;
        _season = s.isEmpty
            ? null
            : (cont.isNotEmpty && s.containsKey(cont.first.season) ? cont.first.season : s.keys.first);
      });
    } on XtreamException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  /// The episode you were watching, or the first one.
  Episode? _resumeEpisode(Map<int, List<Episode>> seasons) {
    final all = flattenEpisodes(seasons);
    if (all.isEmpty) return null;
    for (final w in AkStore.continueWatching('series')) {
      if (w.id != _s.id) continue;
      for (final e in all) {
        if (e.id == w.episodeId) return e;
      }
    }
    return all.first;
  }

  Widget _favButton() {
    final fav = AkStore.isFavorite(_favKey);
    return AkButton(
      label: Ak.black ? (fav ? 'In watchlist' : 'Add to watchlist') : (fav ? 'In favorites' : 'Add to favorites'),
      icon: fav ? Icons.star_rounded : Icons.star_border_rounded,
      onTap: () async {
        await AkStore.toggleFavorite(_favKey);
        if (mounted) setState(() {});
      },
    );
  }

  /// Black theme: words and buttons on the left, episodes on the right.
  Widget _blackBody(Map<int, List<Episode>> seasons) {
    final resume = _resumeEpisode(seasons);
    return BlackDetailPage(
      item: _s,
      details: _details,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(56, 40, 40, 24),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            flex: 11,
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_s.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 44, height: 1.08, fontWeight: FontWeight.w900)),
                const SizedBox(height: 14),
                TitleFacts(kind: 'Series', item: _s, details: _details, plotLines: 6),
                const SizedBox(height: 24),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  if (resume != null)
                    AkButton(
                      label: 'Play S${resume.season} E${resume.number}',
                      icon: Icons.play_arrow_rounded,
                      autofocus: true,
                      onTap: () => _play(resume),
                    ),
                  ..._seriesButtons(seasons),
                  _favButton(),
                ]),
              ]),
            ),
          ),
          const SizedBox(width: 36),
          Expanded(
            flex: 10,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.only(left: 6, bottom: 12),
                child: Text(_season == null ? 'No episodes found.' : 'Season $_season',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
              ),
              Expanded(child: _episodeList(seasons[_season] ?? const <Episode>[])),
            ]),
          ),
        ]),
      ),
    );
  }

  Future<void> _play(Episode e) async {
    final all = flattenEpisodes(_seasons!);
    final index = all.indexWhere((x) => x.id == e.id);
    await playEpisode(context, widget.session, seriesId: _s.id, name: _s.name, cover: _s.cover, all: all, index: index);
    if (mounted) setState(() {});
  }

  /// Asks for a number of seconds with −10s / +10s. Null = cancelled.
  Future<int?> _pickSeconds({
    required String title,
    required String question,
    required int start,
    required int min,
    required int max,
    required String resetLabel,
    required int resetTo,
  }) {
    var secs = start;
    return showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: Ak.panelDark,
          title: Text(title),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(question, textAlign: TextAlign.center),
            const SizedBox(height: 20),
            Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
              AkButton(label: '−10s', onTap: () => setD(() => secs = (secs - 10).clamp(min, max).toInt())),
              const SizedBox(width: 18),
              Text(formatDuration(Duration(seconds: secs)),
                  style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: Ak.hi)),
              const SizedBox(width: 18),
              AkButton(
                  label: '+10s', autofocus: true, onTap: () => setD(() => secs = (secs + 10).clamp(min, max).toInt())),
            ]),
          ]),
          actions: [
            AkButton(label: resetLabel, onTap: () => Navigator.of(ctx).pop(resetTo)),
            AkButton(label: 'Save', colors: Ak.series, onTap: () => Navigator.of(ctx).pop(secs)),
          ],
        ),
      ),
    );
  }

  Future<void> _setIntro() async {
    final now = AkStore.introSeconds(_s.id);
    final secs = await _pickSeconds(
      title: 'Intro length',
      question: 'How long is the intro of "${_s.name}"?',
      start: now == 0 ? 60 : now,
      min: 0,
      max: 900,
      resetLabel: 'No intro skip',
      resetTo: 0,
    );
    if (secs == null) return;
    await AkStore.setIntroSeconds(_s.id, secs);
    if (mounted) setState(() {});
  }

  Future<void> _setNext() async {
    final secs = await _pickSeconds(
      title: 'Next episode box',
      question: 'How long before the end should it show?',
      start: AkStore.nextSeconds(_s.id),
      min: 10,
      max: 600,
      resetLabel: 'Back to 30s',
      resetTo: 30,
    );
    if (secs == null) return;
    await AkStore.setNextSeconds(_s.id, secs);
    if (mounted) setState(() {});
  }

  Future<void> _pickSeason(Map<int, List<Episode>> seasons) async {
    final keys = seasons.keys.toList();
    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Ak.panelDark,
        title: const Text('Seasons'),
        content: SizedBox(
          width: 340,
          height: (keys.length * 64.0).clamp(64.0, 384.0).toDouble(),
          child: ListView(children: [
            for (final n in keys)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: AkButton(
                  label: 'Season $n   (${seasons[n]!.length} episodes)',
                  colors: n == _season ? Ak.series : null,
                  autofocus: n == _season,
                  onTap: () => Navigator.of(ctx).pop(n),
                ),
              ),
          ]),
        ),
      ),
    );
    if (picked != null && mounted) setState(() => _season = picked);
  }

  @override
  Widget build(BuildContext context) {
    final seasons = _seasons;
    return AkScaffold(
      session: widget.session,
      body: seasons == null
          ? LoadState(error: _error, onRetry: _load)
          : Ak.black
              ? _blackBody(seasons)
              : Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 230, child: _leftColumn()),
                const SizedBox(width: 28),
                Expanded(child: _episodes(seasons)),
              ]),
            ),
    );
  }

  Widget _leftColumn() {
    return SingleChildScrollView(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SideItem(label: '‹  SERIES', bold: true, textColor: Ak.series.last, onTap: () => Navigator.of(context).maybePop()),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(height: 300, child: CoverImage(url: _s.cover, name: _s.name, colors: Ak.series)),
        ),
        const SizedBox(height: 12),
        Text(_s.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
        const SizedBox(height: 14),
        _favButton(),
      ]),
    );
  }

  Widget _episodes(Map<int, List<Episode>> seasons) {
    if (seasons.isEmpty) {
      return Center(child: Text('No episodes found.', style: TextStyle(color: Ak.muted)));
    }
    final list = seasons[_season] ?? const <Episode>[];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 8, runSpacing: 8, children: _seriesButtons(seasons)),
      const SizedBox(height: 14),
      Padding(
        padding: const EdgeInsets.only(left: 6),
        child: Text('Season $_season', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
      ),
      const SizedBox(height: 10),
      Expanded(
        child: Container(
          decoration: BoxDecoration(color: Ak.panel.withOpacity(0.35), borderRadius: BorderRadius.circular(18)),
          child: _episodeList(list),
        ),
      ),
    ]);
  }

  List<Widget> _seriesButtons(Map<int, List<Episode>> seasons) {
    final intro = AkStore.introSeconds(_s.id);
    return [
        AkButton(
          label: 'Seasons (${seasons.length})',
          icon: Icons.video_library_rounded,
          onTap: () => _pickSeason(seasons),
        ),
        AkButton(
          label: intro > 0 ? 'Intro: ${formatDuration(Duration(seconds: intro))}' : 'Set intro length',
          icon: Icons.fast_forward_rounded,
          onTap: _setIntro,
        ),
        AkButton(
          label: 'Next episode box: ${formatDuration(Duration(seconds: AkStore.nextSeconds(_s.id)))}',
          icon: Icons.skip_next_rounded,
          onTap: _setNext,
        ),
    ];
  }

  Widget _episodeList(List<Episode> list) {
    return ListView.builder(
            padding: EdgeInsets.all(Ak.black ? 0 : 12),
            itemCount: list.length,
            itemBuilder: (context, i) {
              final e = list[i];
              final posMs = AkStore.positionMs('episode:${e.id}');
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AkFocus(
                  radius: 12,
                  scale: 1.02,
                  autofocus: !Ak.black && i == 0,
                  onTap: () => _play(e),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    color: Ak.black ? const Color(0xE6161616) : Colors.white.withOpacity(0.03),
                    child: Row(children: [
                      Container(
                        width: 48,
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(gradient: Ak.gradient(Ak.series), borderRadius: BorderRadius.circular(10)),
                        child: Text('${e.number}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(e.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                          if (posMs > 30000) ...[
                            const SizedBox(height: 6),
                            Text('Stopped at ${formatDuration(Duration(milliseconds: posMs))}',
                                style: TextStyle(color: Ak.hi, fontSize: 12)),
                          ],
                        ]),
                      ),
                      const Icon(Icons.play_arrow_rounded),
                    ]),
                  ),
                ),
              );
            },
          );
  }
}
