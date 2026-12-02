import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';

class VisitsScreen extends StatelessWidget {
  const VisitsScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Visits')),
        body: PagedList(
          fetch: (page) => Api.I.get('/me/attendance', {'page': page, 'limit': 30}),
          empty: const EmptyState(icon: Icons.event_available_outlined, title: 'No visits yet', message: 'Punch in from Home when you reach the gym.'),
          itemBuilder: (context, a) {
            final d = toDate(a['attendance_date'])!;
            return ListTile(
              leading: Container(
                width: 46, padding: const EdgeInsets.symmetric(vertical: 4),
                decoration: BoxDecoration(color: context.tk.surface2, borderRadius: BorderRadius.circular(8)),
                child: Column(children: [
                  Text('${d.day}', style: numStyle(context, size: 20)),
                  Text(shortDate(d).split(' ').last, style: context.tt.labelSmall),
                ]),
              ),
              title: Text(weekdayName(d)),
              subtitle: Text('${time(a['punch_in_at'])} – ${a['punch_out_at'] != null ? time(a['punch_out_at']) : 'now'}'),
              trailing: a['currently_inside'] == true ? const Badge2('In the gym', tone: 'green') : Text(duration(a['duration_minutes']), style: numStyle(context, size: 17)),
            );
          },
        ),
      );
}
