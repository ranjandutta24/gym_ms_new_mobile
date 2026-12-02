import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../../widgets/routine.dart';

/// Member's own routine: view the week, edit their copy, or pick one of the gym's routines
class RoutineScreen extends StatefulWidget {
  const RoutineScreen({super.key});
  @override
  State<RoutineScreen> createState() => _RoutineScreenState();
}

class _RoutineScreenState extends State<RoutineScreen> {
  final _key = GlobalKey<LoaderState<Map<String, dynamic>>>();

  Future<void> _edit(Map<String, dynamic>? routine) async {
    final r = await Navigator.push<Map<String, dynamic>>(context, MaterialPageRoute(builder: (_) => RoutineEditorScreen(
      title: routine == null ? 'Plan my routine' : 'Edit my routine',
      name: '${routine?['name'] ?? 'My routine'}',
      days: routineDays(routine?['days']),
    )));
    if (r == null || !mounted) return;
    await guard(context, () => Api.I.put('/me/routine', r), success: 'Routine saved');
    _key.currentState?.reload();
  }

  Future<void> _pick(bool hasRoutine) async {
    final list = await guard(context, () async => (await Api.I.get('/me/routine/templates')).list);
    if (list == null || !mounted) return;
    final chosen = await showModalBottomSheet<Map<String, dynamic>>(context: context, isScrollControlled: true, builder: (c) => SizedBox(
      height: MediaQuery.of(c).size.height * 0.8,
      child: list.isEmpty
          ? const EmptyState(title: 'No routines published yet', message: 'Ask a trainer at the front desk.')
          : ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
              Text("Choose a gym routine", style: c.tt.headlineSmall),
              if (hasRoutine) const Padding(padding: EdgeInsets.only(top: 8), child: Note('This replaces your current routine. You can edit the new one afterwards.', tone: 'yellow')),
              const SizedBox(height: 10),
              for (final t in list)
                Card(margin: const EdgeInsets.only(bottom: 8), child: ExpansionTile(
                  title: Text('${t['name']}', style: c.tt.titleLarge),
                  subtitle: Text('${(t['days'] as List).length} training days${t['description'] != null ? ' · ${t['description']}' : ''}'),
                  childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  children: [
                    RoutineWeekView(days: routineDays(t['days']), compact: true),
                    FilledButton(onPressed: () => Navigator.pop(c, t), child: const Text('Use this routine')),
                  ],
                )),
            ]),
    ));
    if (chosen == null || !mounted) return;
    await guard(context, () => Api.I.post('/me/routine/from-template', {'templateId': chosen['id']}), success: 'You\'re now following "${chosen['name']}"');
    _key.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My routine')),
      body: Loader<Map<String, dynamic>>(
        key: _key,
        load: () async => (await Api.I.get('/me/routine')).map,
        builder: (context, d, _) {
          final routine = (d['routine'] as Map?)?.cast<String, dynamic>();
          final today = (d['today'] as Map?)?.cast<String, dynamic>();
          final wd = toNum(d['weekday']).toInt();
          if (routine == null) {
            return ListView(padding: const EdgeInsets.all(16), children: [
              Card(child: EmptyState(
                icon: Icons.fitness_center, title: 'No routine yet',
                message: "Pick one of the gym's routines, or plan your own week: a body part and exercises for each training day.",
                action: Column(children: [
                  FilledButton.icon(onPressed: () => _pick(false), icon: const Icon(Icons.list_alt), label: const Text('Choose a gym routine')),
                  const SizedBox(height: 8),
                  OutlinedButton(onPressed: () => _edit(null), child: const Text('Plan my own')),
                ]),
              )),
            ]);
          }
          return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
            Text('${routine['name']}', style: context.tt.headlineMedium),
            if (routine['template_name'] != null) Text('Based on the gym\'s "${routine['template_name']}"', style: context.tt.bodySmall),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: FilledButton.icon(onPressed: () => _edit(routine), icon: const Icon(Icons.edit_outlined), label: const Text('Edit'))),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton.icon(onPressed: () => _pick(true), icon: const Icon(Icons.list_alt), label: const Text('Gym routines'))),
            ]),
            const SizedBox(height: 14),
            Section(
              title: "Today · ${dayNames[wd]}",
              child: today != null
                  ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${today['bodyPart']}', style: context.tt.headlineMedium), WorkoutList(today)])
                  : const Text('Rest day. Recover today; light stretching or a walk is fine.'),
            ),
            const SizedBox(height: 14),
            Text('This week', style: context.tt.titleLarge),
            const SizedBox(height: 8),
            RoutineWeekView(days: routineDays(routine['days']), today: wd),
            Text('Last updated ${dateTime(routine['updated_at'])}${routine['updated_by_admin'] == true ? ' by the gym' : ''}.', style: context.tt.labelSmall),
          ]);
        },
      ),
    );
  }
}
