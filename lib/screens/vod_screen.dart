import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets.dart';
import '../xtream_api.dart';
import 'player_screen.dart';
import 'series_detail_screen.dart';

/// Movies or Series: categories on the left, a grid of posters on the right.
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
  VodItem? _selected; // movies only: the detail card at the top

  XtreamClient get _client => widget.session.client;
  List<Color> get _accent => widget.isSeries ? Ak.series : Ak.movies;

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
      if (_catId != null && v.categoryId != _catId) return false;
      if (q.isNotEmpty && !v.name.toLowerCase().contains(q)) return false;
      return true;
    }).toList();
  }

  void _open(VodItem item) {
    if (widget.isSeries) {
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => SeriesDetailScreen(session: widget.session, series: item),
      ));
    } else {
      setState(() => _selected = item);
    }
  }

  void _playMovie(VodItem m) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => PlayerScreen(title: m.name, url: _client.movieUrl(m)),
    ));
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
              return Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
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
                        _selected = null;
                      }),
                      onSearch: (v) => setState(() => _search = v),
                      searchHint: widget.isSeries ? 'Search series' : 'Search movies',
                    ),
                    const SizedBox(width: 16),
                  ],
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (_selected != null) _detailCard(_selected!),
                      Expanded(child: _grid()),
                    ]),
                  ),
                ]),
              );
            }),
    );
  }

  Widget _detailCard(VodItem m) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Ak.panel.withOpacity(0.7), borderRadius: BorderRadius.circular(20)),
      child: Row(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: 110,
            height: 165,
            child: CoverImage(url: m.cover, name: m.name, colors: _accent),
          ),
        ),
        const SizedBox(width: 24),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(m.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
            if (m.subtitle.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(m.subtitle, style: const TextStyle(color: Ak.muted)),
            ],
            const SizedBox(height: 16),
            Row(children: [
              DecoratedBox(
                decoration: BoxDecoration(gradient: Ak.gradient(_accent), borderRadius: BorderRadius.circular(12)),
                child: TextButton.icon(
                  autofocus: true,
                  onPressed: () => _playMovie(m),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('PLAY', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)),
                ),
              ),
              const SizedBox(width: 12),
              OutlinedButton(
                onPressed: () => setState(() => _selected = null),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Close'),
              ),
            ]),
          ]),
        ),
      ]),
    );
  }

  Widget _grid() {
    final items = _visible;
    if (items.isEmpty) {
      return const Center(child: Text('Nothing here.', style: TextStyle(color: Ak.muted)));
    }
    return GridView.builder(
      padding: const EdgeInsets.all(4),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 170,
        mainAxisSpacing: 20,
        crossAxisSpacing: 20,
        childAspectRatio: 0.52,
      ),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final v = items[i];
        return InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _open(v),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox.expand(
                    child: CoverImage(url: v.cover, name: v.name, colors: Ak.all[i % 3]),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(v.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              if (v.subtitle.isNotEmpty)
                Text(v.subtitle, style: const TextStyle(fontSize: 12, color: Ak.dim)),
            ]),
          ),
        );
      },
    );
  }
}
