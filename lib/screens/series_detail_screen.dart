import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets.dart';
import '../xtream_api.dart';
import 'player_screen.dart';

/// One series: poster on the left, season buttons and episodes on the right.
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

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final s = await widget.session.client.seriesEpisodes(widget.series.id);
      if (!mounted) return;
      setState(() {
        _seasons = s;
        _season = s.isEmpty ? null : s.keys.first;
      });
    } on XtreamException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  void _play(Episode e) {
    final s = widget.series;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => PlayerScreen(
        title: '${s.name}  •  S$_season E${e.number}',
        url: widget.session.client.episodeUrl(e),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final seasons = _seasons;
    return AkScaffold(
      session: widget.session,
      body: seasons == null
          ? LoadState(error: _error, onRetry: _load)
          : Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                  width: 220,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SideItem(
                      label: '‹  SERIES',
                      bold: true,
                      textColor: Ak.series.last,
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: SizedBox(
                        width: 220,
                        height: 330,
                        child: CoverImage(url: widget.series.cover, name: widget.series.name, colors: Ak.series),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(widget.series.name,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                  ]),
                ),
                const SizedBox(width: 28),
                Expanded(
                  child: seasons.isEmpty
                      ? const Center(child: Text('No episodes found.', style: TextStyle(color: Ak.muted)))
                      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Wrap(spacing: 10, runSpacing: 10, children: [
                            for (final n in seasons.keys)
                              _SeasonChip(
                                label: 'Season $n',
                                selected: n == _season,
                                onTap: () => setState(() => _season = n),
                              ),
                          ]),
                          const SizedBox(height: 16),
                          Expanded(
                            child: Container(
                              decoration: BoxDecoration(
                                color: Ak.panel.withOpacity(0.35),
                                borderRadius: BorderRadius.circular(18),
                              ),
                              padding: const EdgeInsets.all(8),
                              child: ListView(children: [
                                for (final e in seasons[_season] ?? const <Episode>[])
                                  Material(
                                    type: MaterialType.transparency,
                                    child: ListTile(
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                      leading: Container(
                                        width: 44,
                                        height: 44,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          gradient: Ak.gradient(Ak.series),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Text('${e.number}',
                                            style: const TextStyle(fontWeight: FontWeight.w900)),
                                      ),
                                      title: Text(e.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                                      trailing: const Icon(Icons.play_arrow_rounded),
                                      onTap: () => _play(e),
                                    ),
                                  ),
                              ]),
                            ),
                          ),
                        ]),
                ),
              ]),
            ),
    );
  }
}

class _SeasonChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _SeasonChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: selected ? Ak.gradient(Ak.series) : null,
        color: selected ? null : Ak.panel,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Text(label, style: TextStyle(fontWeight: selected ? FontWeight.w800 : FontWeight.w500)),
          ),
        ),
      ),
    );
  }
}
