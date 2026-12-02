import 'dart:math';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../public/gym_overview_screen.dart' show WeekStrip;

class GymPageScreen extends StatelessWidget {
  const GymPageScreen({super.key});
  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 5,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Gym page'),
            bottom: const TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [
              Tab(text: 'Details'), Tab(text: 'Photos'), Tab(text: 'Events'), Tab(text: 'Days off'), Tab(text: 'Entrance QR'),
            ]),
          ),
          body: const TabBarView(children: [_Details(), _Photos(), _Events(), _DaysOff(), _EntranceQr()]),
        ),
      );
}

/* ---------------------------------------------------------------- details */

class _Details extends StatefulWidget {
  const _Details();
  @override
  State<_Details> createState() => _DetailsState();
}

class _DetailsState extends State<_Details> {
  static const keys = [
    ('gym_name', 'Gym name', 1), ('gym_hours', 'Opening hours', 1), ('gym_phone', 'Phone', 1), ('gym_email', 'Email', 1),
    ('gym_address', 'Address', 2), ('gym_map_url', 'Google Maps link (https://…)', 1), ('gym_about', 'About the gym', 4),
  ];
  final _c = <String, TextEditingController>{};
  bool _busy = false;

  @override
  Widget build(BuildContext context) => Loader<List<Map<String, dynamic>>>(
        load: () async => (await Api.I.get('/settings')).list,
        builder: (context, rows, reload) {
          final v = {for (final r in rows) '${r['key']}': '${r['value']}'};
          for (final k in keys) {
            _c.putIfAbsent(k.$1, () => TextEditingController(text: v[k.$1] ?? ''));
          }
          return ListView(padding: const EdgeInsets.all(16), children: [
            Text('Shown on the public page and on bills.', style: context.tt.bodySmall),
            const SizedBox(height: 10),
            for (final k in keys) if (v.containsKey(k.$1))
              Padding(padding: const EdgeInsets.only(bottom: 10), child: TextField(controller: _c[k.$1], maxLines: k.$3, decoration: InputDecoration(labelText: k.$2))),
            FilledButton(onPressed: _busy ? null : () async {
              final changed = {for (final k in keys) if (_c[k.$1]!.text != (v[k.$1] ?? '')) k.$1: _c[k.$1]!.text.trim()};
              if (changed.isEmpty) return toast(context, 'Nothing changed');
              setState(() => _busy = true);
              await guard(context, () => Api.I.put('/settings', changed), success: 'Gym details saved');
              if (mounted) setState(() => _busy = false);
              reload();
            }, child: const Text('Save details')),
          ]);
        },
      );
}

/* ---------------------------------------------------------------- photos */

class _Photos extends StatefulWidget {
  const _Photos();
  @override
  State<_Photos> createState() => _PhotosState();
}

class _PhotosState extends State<_Photos> {
  final _key = GlobalKey<LoaderState<List<Map<String, dynamic>>>>();
  bool _busy = false;

  Future<void> _upload() async {
    final files = await ImagePicker().pickMultiImage(maxWidth: 2400, imageQuality: 85);
    if (files.isEmpty || !mounted) return;
    setState(() => _busy = true);
    var n = 0;
    for (final f in files) {
      try {
        await Api.I.upload('/site/photos', field: 'photo', bytes: await f.readAsBytes(), filename: f.name,
          fields: {'caption': f.name.replaceAll(RegExp(r'\.[^.]+$'), '').replaceAll(RegExp(r'[-_]+'), ' ')});
        n++;
      } catch (e) {
        if (mounted) toast(context, '${f.name}: $e', error: true);
      }
    }
    if (mounted) {
      setState(() => _busy = false);
      if (n > 0) toast(context, '$n ${n == 1 ? 'photo' : 'photos'} uploaded');
    }
    _key.currentState?.reload();
  }

  Future<void> _caption(Map p) async {
    final c = TextEditingController(text: p['caption'] ?? '');
    final v = await showDialog<String>(context: context, builder: (d) => AlertDialog(
      title: const Text('Caption'),
      content: TextField(controller: c, autofocus: true, maxLength: 200),
      actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(d, c.text), child: const Text('Save'))],
    ));
    if (v == null || !mounted) return;
    await guard(context, () => Api.I.patch('/site/photos/${p['id']}', {'caption': v.trim()}));
    _key.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        floatingActionButton: FloatingActionButton.extended(onPressed: _busy ? null : _upload,
          icon: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.add_photo_alternate_outlined),
          label: const Text('Upload photos')),
        body: Loader<List<Map<String, dynamic>>>(
          key: _key,
          load: () async => (await Api.I.get('/site/photos')).list,
          builder: (context, photos, reload) => ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 90), children: [
            Text('JPG, PNG or WebP, up to 5 MB each. The first photo is the cover on the public page.', style: context.tt.bodySmall),
            const SizedBox(height: 10),
            if (photos.isEmpty) const EmptyState(icon: Icons.photo_library_outlined, title: 'No photos yet', message: 'Show the floor, equipment, classes and changing rooms.'),
            GridView.count(
              crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 0.85,
              children: [
                for (var i = 0; i < photos.length; i++)
                  Card(clipBehavior: Clip.antiAlias, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Expanded(child: Stack(fit: StackFit.expand, children: [
                      Image.network(Api.I.absolute('${photos[i]['url']}'), fit: BoxFit.cover, errorBuilder: (_, _, _) => Container(color: context.tk.surface3)),
                      if (i == 0) const Positioned(left: 6, top: 6, child: Badge2('Cover', tone: 'blue', dot: false)),
                    ])),
                    InkWell(onTap: () => _caption(photos[i]), child: Padding(padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
                      child: Text('${photos[i]['caption'] ?? 'Add caption'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall))),
                    Row(children: [
                      IconButton(tooltip: 'Move earlier', onPressed: i == 0 ? null : () async {
                        await Future.wait([Api.I.patch('/site/photos/${photos[i]['id']}', {'sortOrder': i - 1}), Api.I.patch('/site/photos/${photos[i - 1]['id']}', {'sortOrder': i})]);
                        reload();
                      }, icon: const Icon(Icons.arrow_back, size: 18)),
                      const Spacer(),
                      IconButton(tooltip: 'Delete', onPressed: () async {
                        final ok = await confirm(context, title: 'Delete this photo?', confirmLabel: 'Delete', destructive: true);
                        if (ok == null || !context.mounted) return;
                        await guard(context, () => Api.I.delete('/site/photos/${photos[i]['id']}'), success: 'Photo deleted');
                        reload();
                      }, icon: const Icon(Icons.delete_outline, size: 18)),
                    ]),
                  ])),
              ],
            ),
          ]),
        ),
      );
}

/* ---------------------------------------------------------------- events */

class _Events extends StatefulWidget {
  const _Events();
  @override
  State<_Events> createState() => _EventsState();
}

class _EventsState extends State<_Events> {
  final _key = GlobalKey<LoaderState<List<Map<String, dynamic>>>>();

  Future<void> _edit([Map<String, dynamic>? e]) async {
    final title = TextEditingController(text: e?['title'] ?? ''), loc = TextEditingController(text: e?['location'] ?? ''), desc = TextEditingController(text: e?['description'] ?? '');
    var start = toDate(e?['starts_at']) ?? DateTime.now().add(const Duration(days: 7)).copyWith(hour: 7, minute: 0);
    DateTime? end = toDate(e?['ends_at']);
    var published = e?['is_published'] ?? true;

    Future<DateTime?> pick(BuildContext c, DateTime init) async {
      final d = await showDatePicker(context: c, firstDate: DateTime.now().subtract(const Duration(days: 365)), lastDate: DateTime.now().add(const Duration(days: 730)), initialDate: init);
      if (d == null || !c.mounted) return null;
      final t = await showTimePicker(context: c, initialTime: TimeOfDay.fromDateTime(init));
      return t == null ? null : DateTime(d.year, d.month, d.day, t.hour, t.minute);
    }

    final ok = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, builder: (c) => StatefulBuilder(builder: (c, set) => Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(c).viewInsets.bottom + 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(e == null ? 'New event or notice' : 'Edit event', style: c.tt.headlineSmall),
        const SizedBox(height: 10),
        TextField(controller: title, decoration: const InputDecoration(labelText: 'Title', hintText: 'Deadlift clinic')),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: () async { final d = await pick(c, start); if (d != null) set(() => start = d); }, child: Text('Starts ${dateTime(start)}'))),
          const SizedBox(width: 8),
          Expanded(child: OutlinedButton(onPressed: () async { final d = await pick(c, end ?? start.add(const Duration(hours: 2))); if (d != null) set(() => end = d); },
            child: Text(end == null ? 'Add end time' : 'Ends ${dateTime(end)}'))),
        ]),
        const SizedBox(height: 10),
        TextField(controller: loc, decoration: const InputDecoration(labelText: 'Where (optional)')),
        const SizedBox(height: 10),
        TextField(controller: desc, maxLines: 3, decoration: const InputDecoration(labelText: 'Details')),
        SwitchListTile(contentPadding: EdgeInsets.zero, value: published == true, onChanged: (v) => set(() => published = v), title: const Text('Show on the public page and member calendars')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(e == null ? 'Post event' : 'Save event')),
      ]),
    )));
    if (ok != true || !mounted) return;
    final body = {
      'title': title.text.trim(), 'startsAt': start.toUtc().toIso8601String(), 'endsAt': end?.toUtc().toIso8601String(),
      if (loc.text.trim().isNotEmpty) 'location': loc.text.trim(), if (desc.text.trim().isNotEmpty) 'description': desc.text.trim(), 'isPublished': published,
    };
    if (await guard(context, () => e == null ? Api.I.post('/site/events', body) : Api.I.put('/site/events/${e['id']}', body), success: e == null ? 'Event posted' : 'Event saved') != null) {
      _key.currentState?.reload();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        floatingActionButton: FloatingActionButton.extended(onPressed: () => _edit(), icon: const Icon(Icons.add), label: const Text('New event')),
        body: Loader<List<Map<String, dynamic>>>(
          key: _key,
          load: () async => (await Api.I.get('/site/events', {'scope': 'upcoming'})).list,
          builder: (context, events, reload) => ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 90), children: [
            if (events.isEmpty) const EmptyState(icon: Icons.campaign_outlined, title: 'No upcoming events', message: 'Post classes, challenges, timing changes or holiday notices.'),
            for (final e in events)
              Card(margin: const EdgeInsets.only(bottom: 8), child: ListTile(
                title: Text('${e['title']}'),
                subtitle: Text('${dateTime(e['starts_at'])}${e['location'] != null ? ' · ${e['location']}' : ''}'),
                leading: e['is_published'] == true ? const Icon(Icons.public) : const Icon(Icons.visibility_off_outlined),
                onTap: () => _edit(e),
                trailing: IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline), onPressed: () async {
                  final ok = await confirm(context, title: 'Delete "${e['title']}"?', confirmLabel: 'Delete', destructive: true);
                  if (ok == null || !context.mounted) return;
                  await guard(context, () => Api.I.delete('/site/events/${e['id']}'), success: 'Event deleted');
                  reload();
                }),
              )),
          ]),
        ),
      );
}

/* ---------------------------------------------------------------- days off */

class _DaysOff extends StatefulWidget {
  const _DaysOff();
  @override
  State<_DaysOff> createState() => _DaysOffState();
}

class _DaysOffState extends State<_DaysOff> {
  Set<int>? _weekly;

  @override
  Widget build(BuildContext context) => Loader<Map<String, dynamic>>(
        load: () async => (await Api.I.get('/site/days-off')).map,
        builder: (context, d, reload) {
          final saved = (d['weeklyOffDays'] as List).map((e) => toNum(e).toInt()).toSet();
          final weekly = _weekly ??= {...saved};
          final dirty = weekly.length != saved.length || !weekly.containsAll(saved);
          final holidays = (d['holidays'] as List).cast<Map>();
          final t = context.tk;
          return ListView(padding: const EdgeInsets.all(16), children: [
            Section(title: 'Weekly days off', child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text("Closed every week. Members can't check in; the days show on calendars and the public page. Tap a day to switch it.", style: context.tt.bodySmall),
              const SizedBox(height: 10),
              Row(children: [
                for (final w in week)
                  Expanded(child: GestureDetector(
                    onTap: () => setState(() => weekly.contains(w) ? weekly.remove(w) : weekly.add(w)),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 2), padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(color: weekly.contains(w) ? t.redSoft : t.surface, borderRadius: BorderRadius.circular(8), border: Border.all(color: t.lineStrong)),
                      child: Column(children: [
                        Text(dayShort[w], style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(weekly.contains(w) ? 'Closed' : 'Open', style: TextStyle(fontSize: 10.5, color: weekly.contains(w) ? t.red : t.green)),
                      ]),
                    ),
                  )),
              ]),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: !dirty || weekly.length == 7 ? null : () async {
                  await guard(context, () => Api.I.put('/site/days-off/weekly', {'days': weekly.toList()}), success: 'Weekly days off saved');
                  _weekly = null;
                  reload();
                },
                child: Text(weekly.length == 7 ? 'The gym must be open at least one day' : 'Save weekly days off'),
              ),
            ])),
            const SizedBox(height: 14),
            Section(
              title: 'Holidays and closures',
              trailing: TextButton.icon(icon: const Icon(Icons.add), label: const Text('Add'), onPressed: () async {
                final day = await showDatePicker(context: context, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 730)), initialDate: DateTime.now());
                if (day == null || !context.mounted) return;
                final reason = TextEditingController();
                final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
                  title: Text('Closed on ${date(day)}'),
                  content: TextField(controller: reason, autofocus: true, decoration: const InputDecoration(labelText: 'Reason', hintText: 'Diwali')),
                  actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Add closure'))],
                ));
                if (ok != true || !context.mounted) return;
                await guard(context, () => Api.I.post('/site/days-off/holidays', {'date': isoDate(day), if (reason.text.trim().isNotEmpty) 'reason': reason.text.trim()}), success: 'Holiday added');
                reload();
              }),
              padding: EdgeInsets.zero,
              child: holidays.isEmpty
                  ? const Padding(padding: EdgeInsets.all(16), child: Text('No holidays planned.'))
                  : Column(children: [
                      for (final h in holidays)
                        ListTile(
                          title: Text('${date(h['holiday_date'])}  ·  ${weekdayName(h['holiday_date'])}'),
                          subtitle: Text('${h['reason'] ?? 'Closed'}'),
                          trailing: isoDate(DateTime.now()).compareTo('${h['holiday_date']}') <= 0
                              ? IconButton(tooltip: 'Remove', icon: const Icon(Icons.delete_outline), onPressed: () async {
                                  await guard(context, () => Api.I.delete('/site/days-off/holidays/${h['holiday_date']}'));
                                  reload();
                                })
                              : Text('past', style: context.tt.labelSmall),
                        ),
                    ]),
            ),
            const SizedBox(height: 14),
            Text('How members see it', style: context.tt.labelMedium),
            const SizedBox(height: 6),
            WeekStrip(closed: saved),
          ]);
        },
      );
}

/* ---------------------------------------------------------------- entrance QR */

/// The code members scan at the door to check in from the app (setting attendance_qr_code)
class _EntranceQr extends StatelessWidget {
  const _EntranceQr();

  String _newCode() {
    const a = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random.secure();
    return 'GYM-${List.generate(8, (_) => a[r.nextInt(a.length)]).join()}';
  }

  @override
  Widget build(BuildContext context) => Loader<List<Map<String, dynamic>>>(
        load: () async => (await Api.I.get('/settings')).list,
        builder: (context, rows, reload) {
          final code = '${rows.firstWhere((r) => r['key'] == 'attendance_qr_code', orElse: () => {'value': ''})['value']}';
          return ListView(padding: const EdgeInsets.all(16), children: [
            Text('Print this QR and put it at the entrance. Members scan it in the app to check in, so nobody can check in from home.',
              style: context.tt.bodyMedium?.copyWith(color: context.tk.ink2)),
            const SizedBox(height: 16),
            if (code.isEmpty)
              const Note('No entrance code set: members can check in from the app without scanning.', tone: 'yellow')
            else
              Center(child: Column(children: [
                Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                  child: QrImageView(data: code, size: 240, backgroundColor: Colors.white)),
                const SizedBox(height: 10),
                SelectableText(code, style: numStyle(context, size: 26, weight: FontWeight.w700)),
                Text('Members without a camera can type this code.', style: context.tt.bodySmall),
              ])),
            const SizedBox(height: 18),
            FilledButton.icon(
              icon: const Icon(Icons.refresh),
              label: Text(code.isEmpty ? 'Create entrance code' : 'Replace with a new code'),
              onPressed: () async {
                if (code.isNotEmpty) {
                  final ok = await confirm(context, title: 'Replace the entrance code?', message: 'The printed QR stops working. Print the new one.', confirmLabel: 'Replace');
                  if (ok == null) return;
                }
                if (!context.mounted) return;
                await guard(context, () => Api.I.put('/settings', {'attendance_qr_code': _newCode()}), success: 'New entrance code created');
                reload();
              },
            ),
            if (code.isNotEmpty)
              TextButton(onPressed: () async {
                final ok = await confirm(context, title: 'Turn off the entrance code?', message: 'Members can then check in from anywhere.', confirmLabel: 'Turn off', destructive: true);
                if (ok == null || !context.mounted) return;
                await guard(context, () => Api.I.put('/settings', {'attendance_qr_code': ''}), success: 'Entrance code turned off');
                reload();
              }, child: const Text('Turn off')),
          ]);
        },
      );
}
