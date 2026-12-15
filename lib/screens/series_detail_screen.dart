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
      items: [
        for (var i = 0; i < all.length; i++)
          PlayItem(
            title: name,
            subtitle: 'S${all[i].season} E${all[i].number}  •  ${all[i].title}',
            url: session.client.episodeUrl(all[i]),
            entry: entries[i],
          ),
      ],
    ),
  ));
}

/// One series: poster, favorites and intro length on the left,
/// season buttons and episodes on the right.
class SeriesDetailScreen extends StatefulWidget {
  final Session session;
  final VodItem series;
  const SeriesDetailScreen({super.key, required this.session, required this.series});

  @override
  State<SeriesDetailScreen> createState() => _SeriesDetailScreenState();
}

class _SeriesDetailScreenState extends State<SeriesDetailScreen> {
  Map<int, List<Episode>>? _seasons;
  int? _season;
  String? _error;

  VodItem get _s => widget.series;
  String get _favKey => 'series:${_s.id}';

  @override
  void initState() {
    super.initState();
    _load();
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

  Future<void> _play(Episode e) async {
    final all = flattenEpisodes(_seasons!);
    final index = all.indexWhere((x) => x.id == e.id);
    await playEpisode(context, widget.session, seriesId: _s.id, name: _s.name, cover: _s.cover, all: all, index: index);
    if (mounted) setState(() {});
  }

  Future<void> _setIntro() async {
    var secs = AkStore.introSeconds(_s.id);
    if (secs == 0) secs = 60;
    final result = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: Ak.panelDark,
          title: const Text('Intro length'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('How long is the intro of "${_s.name}"?', textAlign: TextAlign.center),
            const SizedBox(height: 20),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              AkButton(label: '−10s', onTap: () => setD(() => secs = (secs - 10).clamp(0, 900))),
              const SizedBox(width: 18),
              Text(formatDuration(Duration(seconds: secs)),
                  style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: Ak.goldLight)),
              const SizedBox(width: 18),
              AkButton(label: '+10s', autofocus: true, onTap: () => setD(() => secs = (secs + 10).clamp(0, 900))),
            ]),
            const SizedBox(height: 10),
            const Text('Every episode will then show a "Skip intro" button.',
                style: TextStyle(color: Ak.dim, fontSize: 12)),
          ]),
          actions: [
            AkButton(label: 'No intro skip', onTap: () => Navigator.of(ctx).pop(0)),
            AkButton(label: 'Save', colors: Ak.series, onTap: () => Navigator.of(ctx).pop(secs)),
          ],
        ),
      ),
    );
    if (result == null) return;
    await AkStore.setIntroSeconds(_s.id, result);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final seasons = _seasons;
    return AkScaffold(
      session: widget.session,
      body: seasons == null
          ? LoadState(error: _error, onRetry: _load)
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
    final fav = AkStore.isFavorite(_favKey);
    final intro = AkStore.introSeconds(_s.id);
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
        AkButton(
          label: fav ? 'In favorites' : 'Add to favorites',
          icon: fav ? Icons.star_rounded : Icons.star_border_rounded,
          onTap: () async {
            await AkStore.toggleFavorite(_favKey);
            if (mounted) setState(() {});
          },
        ),
        const SizedBox(height: 12),
        AkButton(
          label: intro > 0 ? 'Intro: ${formatDuration(Duration(seconds: intro))}' : 'Set intro length',
          icon: Icons.fast_forward_rounded,
          onTap: _setIntro,
        ),
      ]),
    );
  }

  Widget _episodes(Map<int, List<Episode>> seasons) {
    if (seasons.isEmpty) {
      return const Center(child: Text('No episodes found.', style: TextStyle(color: Ak.muted)));
    }
    final list = seasons[_season] ?? const <Episode>[];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: 66,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.all(6), children: [
          for (final n in seasons.keys)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: AkFocus(
                radius: 22,
                onTap: () => setState(() => _season = n),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(
                    gradient: n == _season ? Ak.gradient(Ak.series) : null,
                    color: n == _season ? null : Ak.panel,
                  ),
                  child: Text('Season $n',
                      style: TextStyle(fontWeight: n == _season ? FontWeight.w900 : FontWeight.w500)),
                ),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 10),
      Expanded(
        child: Container(
          decoration: BoxDecoration(color: Ak.panel.withOpacity(0.35), borderRadius: BorderRadius.circular(18)),
          child: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: list.length,
            itemBuilder: (context, i) {
              final e = list[i];
              final posMs = AkStore.positionMs('episode:${e.id}');
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AkFocus(
                  radius: 12,
                  scale: 1.02,
                  autofocus: i == 0,
                  onTap: () => _play(e),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    color: Colors.white.withOpacity(0.03),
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
                                style: const TextStyle(color: Ak.goldLight, fontSize: 12)),
                          ],
                        ]),
                      ),
                      const Icon(Icons.play_arrow_rounded),
                    ]),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    ]);
  }
}
