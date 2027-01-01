import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../home_rows.dart';
import '../theme.dart';
import '../widgets.dart';
import '../xtream_api.dart';
import 'player_screen.dart';
import 'series_detail_screen.dart';
import 'vod_screen.dart';

/// Home of the Black theme: rows of pictures. The selected picture grows wide
/// and its details show underneath.
///
/// The whole page is ONE item for the remote: it remembers the selected row and
/// picture itself. That keeps moving around fast, even with long rows.
class BlackHome extends StatefulWidget {
  final Session session;
  final FocusNode focusNode;
  final VoidCallback onLeaveUp; // Up on the first row: back to the top menu
  const BlackHome({super.key, required this.session, required this.focusNode, required this.onLeaveUp});

  @override
  State<BlackHome> createState() => _BlackHomeState();
}

class _BlackHomeState extends State<BlackHome> {
  static const _left = 44.0;
  static const _cardW = 168.0;
  static const _bigW = 448.0;
  static const _cardH = 252.0;
  static const _gap = 14.0;
  static const _rowH = 314.0;
  static const _infoH = 104.0;
  static const _speed = Duration(milliseconds: 220);

  HomeData? _data;
  List<HomeRow> _fixed = [];
  List<HomeRow> _rows = [];
  String? _error;

  int _r = 0;
  final Map<String, int> _cols = {}; // selected picture of each row, by row title

  TitleDetails? _details;
  String _detailsFor = ''; // which picture _details belongs to
  Timer? _detailsTimer;

  XtreamClient get _client => widget.session.client;
  HomeRow get _row => _rows[_r];
  int _col(HomeRow row) => (_cols[row.title] ?? 0).clamp(0, row.items.length - 1).toInt();
  HomeItem get _item => _row.items[_col(_row)];

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocus);
    _load();
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocus);
    _detailsTimer?.cancel();
    super.dispose();
  }

  void _onFocus() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final data = await HomeData.load(_client);
      if (!mounted) return;
      _data = data;
      _fixed = data.fixedRows();
      _refreshRows();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  void _refreshRows() {
    final data = _data;
    if (data == null || !mounted) return;
    final title = _rows.isEmpty ? null : _row.title;
    final rows = data.rows(_fixed);
    setState(() {
      _rows = rows;
      final same = rows.indexWhere((x) => x.title == title);
      _r = same >= 0 ? same : (rows.isEmpty ? 0 : _r.clamp(0, rows.length - 1).toInt());
    });
    _loadDetails();
  }

  /// Waits until you stop moving, then asks the server about the selected picture.
  void _loadDetails() {
    _detailsTimer?.cancel();
    if (_rows.isEmpty) return;
    final item = _item;
    final key = '${item.kind}:${item.id}';
    if (key == _detailsFor && _details != null) return; // already have it
    _details = null;
    _detailsFor = key;
    if (item.kind == 'live') return;
    _detailsTimer = Timer(const Duration(milliseconds: 400), () async {
      try {
        final d = item.kind == 'movie' ? await _client.movieDetails(item.id) : await _client.seriesDetails(item.id);
        if (!mounted || _detailsFor != key) return;
        setState(() => _details = d);
      } catch (_) {
        // No details: the card still shows its name and year.
      }
    });
  }

  void _select(int row, int col) {
    setState(() {
      _r = row;
      _cols[_rows[row].title] = col;
    });
    _loadDetails();
  }

  Future<void> _open() async {
    final item = _item;
    if (item.kind == 'live') {
      final row = _row;
      final index = await Navigator.of(context).push<int>(MaterialPageRoute(
        builder: (_) => PlayerScreen(
          mode: PlayMode.live,
          index: _col(row),
          items: [for (final x in row.items) PlayItem(title: x.title, url: _client.liveUrl(x.channel!.streamId))],
        ),
      ));
      if (!mounted) return;
      if (index != null) _cols[row.title] = index;
    } else if (item.entry != null) {
      await continueWatching(context, widget.session, item.entry!);
    } else if (item.kind == 'movie') {
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => MovieDetailScreen(session: widget.session, movie: item.asVod)));
    } else {
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => SeriesDetailScreen(session: widget.session, series: item.asVod)));
    }
    _refreshRows();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (_rows.isEmpty) {
      if (k == LogicalKeyboardKey.arrowUp) {
        widget.onLeaveUp();
        return KeyEventResult.handled;
      }
      if (_error != null && isOkKey(k)) {
        _load();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    final c = _col(_row);
    if (k == LogicalKeyboardKey.arrowRight) {
      if (c + 1 < _row.items.length) _select(_r, c + 1);
    } else if (k == LogicalKeyboardKey.arrowLeft) {
      if (c > 0) _select(_r, c - 1);
    } else if (k == LogicalKeyboardKey.arrowDown) {
      if (_r + 1 < _rows.length) _select(_r + 1, _col(_rows[_r + 1]));
    } else if (k == LogicalKeyboardKey.arrowUp) {
      if (_r > 0) {
        _select(_r - 1, _col(_rows[_r - 1]));
      } else if (e is KeyDownEvent) {
        widget.onLeaveUp();
      }
    } else if (isOkKey(k)) {
      if (e is KeyDownEvent) _open();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: widget.focusNode,
      onKeyEvent: _onKey,
      child: _rows.isEmpty
          ? (_data != null
              ? Center(child: Text('Nothing to show yet.', style: TextStyle(color: Ak.muted, fontSize: 18)))
              : LoadState(error: _error, onRetry: _load))
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragEnd: (d) {
                final v = d.primaryVelocity ?? 0;
                if (v < -100 && _r + 1 < _rows.length) _select(_r + 1, _col(_rows[_r + 1]));
                if (v > 100 && _r > 0) _select(_r - 1, _col(_rows[_r - 1]));
              },
              child: ClipRect(
                child: Stack(children: [
                  for (var i = _r - 1; i <= _r + 2; i++)
                    if (i >= 0 && i < _rows.length)
                      AnimatedPositioned(
                        key: ValueKey(_rows[i].title),
                        duration: _speed,
                        curve: Curves.easeOutCubic,
                        left: 0,
                        right: 0,
                        top: (i - _r) * _rowH + (i > _r ? _infoH : 0),
                        height: _rowH + _infoH,
                        child: _rowView(i),
                      ),
                ]),
              ),
            ),
    );
  }

  Widget _rowView(int i) {
    final row = _rows[i];
    final active = i == _r;
    final sel = _col(row);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        height: 40,
        padding: const EdgeInsets.only(left: _left),
        alignment: Alignment.centerLeft,
        child: Text(row.title,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: active ? Colors.white : const Color(0xFFC4C4C4),
            )),
      ),
      SizedBox(
        height: _cardH,
        child: GestureDetector(
          onHorizontalDragEnd: (d) {
            final v = d.primaryVelocity ?? 0;
            if (v < -100 && sel + 1 < row.items.length) _select(i, sel + 1);
            if (v > 100 && sel > 0) _select(i, sel - 1);
          },
          child: Stack(clipBehavior: Clip.none, children: [
            // Only the pictures on the screen (and a few beside it) exist.
            for (var c = sel - 2; c <= sel + 8; c++)
              if (c >= 0 && c < row.items.length)
                AnimatedPositioned(
                  key: ValueKey(c),
                  duration: _speed,
                  curve: Curves.easeOutCubic,
                  left: _left + (c - sel) * (_cardW + _gap) + (active && c > sel ? _bigW - _cardW : 0),
                  top: 0,
                  width: active && c == sel ? _bigW : _cardW,
                  height: _cardH,
                  child: GestureDetector(
                    onTap: () {
                      widget.focusNode.requestFocus();
                      if (active && c == sel) {
                        _open();
                      } else {
                        _select(i, c);
                      }
                    },
                    child: _card(row.items[c], big: active && c == sel),
                  ),
                ),
          ]),
        ),
      ),
      if (active) _info(row.items[sel]),
    ]);
  }

  Widget _card(HomeItem item, {required bool big}) {
    final live = item.kind == 'live';
    final wide = big ? _details?.backdrop : null;
    final entry = item.entry;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: const Color(0xFF181818), borderRadius: BorderRadius.circular(10)),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: big && widget.focusNode.hasFocus ? Border.all(color: Colors.white, width: 3) : null,
      ),
      child: Stack(fit: StackFit.expand, children: [
        if (live)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 64),
            child: CoverImage(url: item.cover, name: item.title, colors: Ak.live, fit: BoxFit.contain),
          )
        else if (!big)
          CoverImage(url: item.cover, name: item.title, colors: Ak.movies)
        else
          PosterBackdrop(wide: wide, cover: item.cover, name: item.title),
        if (big || live)
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.45, 1],
                colors: [Color(0x00000000), Color(0xD9000000)],
              ),
            ),
          ),
        if (big || live)
          Positioned(
            left: 16,
            right: big && !live && wide == null ? _cardW + 16 : 16,
            bottom: 18,
            child: Text(item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: big ? 28 : 17, height: 1.1, fontWeight: FontWeight.w900)),
          ),
        if (entry != null)
          Positioned(left: 0, right: 0, bottom: 0, child: WatchedBar(fraction: entry.fraction, colors: Ak.movies)),
      ]),
    );
  }

  Widget _info(HomeItem item) {
    final d = _details;
    final e = item.entry;
    final meta = item.kind == 'live'
        ? ['Live', item.label]
        : [
            item.kind == 'movie' ? 'Movie' : 'Series',
            if (e != null && e.kind == 'series') 'S${e.season} E${e.episode}',
            d?.genre ?? '',
            (d?.year ?? '').isNotEmpty ? d!.year : (item.vod?.subtitle ?? ''),
            d?.length ?? '',
          ];
    return Container(
      width: 760 + _left,
      height: _infoH,
      padding: const EdgeInsets.only(left: _left, top: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(meta.where((x) => x.isNotEmpty).join('  •  '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: 5),
        Text(item.kind == 'live' ? 'Press OK to watch.' : (d?.plot ?? ''),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 17, height: 1.3, color: Color(0xFFE2E2E2))),
      ]),
    );
  }
}
