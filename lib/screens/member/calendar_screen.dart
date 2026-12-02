import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';

/// Month view: visits, gym closed days, events, bills due, routine day
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});
  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  void _shift(int n) => setState(() => _month = DateTime(_month.year, _month.month + n));

  @override
  Widget build(BuildContext context) {
    final isThisMonth = _month.year == DateTime.now().year && _month.month == DateTime.now().month;
    return Scaffold(
      appBar: AppBar(title: const Text('Calendar'), actions: [
        IconButton(tooltip: 'Previous month', onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left)),
        IconButton(tooltip: 'Next month', onPressed: () => _shift(1), icon: const Icon(Icons.chevron_right)),
      ]),
      body: Loader<Map<String, dynamic>>(
        key: ValueKey(isoMonth(_month)),
        load: () async => (await Api.I.get('/me/calendar', {'month': isoMonth(_month)})).map,
        builder: (context, d, _) {
          final days = (d['days'] as List).cast<Map>().map((e) => e.cast<String, dynamic>()).toList();
          final s = (d['summary'] as Map).cast<String, dynamic>();
          final lead = week.indexOf(toNum(days.first['weekday']).toInt());
          return ListView(padding: const EdgeInsets.fromLTRB(12, 0, 12, 24), children: [
            Row(children: [
              Text(monthLabel(_month), style: context.tt.headlineMedium),
              const Spacer(),
              if (!isThisMonth) TextButton(onPressed: () => setState(() => _month = DateTime(DateTime.now().year, DateTime.now().month)), child: const Text('Today')),
            ]),
            const SizedBox(height: 8),
            StatGrid([
              ('Days trained', '${s['daysTrained']}', null),
              ('Time trained', duration(s['minutes']), null),
              ('Gym closed', '${s['closedDays']} days', null),
              ('Bills due', '${s['billsDue']}', toNum(s['billsDue']) > 0 ? context.tk.yellow : null),
            ], columns: 4),
            const SizedBox(height: 10),
            const _Legend(),
            const SizedBox(height: 8),
            Card(child: Padding(
              padding: const EdgeInsets.all(6),
              child: Column(children: [
                Row(children: [for (final w in week) Expanded(child: Center(child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(dayShort[w], style: context.tt.labelSmall))))]),
                GridView.count(
                  crossAxisCount: 7, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), childAspectRatio: 0.78,
                  mainAxisSpacing: 3, crossAxisSpacing: 3,
                  children: [
                    for (var i = 0; i < lead; i++) const SizedBox(),
                    for (final day in days) _DayCell(day: day, onTap: () => _details(context, day)),
                  ],
                ),
              ]),
            )),
          ]);
        },
      ),
    );
  }

  void _details(BuildContext context, Map<String, dynamic> d) {
    final visit = (d['visit'] as Map?)?.cast<String, dynamic>();
    final workout = (d['workout'] as Map?)?.cast<String, dynamic>();
    final events = (d['events'] as List).cast<Map>();
    final bills = (d['bills'] as List).cast<Map>();
    showModalBottomSheet(context: context, builder: (c) => ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
      Text('${weekdayName(d['date'])}, ${date(d['date'])}', style: c.tt.headlineSmall),
      const SizedBox(height: 10),
      if (d['closed'] == true) Note('Gym closed${d['holiday'] != null ? ': ${d['holiday']}' : ''}', tone: 'red', icon: Icons.block),
      if (d['plan'] == null && d['closed'] != true) Text("Your membership doesn't cover this day.", style: c.tt.bodySmall),
      _row(c, Icons.fitness_center, 'Workout', d['closed'] == true ? 'No training, the gym is closed.' : workout != null ? '${workout['bodyPart']} · ${workout['exercises']} exercises' : 'Rest day'),
      _row(c, Icons.event_available, 'Visit', visit != null ? 'Checked in ${time(visit['first_in'])} · ${visit['inside'] == true ? 'still in the gym' : '${duration(visit['minutes'])} trained'}' : 'No visit'),
      for (final e in events) _row(c, Icons.campaign_outlined, '${e['title']}', '${time(e['starts_at'])}${e['location'] != null ? ' · ${e['location']}' : ''}${e['description'] != null ? '\n${e['description']}' : ''}'),
      for (final b in bills) _row(c, Icons.receipt_long_outlined, 'Bill ${b['invoice_no']}', '${money(b['status'] == 'paid' ? b['total_amount'] : b['balance_due'])} · ${titleCase(b['status'] == 'unpaid' ? 'due' : b['status'])}'),
    ]));
  }

  Widget _row(BuildContext c, IconData icon, String title, String sub) => ListTile(contentPadding: EdgeInsets.zero, leading: Icon(icon), title: Text(title), subtitle: Text(sub));
}

class _DayCell extends StatelessWidget {
  final Map<String, dynamic> day;
  final VoidCallback onTap;
  const _DayCell({required this.day, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = context.tk;
    final visit = day['visit'] as Map?;
    final closed = day['closed'] == true;
    final today = day['isToday'] == true;
    final workout = (day['workout'] as Map?)?['bodyPart'];
    final bills = (day['bills'] as List);
    final late = bills.any((b) => b['status'] == 'overdue');
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: closed ? t.surface3 : visit != null ? t.greenSoft : t.surface,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: today ? Plate.yellow : t.line, width: today ? 2 : 1),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${toDate(day['date'])!.day}', style: TextStyle(fontFamily: display, fontWeight: FontWeight.w700, fontSize: 15,
            color: day['plan'] == null ? t.ink3 : t.ink)),
          const Spacer(),
          if (closed) Text('Closed', maxLines: 1, overflow: TextOverflow.clip, style: TextStyle(fontSize: 9, color: t.ink2))
          else if (workout != null) Text('$workout', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 9, height: 1.1, color: t.ink2)),
          const SizedBox(height: 2),
          Row(children: [
            if (visit != null) _dot(Plate.green),
            if ((day['events'] as List).isNotEmpty) _dot(Plate.blue),
            if (bills.isNotEmpty) _dot(late ? Plate.red : Plate.yellow),
          ]),
        ]),
      ),
    );
  }

  Widget _dot(Color c) => Container(width: 7, height: 7, margin: const EdgeInsets.only(right: 3), decoration: BoxDecoration(color: c, shape: BoxShape.circle));
}

class _Legend extends StatelessWidget {
  const _Legend();
  @override
  Widget build(BuildContext context) {
    Widget item(Color c, String l) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 9, height: 9, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 4),
          Text(l, style: context.tt.labelSmall),
        ]);
    return Wrap(spacing: 12, runSpacing: 4, children: [
      item(Plate.green, 'Trained'), item(Plate.blue, 'Event'), item(Plate.yellow, 'Bill due'), item(context.tk.lineStrong, 'Gym closed'),
    ]);
  }
}
