import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../widgets/account.dart';
import '../../widgets/common.dart';
import '../../widgets/plate.dart';
import 'members_screen.dart';

class DashboardScreen extends StatelessWidget {
  final void Function(int tab) onOpenTab;
  const DashboardScreen({super.key, required this.onOpenTab});

  Future<Map<String, dynamic>> _load() async {
    final r = await Future.wait([
      Api.I.get('/dashboard/stats'),
      Api.I.get('/dashboard/upcoming-dues', {'days': 7}),
      Api.I.get('/dashboard/overdue'),
      Api.I.get('/dashboard/attendance', {'days': 14}),
      Api.I.get('/dashboard/expiring-memberships'),
    ]);
    return {'s': r[0].map, 'up': r[1].list, 'over': r[2].list, 'att': r[3].list, 'exp': r[4].list};
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Today at the gym'), actions: const [NotificationBell()]),
      body: Loader<Map<String, dynamic>>(load: _load, builder: (context, d, _) {
        final s = (d['s'] as Map).cast<String, dynamic>();
        final t = context.tk;
        void member(Map m) => Navigator.push(context, MaterialPageRoute(builder: (_) => MemberDetailScreen(memberId: '${m['member_id']}')));
        return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
          Text('${weekdayName(DateTime.now())}, ${date(DateTime.now())}', style: context.tt.bodySmall),
          const SizedBox(height: 10),
          // signature: the floor scoreboard
          InkWell(
            onTap: () => onOpenTab(1),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: Plate.blue, borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                Text('${s['currently_inside'] ?? 0}', style: const TextStyle(fontFamily: display, fontWeight: FontWeight.w700, fontSize: 64, height: 1, color: Colors.white)),
                const SizedBox(width: 16),
                const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('On the floor now', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 16)),
                  Text('Members punched in and not yet out', style: TextStyle(color: Colors.white70, fontSize: 13)),
                ])),
                const Icon(Icons.chevron_right, color: Colors.white70),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          StatGrid([
            ('Check-ins today', '${s['today_checkins']}', null),
            ('Collected today', money(s['collected_today']), null),
            ('Active members', '${s['active_members']}', null),
            ('Waiting approval', '${s['pending_approvals']}', toNum(s['pending_approvals']) > 0 ? t.yellow : null),
            ('Outstanding dues', money(s['outstanding_dues']), null),
            ('Overdue bills', '${s['overdue_count']}', toNum(s['overdue_count']) > 0 ? t.red : null),
          ]),
          const SizedBox(height: 14),
          Section(title: 'Check-ins, last 14 days', child: Bars(
            data: (d['att'] as List).cast<Map>().map((e) => e.cast<String, dynamic>()).toList(),
            series: [('visits', t.blue)], labelEvery: 2,
            label: (e) => '${toDate(e['date'])!.day}',
          )),
          const SizedBox(height: 14),
          Section(title: 'Due in the next 7 days', padding: EdgeInsets.zero, child: _list(context, d['up'] as List, member,
            empty: 'Nothing due this week',
            trailing: (r) => Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(money(r['balance_due']), style: numStyle(context, size: 16)),
              Text(relDays(r['days_left']), style: context.tt.labelSmall),
            ]))),
          const SizedBox(height: 14),
          Section(title: 'Overdue', padding: EdgeInsets.zero, child: _list(context, (d['over'] as List).take(10).toList(), member,
            empty: 'Every member is paid up',
            trailing: (r) => Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(money(r['balance_due']), style: numStyle(context, size: 16)),
              Text('${r['days_overdue']} days late', style: TextStyle(color: t.red, fontSize: 12, fontWeight: FontWeight.w600)),
            ]))),
          const SizedBox(height: 14),
          Section(title: 'Plans ending in 15 days', padding: EdgeInsets.zero, child: _list(context, d['exp'] as List, member,
            empty: 'No plans ending soon',
            trailing: (r) => Text('${r['plan_name']}\n${date(r['end_date'])}', textAlign: TextAlign.end, style: context.tt.bodySmall))),
        ]);
      }),
    );
  }

  Widget _list(BuildContext context, List rows, void Function(Map) onTap, {required String empty, required Widget Function(Map) trailing}) {
    if (rows.isEmpty) return Padding(padding: const EdgeInsets.all(16), child: Text(empty, style: TextStyle(color: context.tk.ink3)));
    return Column(children: [
      for (final r in rows.cast<Map>())
        ListTile(title: Text('${r['full_name']}'), subtitle: Text('${r['member_code']} · ${r['phone'] ?? ''}'), trailing: trailing(r), onTap: () => onTap(r)),
    ]);
  }
}
