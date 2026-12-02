import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/theme.dart';

/* ------------------------------------------------------------------ feedback */

void toast(BuildContext context, Object message, {bool error = false}) {
  final text = message is ApiException ? message.friendly : '$message';
  final t = context.tk;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Row(children: [
        Icon(error ? Icons.error_outline : Icons.check_circle_outline, color: error ? t.red : t.green, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(text)),
      ]),
      duration: Duration(seconds: error ? 5 : 3),
    ));
}

/// Run an API action with a toast on failure. Returns null on error.
Future<T?> guard<T>(BuildContext context, Future<T> Function() fn, {String? success}) async {
  try {
    final r = await fn();
    if (success != null && context.mounted) toast(context, success);
    return r;
  } catch (e) {
    if (context.mounted) toast(context, e, error: true);
    return null;
  }
}

/// Confirmation dialog. Returns null when cancelled, otherwise the (possibly empty) reason.
Future<String?> confirm(BuildContext context, {
  required String title, String? message, String confirmLabel = 'Confirm', bool destructive = false, bool withReason = false,
}) {
  final reason = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title, style: c.tt.headlineSmall),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (message != null) Text(message, style: c.tt.bodyMedium?.copyWith(color: c.tk.ink2)),
        if (withReason) ...[
          const SizedBox(height: 14),
          TextField(controller: reason, maxLength: 300, maxLines: 2, decoration: const InputDecoration(labelText: 'Reason (optional)')),
        ],
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
        FilledButton(
          style: destructive ? FilledButton.styleFrom(backgroundColor: c.tk.red, foregroundColor: c.tk.onSolid) : null,
          onPressed: () => Navigator.pop(c, reason.text.trim()),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
}

/* ------------------------------------------------------------------ async loading */

/// Loads data, shows spinner / error with retry, supports pull-to-refresh.
class Loader<T> extends StatefulWidget {
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;
  final bool scroll; // wrap in a scroll view with pull-to-refresh
  const Loader({super.key, required this.load, required this.builder, this.scroll = true});

  @override
  State<Loader<T>> createState() => LoaderState<T>();
}

class LoaderState<T> extends State<Loader<T>> {
  T? _data;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    setState(() {
      _loading = _data == null;
      _error = null;
    });
    try {
      final d = await widget.load();
      if (mounted) setState(() { _data = d; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator()));
    if (_error != null && _data == null) {
      return Center(child: Padding(padding: const EdgeInsets.all(24), child: ErrorBox(error: _error!, onRetry: reload)));
    }
    final child = widget.builder(context, _data as T, reload);
    if (!widget.scroll) return child;
    return RefreshIndicator(onRefresh: reload, child: child);
  }
}

/// Infinite list over a paged API endpoint ({ data, meta: { page, totalPages } })
class PagedList extends StatefulWidget {
  final Future<ApiResult> Function(int page) fetch;
  final Widget Function(BuildContext, Map<String, dynamic> item) itemBuilder;
  final Widget? header;
  final Widget empty;
  final EdgeInsets padding;
  const PagedList({super.key, required this.fetch, required this.itemBuilder, required this.empty, this.header, this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 24)});

  @override
  State<PagedList> createState() => PagedListState();
}

class PagedListState extends State<PagedList> {
  final _items = <Map<String, dynamic>>[];
  int _page = 0, _pages = 1;
  bool _loading = false;
  Object? _error;
  Map<String, dynamic>? meta;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    _items.clear();
    _page = 0;
    _pages = 1;
    await _more();
  }

  Future<void> _more() async {
    if (_loading || _page >= _pages) return;
    setState(() { _loading = true; _error = null; });
    try {
      final r = await widget.fetch(_page + 1);
      _items.addAll(r.list);
      meta = r.meta;
      _page = (r.meta?['page'] as num?)?.toInt() ?? _page + 1;
      _pages = (r.meta?['totalPages'] as num?)?.toInt() ?? _page;
    } catch (e) {
      _error = e;
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final showEmpty = !_loading && _error == null && _items.isEmpty;
    return RefreshIndicator(
      onRefresh: refresh,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.pixels > n.metrics.maxScrollExtent - 300) _more();
          return false;
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: widget.padding,
          children: [
            if (widget.header != null) widget.header!,
            if (showEmpty) widget.empty,
            if (_items.isNotEmpty)
              Card(child: Column(children: [
                for (var i = 0; i < _items.length; i++) ...[
                  if (i > 0) const Divider(),
                  widget.itemBuilder(context, _items[i]),
                ],
              ])),
            if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: ErrorBox(error: _error!, onRetry: _more)),
            if (_loading) const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator())),
          ],
        ),
      ),
    );
  }
}

class ErrorBox extends StatelessWidget {
  final Object error;
  final VoidCallback? onRetry;
  const ErrorBox({super.key, required this.error, this.onRetry});
  @override
  Widget build(BuildContext context) {
    final t = context.tk;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: t.redSoft, borderRadius: BorderRadius.circular(10)),
      child: Row(children: [
        Icon(Icons.error_outline, color: t.red),
        const SizedBox(width: 10),
        Expanded(child: Text(error is ApiException ? (error as ApiException).friendly : '$error', style: TextStyle(color: t.red))),
        if (onRetry != null) TextButton(onPressed: onRetry, child: const Text('Try again')),
      ]),
    );
  }
}

class Note extends StatelessWidget {
  final String text;
  final String tone; // blue | yellow | red | green
  final IconData icon;
  const Note(this.text, {super.key, this.tone = 'blue', this.icon = Icons.info_outline});
  @override
  Widget build(BuildContext context) {
    final t = context.tk;
    final (bg, fg) = switch (tone) {
      'yellow' => (t.yellowSoft, t.yellow),
      'red' => (t.redSoft, t.red),
      'green' => (t.greenSoft, t.green),
      _ => (t.blueSoft, t.blue),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: fg),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: TextStyle(color: fg, fontSize: 13.5, fontWeight: FontWeight.w500))),
      ]),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;
  const EmptyState({super.key, this.icon = Icons.inbox_outlined, required this.title, this.message, this.action});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
        child: Column(children: [
          Icon(icon, size: 34, color: context.tk.ink3),
          const SizedBox(height: 10),
          Text(title, style: context.tt.titleLarge, textAlign: TextAlign.center),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(message!, style: context.tt.bodyMedium?.copyWith(color: context.tk.ink2), textAlign: TextAlign.center),
          ],
          if (action != null) ...[const SizedBox(height: 14), action!],
        ]),
      );
}

/* ------------------------------------------------------------------ building blocks */

/// Panel with a title row and content
class Section extends StatelessWidget {
  final String? title;
  final Widget? trailing;
  final Widget child;
  final EdgeInsets padding;
  const Section({super.key, this.title, this.trailing, required this.child, this.padding = const EdgeInsets.all(16)});
  @override
  Widget build(BuildContext context) => Card(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (title != null || trailing != null) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
              child: Row(children: [
                if (title != null) Expanded(child: Text(title!, style: context.tt.titleLarge?.copyWith(fontSize: 18))),
                if (trailing != null) trailing!,
              ]),
            ),
            const Divider(),
          ],
          Padding(padding: padding, child: child),
        ]),
      );
}

class Badge2 extends StatelessWidget {
  final String label;
  final String tone; // green | yellow | red | blue | ''
  final bool dot;
  const Badge2(this.label, {super.key, this.tone = '', this.dot = true});
  @override
  Widget build(BuildContext context) {
    final t = context.tk;
    final (bg, fg) = switch (tone) {
      'green' => (t.greenSoft, t.green),
      'yellow' => (t.yellowSoft, t.yellow),
      'red' => (t.redSoft, t.red),
      'blue' => (t.blueSoft, t.blue),
      _ => (t.surface3, t.ink2),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (dot) ...[Container(width: 6, height: 6, decoration: BoxDecoration(color: fg, shape: BoxShape.circle)), const SizedBox(width: 5)],
        Text(label, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

const _tones = {
  'active': 'green', 'pending': 'blue', 'inactive': 'red', 'suspended': 'red',
  'paid': 'green', 'partial': 'yellow', 'unpaid': 'yellow', 'overdue': 'red', 'cancelled': '',
  'frozen': 'blue', 'expired': '',
};

class StatusBadge extends StatelessWidget {
  final String? status;
  const StatusBadge(this.status, {super.key});
  @override
  Widget build(BuildContext context) {
    if (status == null) return Text('—', style: TextStyle(color: context.tk.ink3));
    final label = status == 'unpaid' ? 'Due' : titleCase(status);
    return Badge2(label, tone: _tones[status] ?? '');
  }
}

/// Grid of figures (label + big value)
class StatGrid extends StatelessWidget {
  final List<(String label, String value, Color? color)> items;
  final int columns;
  const StatGrid(this.items, {super.key, this.columns = 2});
  @override
  Widget build(BuildContext context) {
    final t = context.tk;
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += columns) {
      final slice = items.sublist(i, (i + columns).clamp(0, items.length));
      rows.add(IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var j = 0; j < columns; j++)
          Expanded(child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(border: Border(
              left: j > 0 ? BorderSide(color: t.line) : BorderSide.none,
              top: i > 0 ? BorderSide(color: t.line) : BorderSide.none,
            )),
            child: j < slice.length
                ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(slice[j].$1, style: context.tt.labelMedium),
                    const SizedBox(height: 4),
                    Text(slice[j].$2, style: numStyle(context, size: 24, color: slice[j].$3)),
                  ])
                : const SizedBox(),
          )),
      ])));
    }
    return Card(child: Column(children: rows));
  }
}

/// Label/value pair
class Fact extends StatelessWidget {
  final String label;
  final String? value;
  const Fact(this.label, this.value, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 130, child: Text(label, style: context.tt.labelMedium)),
          Expanded(child: Text((value == null || value!.isEmpty) ? '—' : value!, style: context.tt.bodyMedium?.copyWith(fontWeight: FontWeight.w500))),
        ]),
      );
}

class Avatar extends StatelessWidget {
  final String? name;
  final double size;
  const Avatar(this.name, {super.key, this.size = 40});
  @override
  Widget build(BuildContext context) => Container(
        width: size, height: size, alignment: Alignment.center,
        decoration: BoxDecoration(color: context.tk.blueSoft, shape: BoxShape.circle),
        child: Text(initials(name), style: TextStyle(fontFamily: display, fontWeight: FontWeight.w700, fontSize: size * 0.4, color: context.tk.blue)),
      );
}

/// Bumper plate seen face-on (brand mark)
class PlateMark extends StatelessWidget {
  final double size;
  final Color color;
  final Color? hub;
  const PlateMark({super.key, this.size = 28, this.color = Plate.blue, this.hub});
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _PlateMarkPainter(color, hub ?? context.tk.bg));
}

class _PlateMarkPainter extends CustomPainter {
  final Color color, hub;
  _PlateMarkPainter(this.color, this.hub);
  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r = s.width / 2;
    canvas.drawCircle(c, r * 0.94, Paint()..color = color);
    canvas.drawCircle(c, r * 0.66, Paint()..color = Colors.white.withValues(alpha: 0.35)..style = PaintingStyle.stroke..strokeWidth = r * 0.09);
    canvas.drawCircle(c, r * 0.25, Paint()..color = hub);
  }

  @override
  bool shouldRepaint(_PlateMarkPainter o) => o.color != color || o.hub != hub;
}

class Brand extends StatelessWidget {
  final Color? textColor;
  final bool onColor;
  const Brand({super.key, this.textColor, this.onColor = false});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        onColor ? const PlateMark(color: Colors.white, hub: Plate.blue) : const PlateMark(),
        const SizedBox(width: 8),
        Text('Gym Manager', style: TextStyle(fontFamily: display, fontWeight: FontWeight.w700, fontSize: 20, color: textColor ?? context.tk.ink)),
      ]);
}

/* ------------------------------------------------------------------ member picker */

/// Bottom sheet to search members. Returns the chosen member summary row.
Future<Map<String, dynamic>?> pickMember(BuildContext context, {String title = 'Choose a member'}) {
  return showModalBottomSheet<Map<String, dynamic>>(
    context: context, isScrollControlled: true,
    builder: (c) => _MemberPicker(title: title),
  );
}

class _MemberPicker extends StatefulWidget {
  final String title;
  const _MemberPicker({required this.title});
  @override
  State<_MemberPicker> createState() => _MemberPickerState();
}

class _MemberPickerState extends State<_MemberPicker> {
  List<Map<String, dynamic>> _rows = [];
  Timer? _deb;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _search('');
  }

  void _search(String q) {
    _deb?.cancel();
    _deb = Timer(const Duration(milliseconds: 250), () async {
      setState(() => _busy = true);
      try {
        final r = await Api.I.get('/members', {'search': q, 'limit': 20});
        if (mounted) setState(() => _rows = r.list);
      } catch (_) {}
      if (mounted) setState(() => _busy = false);
    });
  }

  @override
  void dispose() {
    _deb?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.75,
          child: Column(children: [
            Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: Text(widget.title, style: context.tt.headlineSmall)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(autofocus: true, onChanged: _search,
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Name, code or phone')),
            ),
            if (_busy) const LinearProgressIndicator(minHeight: 2),
            Expanded(child: ListView.separated(
              itemCount: _rows.length,
              separatorBuilder: (_, _) => const Divider(),
              itemBuilder: (c, i) {
                final m = _rows[i];
                return ListTile(
                  leading: Avatar(m['full_name']),
                  title: Text('${m['full_name']}'),
                  subtitle: Text('${m['member_code']} · ${m['phone'] ?? m['email'] ?? ''}'),
                  trailing: StatusBadge(m['account_status']),
                  onTap: () => Navigator.pop(context, m),
                );
              },
            )),
          ]),
        ),
      );
}
