import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../../widgets/routine.dart';

/// Workout templates: build once, assign to members (each gets an editable copy)
class AdminRoutinesScreen extends StatefulWidget {
  const AdminRoutinesScreen({super.key});
  @override
  State<AdminRoutinesScreen> createState() => _AdminRoutinesScreenState();
}

class _AdminRoutinesScreenState extends State<AdminRoutinesScreen> {
  final _key = GlobalKey<LoaderState<List<Map<String, dynamic>>>>();

  Future<void> _edit([Map<String, dynamic>? t]) async {
    final r = await Navigator.push<Map<String, dynamic>>(context, MaterialPageRoute(builder: (_) => RoutineEditorScreen(
      title: t == null ? 'New routine' : 'Edit routine',
      name: '${t?['name'] ?? 'New routine'}', days: routineDays(t?['days']),
      description: '${t?['description'] ?? ''}', isActive: t?['is_active'] ?? true,
    )));
    if (r == null || !mounted) return;
    final body = {...r, 'description': (r['description'] as String?)?.isEmpty == true ? null : r['description']};
    if (await guard(context, () => t == null ? Api.I.post('/routines/templates', body) : Api.I.put('/routines/templates/${t['id']}', body),
        success: t == null ? 'Routine created' : 'Routine saved') != null) {
      _key.currentState?.reload();
    }
  }

  Future<void> _assign(Map t) async {
    final picked = <Map<String, dynamic>>[];
    final ok = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, builder: (c) => StatefulBuilder(builder: (c, set) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Assign "${t['name']}"', style: c.tt.headlineSmall),
        const SizedBox(height: 8),
        const Note("Each member gets their own copy. They can adjust it; later changes to this template won't overwrite it."),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final m in picked) InputChip(label: Text('${m['full_name']}'), onDeleted: () => set(() => picked.remove(m))),
        ]),
        OutlinedButton.icon(onPressed: () async {
          final m = await pickMember(c, title: 'Add a member');
          if (m != null && !picked.any((p) => p['member_id'] == m['member_id'])) set(() => picked.add(m));
        }, icon: const Icon(Icons.person_add_alt), label: const Text('Add member')),
        const SizedBox(height: 10),
        FilledButton(onPressed: picked.isEmpty ? null : () => Navigator.pop(c, true), child: Text('Assign to ${picked.length} ${picked.length == 1 ? 'member' : 'members'}')),
      ]),
    )));
    if (ok != true || !mounted) return;
    final r = await guard(context, () => Api.I.post('/routines/templates/${t['id']}/assign', {'memberIds': picked.map((m) => m['member_id']).toList()}));
    if (r != null && mounted) {
      toast(context, 'Assigned to ${r.map['assigned']} members');
      _key.currentState?.reload();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Workout routines')),
        floatingActionButton: FloatingActionButton.extended(onPressed: () => _edit(), icon: const Icon(Icons.add), label: const Text('New routine')),
        body: Loader<List<Map<String, dynamic>>>(
          key: _key,
          load: () async => (await Api.I.get('/routines/templates')).list,
          builder: (context, list, _) => ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 90), children: [
            Text('Build weekly routines once, then assign them. Members can tweak their own copy.', style: context.tt.bodySmall),
            const SizedBox(height: 10),
            if (list.isEmpty) const EmptyState(icon: Icons.checklist, title: 'No routines yet', message: 'For example a 4-day split: Monday chest, Tuesday back, Thursday legs, Friday shoulders.'),
            for (final t in list)
              Card(margin: const EdgeInsets.only(bottom: 10), child: ExpansionTile(
                title: Text('${t['name']}', style: context.tt.titleLarge),
                subtitle: Text('${(t['days'] as List).length} training days · ${t['assigned_members']} members${t['is_active'] == true ? '' : ' · hidden'}'),
                childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                children: [
                  RoutineWeekView(days: routineDays(t['days']), compact: true),
                  Row(children: [
                    Expanded(child: FilledButton.icon(onPressed: () => _assign(t), icon: const Icon(Icons.group_add_outlined), label: const Text('Assign'))),
                    const SizedBox(width: 8),
                    Expanded(child: OutlinedButton.icon(onPressed: () => _edit(t), icon: const Icon(Icons.edit_outlined), label: const Text('Edit'))),
                    IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline), onPressed: () async {
                      final ok = await confirm(context, title: 'Delete "${t['name']}"?', message: 'Members who have it keep their own copy.', confirmLabel: 'Delete', destructive: true);
                      if (ok == null || !context.mounted) return;
                      if (await guard(context, () => Api.I.delete('/routines/templates/${t['id']}'), success: 'Routine deleted') != null) _key.currentState?.reload();
                    }),
                  ]),
                ],
              )),
          ]),
        ),
      );
}
