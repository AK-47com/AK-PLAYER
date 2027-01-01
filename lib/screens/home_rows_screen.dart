import 'package:flutter/material.dart';

import '../home_rows.dart';
import '../storage.dart';
import '../theme.dart';
import '../widgets.dart';
import '../xtream_api.dart';

/// AK PLAYER → Home rows: choose what is on Home and in which order.
class HomeRowsScreen extends StatefulWidget {
  final XtreamClient client;
  const HomeRowsScreen({super.key, required this.client});

  @override
  State<HomeRowsScreen> createState() => _HomeRowsScreenState();
}

class _HomeRowsScreenState extends State<HomeRowsScreen> {
  HomeData? _data;
  List<RowSpec> _rows = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final d = await HomeData.load(widget.client);
      if (mounted) {
        setState(() {
          _data = d;
          _rows = d.chosenRows();
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  void _change(void Function(List<RowSpec> rows) edit) {
    final rows = [..._rows];
    edit(rows);
    setState(() => _rows = rows);
    AkStore.setHomeRows([for (final r in rows) r.toJson()]);
  }

  Future<void> _reset(HomeData d) async {
    await AkStore.setHomeRows(null);
    if (mounted) setState(() => _rows = d.automaticRows());
  }

  /// Move up / Move down keep the box open, so you can press them many times.
  Future<void> _edit(int start) async {
    var at = start;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, redraw) {
        void move(int by) {
          final to = at + by;
          if (to < 0 || to >= _rows.length) return;
          _change((rows) => rows.insert(to, rows.removeAt(at)));
          redraw(() => at = to);
        }

        return AlertDialog(
          backgroundColor: Ak.panelDark,
          title: Text(_rows[at].title),
          content: Text('Row ${at + 1} of ${_rows.length}', style: const TextStyle(fontSize: 18)),
          actions: [
            AkButton(label: 'Move up', autofocus: true, onTap: () => move(-1)),
            AkButton(label: 'Move down', onTap: () => move(1)),
            AkButton(
              label: 'Remove',
              onTap: () {
                Navigator.of(ctx).pop();
                _change((rows) => rows.removeAt(at));
              },
            ),
            AkButton(label: 'Done', onTap: () => Navigator.of(ctx).pop()),
          ],
        );
      }),
    );
  }

  Future<void> _add(HomeData d) => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => _AddRowsScreen(
          data: d,
          isOn: (key) => _rows.any((r) => r.key == key),
          toggle: (row) => _change((rows) {
            final i = rows.indexWhere((r) => r.key == row.key);
            i < 0 ? rows.add(row) : rows.removeAt(i);
          }),
        ),
      ));

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return Scaffold(
      backgroundColor: Ak.bg,
      body: SafeArea(
        child: d == null
            ? LoadState(error: _error, onRetry: _load)
            : _Page(
                title: 'Home rows',
                note: 'Press OK on a row to move or remove it. Empty rows are hidden on Home.',
                buttons: [
                  AkButton(label: 'Add a row', icon: Icons.add_rounded, autofocus: true, onTap: () => _add(d)),
                  AkButton(label: 'Back to automatic', icon: Icons.refresh_rounded, onTap: () => _reset(d)),
                ],
                list: ListView.builder(
                  itemCount: _rows.length,
                  itemBuilder: (context, i) => _Line(
                    left: '${i + 1}.  ${_rows[i].title}',
                    right: '${d.itemsOf(_rows[i]).length}',
                    onTap: () => _edit(i),
                  ),
                ),
              ),
      ),
    );
  }
}

/// Every list this account has. OK puts it on Home or takes it off.
class _AddRowsScreen extends StatefulWidget {
  final HomeData data;
  final bool Function(String key) isOn;
  final void Function(RowSpec row) toggle;
  const _AddRowsScreen({required this.data, required this.isOn, required this.toggle});

  @override
  State<_AddRowsScreen> createState() => _AddRowsScreenState();
}

class _AddRowsScreenState extends State<_AddRowsScreen> {
  static const _kinds = {'movie': 'Movies', 'series': 'Series', 'live': 'Live', 'other': 'Other'};
  String _kind = 'movie';

  List<RowSpec> get _choices => _kind == 'other'
      ? RowSpec.builtIn
      : [
          for (final c in widget.data.categories(_kind))
            if (widget.data.count('$_kind:${c.id}') > 0) RowSpec.lists(c.name, ['$_kind:${c.id}']),
        ];

  @override
  Widget build(BuildContext context) {
    final choices = _choices;
    return Scaffold(
      backgroundColor: Ak.bg,
      body: SafeArea(
        child: _Page(
          title: 'Add a row',
          note: 'Press OK on a list to put it on Home, or to take it off. Press Back when you are done.',
          buttons: [
            for (final k in _kinds.entries)
              AkButton(
                label: k.key == _kind ? '•  ${k.value}' : k.value,
                autofocus: k.key == 'movie',
                onTap: () => setState(() => _kind = k.key),
              ),
          ],
          list: choices.isEmpty
              ? Center(child: Text('Your provider has no lists here.', style: TextStyle(color: Ak.muted, fontSize: 18)))
              : ListView.builder(
                  key: ValueKey(_kind),
                  itemCount: choices.length,
                  itemBuilder: (context, i) => _Line(
                    left: choices[i].title,
                    right: widget.isOn(choices[i].key) ? '✓ On Home' : '',
                    onTap: () {
                      widget.toggle(choices[i]);
                      setState(() {});
                    },
                  ),
                ),
        ),
      ),
    );
  }
}

class _Page extends StatelessWidget {
  final String title;
  final String note;
  final List<Widget> buttons;
  final Widget list;
  const _Page({required this.title, required this.note, required this.buttons, required this.list});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 32, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(note, style: TextStyle(fontSize: 17, color: Ak.muted)),
            const SizedBox(height: 18),
            Wrap(spacing: 6, runSpacing: 6, children: buttons),
            const SizedBox(height: 14),
            Expanded(child: list),
          ]),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  final String left;
  final String right;
  final VoidCallback onTap;
  const _Line({required this.left, required this.right, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: AkFocus(
        radius: 9,
        onTap: onTap,
        builder: (on) {
          final color = on ? Colors.black : Colors.white;
          return Container(
            height: 54,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            color: on ? Colors.white : Ak.panelDark,
            child: Row(children: [
              Expanded(
                child: Text(left,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.w500)),
              ),
              const SizedBox(width: 12),
              Text(right, style: TextStyle(color: color, fontSize: 17)),
            ]),
          );
        },
      ),
    );
  }
}
