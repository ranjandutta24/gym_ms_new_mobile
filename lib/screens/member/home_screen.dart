import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../widgets/account.dart';
import '../../widgets/common.dart';
import '../../widgets/plate.dart';
import '../../widgets/routine.dart';
import '../scan_screen.dart';

class MemberHomeScreen extends StatefulWidget {
  const MemberHomeScreen({super.key});
  @override
  State<MemberHomeScreen> createState() => _MemberHomeScreenState();
}

class _MemberHomeScreenState extends State<MemberHomeScreen> {
  final _key = GlobalKey<LoaderState<Map<String, dynamic>>>();
  bool _busy = false;

  Future<Map<String, dynamic>> _load() async => (await Api.I.get('/me/dashboard')).map;

  /// Punch in / out. If the gym requires the entrance code, scan it and retry.
  Future<void> _punch(bool inside, {String? code}) async {
    setState(() => _busy = true);
    String? retryWith;
    try {
      await Api.I.post('/me/attendance/${inside ? 'punch-out' : 'punch-in'}', code != null ? {'qrCode': code} : {});
      if (mounted) toast(context, inside ? 'Punched out. Good session!' : 'Punched in. Have a great workout.');
      _key.currentState?.reload();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'INVALID_QR') {
        if (code != null) toast(context, "That code doesn't match the gym entrance.", error: true);
        retryWith = await ScanScreen.open(context, title: 'Scan the entrance QR', hint: 'Point the camera at the QR code at the gym entrance.');
      } else {
        toast(context, e, error: true);
        if (e.code == 'ALREADY_PUNCHED_IN' || e.code == 'NOT_PUNCHED_IN') _key.currentState?.reload();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (retryWith != null && mounted) await _punch(inside, code: retryWith);
  }

  String _greeting() {
    final h = DateTime.now().hour;
    return h < 12 ? 'Good morning' : h < 17 ? 'Good afternoon' : 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Brand(), actions: const [NotificationBell()]),
      body: Loader<Map<String, dynamic>>(key: _key, load: _load, builder: (context, d, _) {
        final t = context.tk;
        final m = (d['member'] as Map).cast<String, dynamic>();
        final att = (d['attendance'] as Map).cast<String, dynamic>();
        final dues = (d['dues'] as Map).cast<String, dynamic>();
        final overdue = (dues['overdue'] as List).cast<Map>();
        final upcoming = (dues['upcoming'] as List).cast<Map>();
        final inside = att['currentlyInside'] == true;
        final closed = d['gymClosedToday'] as String?;
        final active = m['membership_status'] == 'active';
        final blocked = !inside && (!active || closed != null);
        var fraction = 0.0;
        if (active && toDate(m['start_date']) != null && toDate(m['end_date']) != null) {
          final total = toDate(m['end_date'])!.difference(toDate(m['start_date'])!).inDays + 1;
          fraction = (toNum(m['days_left']) + 1) / total;
        }
        final since = toDate(att['punchedInAt']);
        final mins = inside && since != null ? DateTime.now().difference(since).inMinutes : 0;
        final workout = (d['todayWorkout'] as Map?)?.cast<String, dynamic>();
        final first = '${m['full_name'] ?? ''}'.split(' ').first;

        return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          Text('${_greeting()}, $first', style: context.tt.headlineLarge),
          Text('${m['member_code']} · ${inside ? 'in the gym since ${time(since)}' : 'not checked in'}', style: context.tt.bodySmall),
          const SizedBox(height: 16),
          Center(child: PunchPlate(
            inside: inside, blocked: blocked, busy: _busy, fraction: fraction,
            label: inside ? 'Punch out' : 'Punch in',
            sub: inside ? 'In for ${duration(mins)}' : blocked ? 'Not available' : 'Tap when you arrive',
            onTap: () {
              if (blocked) {
                toast(context, closed ?? 'You need an active membership to check in. Talk to the front desk to renew.', error: true);
              } else {
                _punch(inside);
              }
            },
          )),
          const SizedBox(height: 8),
          Text(
            closed != null ? '$closed.' : active ? '${m['plan_name']} plan · ${m['days_left']} days left, ends ${date(m['end_date'])}' : m['membership_status'] == 'frozen' ? 'Your membership is frozen.' : 'No active membership.',
            textAlign: TextAlign.center, style: context.tt.bodyMedium?.copyWith(color: t.ink2),
          ),
          const SizedBox(height: 18),
          StatGrid([
            ('Days this month', '${att['days_this_month']}', null),
            ('Time trained', duration(att['minutes_this_month']), null),
            ('Plan days left', active ? '${m['days_left']}' : '—', null),
            ('Balance due', money(dues['total']), overdue.isNotEmpty ? t.red : null),
          ]),
          const SizedBox(height: 14),
          Section(
            title: "Today's workout",
            child: workout != null
                ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${workout['bodyPart']}', style: context.tt.headlineMedium),
                    const SizedBox(height: 4),
                    WorkoutList(workout),
                  ])
                : Text(d['routineName'] != null ? 'Rest day in "${d['routineName']}". Recover well.' : 'No routine yet. Open the Routine tab to pick one.',
                    style: TextStyle(color: t.ink2)),
          ),
          if (overdue.isNotEmpty || upcoming.isNotEmpty) ...[
            const SizedBox(height: 14),
            Section(title: 'Payments due', padding: EdgeInsets.zero, child: Column(children: [
              for (final b in [...overdue, ...upcoming])
                ListTile(
                  title: Text(invoiceTypeLabel(b['invoice_type'])),
                  subtitle: Text(toNum(b['days_to_due']) < 0 ? 'Overdue since ${date(b['due_date'])}' : 'Due ${relDays(b['days_to_due'])} · ${date(b['due_date'])}',
                    style: TextStyle(color: toNum(b['days_to_due']) < 0 ? t.red : t.ink3)),
                  trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(money(b['balance_due']), style: numStyle(context, size: 17)),
                    StatusBadge(b['status']),
                  ]),
                ),
              Padding(padding: const EdgeInsets.all(12), child: Text('Pay at the front desk by cash, UPI or card.', style: context.tt.bodySmall)),
            ])),
          ],
        ]);
      }),
    );
  }
}
