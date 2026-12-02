import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';

/// Public gym page (no login): photos, plans, events, timings, contact.
class GymOverviewScreen extends StatelessWidget {
  const GymOverviewScreen({super.key});

  Future<Map<String, dynamic>> _load() async => (await Api.I.get('/public/overview')).map;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('The gym')),
      body: Loader<Map<String, dynamic>>(load: _load, builder: (context, d, _) {
        final gym = (d['gym'] as Map).cast<String, dynamic>();
        final photos = (d['photos'] as List).cast<Map>();
        final plans = (d['plans'] as List).cast<Map>();
        final events = (d['events'] as List).cast<Map>();
        final off = ((d['daysOff'] as Map)['weekly'] as List).cast<num>().map((e) => e.toInt()).toSet();
        final holidays = ((d['daysOff'] as Map)['holidays'] as List).cast<Map>();
        final t = context.tk;
        return ListView(padding: const EdgeInsets.only(bottom: 32), children: [
          if (photos.isNotEmpty)
            SizedBox(height: 220, child: PageView(children: [
              for (final p in photos)
                Stack(fit: StackFit.expand, children: [
                  Image.network(Api.I.absolute('${p['url']}'), fit: BoxFit.cover, errorBuilder: (_, _, _) => Container(color: t.surface3)),
                  if (p['caption'] != null)
                    Positioned(left: 0, right: 0, bottom: 0, child: Container(
                      padding: const EdgeInsets.fromLTRB(16, 24, 16, 10),
                      decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black54])),
                      child: Text('${p['caption']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500)),
                    )),
                ]),
            ])),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Badge2(d['openToday'] == true ? 'Open today${'${gym['hours']}'.isNotEmpty ? ' · ${gym['hours']}' : ''}' : 'Closed today',
                tone: d['openToday'] == true ? 'green' : 'red'),
              const SizedBox(height: 10),
              Text('${gym['name']}', style: context.tt.displayMedium),
              if ('${gym['about']}'.isNotEmpty) ...[const SizedBox(height: 6), Text('${gym['about']}', style: context.tt.bodyLarge?.copyWith(color: t.ink2))],
              const SizedBox(height: 22),
              Text('Membership plans', style: context.tt.headlineSmall),
              Text('Pay monthly at the front desk. One-time registration fee ${money(gym['default_registration_fee'])}.', style: context.tt.bodySmall),
              const SizedBox(height: 10),
              Card(child: Column(children: [
                for (var i = 0; i < plans.length; i++) ...[
                  if (i > 0) const Divider(),
                  _PlanRow(plans[i].cast<String, dynamic>()),
                ],
              ])),
              if (events.isNotEmpty) ...[
                const SizedBox(height: 22),
                Text('Upcoming events', style: context.tt.headlineSmall),
                const SizedBox(height: 10),
                for (final e in events) Padding(padding: const EdgeInsets.only(bottom: 8), child: EventCard(e.cast<String, dynamic>())),
              ],
              const SizedBox(height: 22),
              Text('Timings', style: context.tt.headlineSmall),
              if ('${gym['hours']}'.isNotEmpty) Text('${gym['hours']}', style: context.tt.bodyMedium?.copyWith(color: t.ink2)),
              const SizedBox(height: 10),
              WeekStrip(closed: off),
              if (holidays.isNotEmpty) ...[
                const SizedBox(height: 12),
                for (final h in holidays)
                  Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(children: [
                    Expanded(child: Text('${date(h['holiday_date'])}  ${weekdayName(h['holiday_date'])}')),
                    Text('${h['reason'] ?? 'Closed'}', style: TextStyle(color: t.ink2)),
                  ])),
              ],
              const SizedBox(height: 22),
              Text('Find us', style: context.tt.headlineSmall),
              const SizedBox(height: 6),
              if ('${gym['address']}'.isNotEmpty) _Contact(Icons.place_outlined, '${gym['address']}', '${gym['map_url'] ?? ''}'.startsWith('https://') ? '${gym['map_url']}' : null),
              if ('${gym['phone']}'.isNotEmpty) _Contact(Icons.phone_outlined, '${gym['phone']}', 'tel:${'${gym['phone']}'.replaceAll(' ', '')}'),
              if ('${gym['email']}'.isNotEmpty) _Contact(Icons.mail_outline, '${gym['email']}', 'mailto:${gym['email']}'),
            ]),
          ),
        ]);
      }),
    );
  }
}

/// Plans carry a plate: the longer the commitment, the heavier the plate
Color planColor(num months) => months <= 1 ? Plate.green : months <= 3 ? Plate.yellow : months <= 6 ? Plate.blue : Plate.red;

class _PlanRow extends StatelessWidget {
  final Map<String, dynamic> p;
  const _PlanRow(this.p);
  @override
  Widget build(BuildContext context) {
    final m = toNum(p['duration_months']);
    final c = planColor(m);
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(children: [
        Container(
          width: 52, height: 52, alignment: Alignment.center,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: Color.lerp(c, Colors.black, 0.2)!, width: 4)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('$m', style: TextStyle(fontFamily: display, fontWeight: FontWeight.w700, fontSize: 19, height: 1, color: c == Plate.yellow ? const Color(0xFF1B2229) : Colors.white)),
            Text(m == 1 ? 'month' : 'months', style: TextStyle(fontSize: 8, fontWeight: FontWeight.w600, color: c == Plate.yellow ? const Color(0xFF1B2229) : Colors.white)),
          ]),
        ),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${p['name']}', style: context.tt.titleLarge),
          if (p['description'] != null) Text('${p['description']}', style: context.tt.bodySmall),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(money(p['monthly_fee']), style: numStyle(context, size: 20)),
          Text('per month', style: context.tt.labelSmall),
        ]),
      ]),
    );
  }
}

class EventCard extends StatelessWidget {
  final Map<String, dynamic> e;
  const EventCard(this.e, {super.key});
  @override
  Widget build(BuildContext context) {
    final d = toDate(e['starts_at'])!;
    return Card(child: Padding(
      padding: const EdgeInsets.all(14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 54, padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(color: Plate.blue, borderRadius: BorderRadius.circular(8)),
          child: Column(children: [
            Text('${d.day}', style: const TextStyle(fontFamily: display, fontWeight: FontWeight.w700, fontSize: 24, color: Colors.white, height: 1)),
            Text(shortDate(d).split(' ').last, style: const TextStyle(fontSize: 11, color: Colors.white70)),
          ]),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${e['title']}', style: context.tt.titleLarge),
          Text('${weekdayName(d)}, ${time(e['starts_at'])}${e['ends_at'] != null ? ' – ${time(e['ends_at'])}' : ''}${e['location'] != null ? ' · ${e['location']}' : ''}',
            style: context.tt.bodySmall),
          if (e['description'] != null) ...[const SizedBox(height: 4), Text('${e['description']}')],
        ])),
      ]),
    ));
  }
}

/// Mon..Sun with open / closed
class WeekStrip extends StatelessWidget {
  final Set<int> closed;
  const WeekStrip({super.key, required this.closed});
  @override
  Widget build(BuildContext context) {
    final t = context.tk;
    final today = apiWeekday(DateTime.now());
    return Row(children: [
      for (final w in week)
        Expanded(child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: closed.contains(w) ? t.redSoft : t.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: w == today ? Plate.yellow : t.line, width: w == today ? 2 : 1),
          ),
          child: Column(children: [
            Text(dayShort[w], style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(closed.contains(w) ? 'Closed' : 'Open', style: TextStyle(fontSize: 10.5, color: closed.contains(w) ? t.red : t.green)),
          ]),
        )),
    ]);
  }
}

class _Contact extends StatelessWidget {
  final IconData icon;
  final String text;
  final String? link;
  const _Contact(this.icon, this.text, this.link);
  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon, color: context.tk.blue),
        title: Text(text, style: const TextStyle(fontWeight: FontWeight.w500)),
        trailing: link != null ? const Icon(Icons.open_in_new, size: 18) : null,
        onTap: link == null ? null : () => launchUrl(Uri.parse(link!), mode: LaunchMode.externalApplication),
      );
}
