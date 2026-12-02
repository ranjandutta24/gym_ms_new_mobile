import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/theme.dart';
import 'common.dart';

/// Routine JSON (same as the API):
/// { name, days: [{ weekday: 0..6, bodyPart, exercises: [{ name, sets, reps, notes }] }] }
List<Map<String, dynamic>> routineDays(dynamic days) =>
    ((days as List?) ?? const []).map((e) => (e as Map).cast<String, dynamic>()).toList();

const bodyPartSuggestions = ['Chest and triceps', 'Back and biceps', 'Legs', 'Shoulders and core', 'Full body', 'Upper body', 'Lower body', 'Cardio', 'Mobility'];

/// Exercises of one day
class WorkoutList extends StatelessWidget {
  final Map<String, dynamic> day;
  const WorkoutList(this.day, {super.key});
  @override
  Widget build(BuildContext context) {
    final ex = routineDays(day['exercises']);
    if (ex.isEmpty) return Text('No exercises listed.', style: context.tt.bodySmall);
    return Column(children: [
      for (var i = 0; i < ex.length; i++)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 24, child: Text('${i + 1}.', style: TextStyle(color: context.tk.ink3, fontWeight: FontWeight.w600))),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${ex[i]['name']}', style: const TextStyle(fontWeight: FontWeight.w600)),
              if ((ex[i]['notes'] ?? '').toString().isNotEmpty) Text('${ex[i]['notes']}', style: context.tt.bodySmall),
            ])),
            Text([if (ex[i]['sets'] != null) '${ex[i]['sets']} ×', if (ex[i]['reps'] != null) '${ex[i]['reps']}'].join(' '),
              style: numStyle(context, size: 16)),
          ]),
        ),
    ]);
  }
}

/// Mon..Sun overview
class RoutineWeekView extends StatelessWidget {
  final List<Map<String, dynamic>> days;
  final int? today;
  final bool compact;
  const RoutineWeekView({super.key, required this.days, this.today, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final t = context.tk;
    final by = {for (final d in days) toNum(d['weekday']).toInt(): d};
    return Column(children: [
      for (final w in week)
        Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: by[w] == null ? t.surface2 : t.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: today == w ? Plate.yellow : t.line, width: today == w ? 2 : 1),
          ),
          child: Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              initiallyExpanded: !compact && today == w,
              enabled: by[w] != null,
              shape: const Border(), collapsedShape: const Border(),
              leading: Container(width: 4, height: 34, decoration: BoxDecoration(color: by[w] == null ? t.lineStrong : Plate.blue, borderRadius: BorderRadius.circular(2))),
              title: Text(by[w] == null ? 'Rest' : '${by[w]!['bodyPart']}', style: TextStyle(fontFamily: display, fontSize: 18, fontWeight: FontWeight.w600, color: by[w] == null ? t.ink3 : t.ink)),
              subtitle: Text('${dayNames[w]}${today == w ? ' · today' : ''}${by[w] != null ? ' · ${routineDays(by[w]!['exercises']).length} exercises' : ''}',
                style: context.tt.bodySmall),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              children: [if (by[w] != null) WorkoutList(by[w]!)],
            ),
          ),
        ),
    ]);
  }
}

/// Full-screen editor. Pops with { name, days, description?, isActive? } or null.
class RoutineEditorScreen extends StatefulWidget {
  final String title;
  final String name;
  final List<Map<String, dynamic>> days;
  final String? description; // admin templates only
  final bool? isActive;      // admin templates only
  const RoutineEditorScreen({super.key, required this.title, required this.name, required this.days, this.description, this.isActive});

  @override
  State<RoutineEditorScreen> createState() => _RoutineEditorScreenState();
}

class _RoutineEditorScreenState extends State<RoutineEditorScreen> {
  late final _name = TextEditingController(text: widget.name);
  late final _desc = TextEditingController(text: widget.description ?? '');
  late bool _active = widget.isActive ?? true;
  int _wd = 1;
  int _seq = 0;
  // weekday -> { bodyPart, exercises: [{ _k, name, sets, reps, notes }] }
  late final Map<int, Map<String, dynamic>> _days = {
    for (final d in widget.days)
      toNum(d['weekday']).toInt(): {
        'bodyPart': '${d['bodyPart'] ?? ''}',
        'exercises': routineDays(d['exercises']).map((e) => {...e, '_k': _seq++}).toList(),
      },
  };

  List<Map<String, dynamic>> get _ex => (_days[_wd]!['exercises'] as List).cast<Map<String, dynamic>>();

  void _save() {
    final name = _name.text.trim();
    if (name.length < 2) return toast(context, 'Give the routine a name', error: true);
    final out = <Map<String, dynamic>>[];
    for (final w in week) {
      final d = _days[w];
      if (d == null) continue;
      final part = '${d['bodyPart']}'.trim();
      if (part.isEmpty) return toast(context, 'Add a body part for ${dayNames[w]} or make it a rest day', error: true);
      out.add({
        'weekday': w,
        'bodyPart': part,
        'exercises': [
          for (final e in (d['exercises'] as List).cast<Map<String, dynamic>>())
            if ('${e['name'] ?? ''}'.trim().isNotEmpty)
              {
                'name': '${e['name']}'.trim(),
                'sets': e['sets'] == null || '${e['sets']}' == '' ? null : int.tryParse('${e['sets']}'),
                'reps': '${e['reps'] ?? ''}'.trim().isEmpty ? null : '${e['reps']}'.trim(),
                'notes': '${e['notes'] ?? ''}'.trim().isEmpty ? null : '${e['notes']}'.trim(),
              },
        ],
      });
    }
    Navigator.pop(context, {
      'name': name, 'days': out,
      if (widget.description != null) 'description': _desc.text.trim(),
      if (widget.isActive != null) 'isActive': _active,
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tk;
    final cur = _days[_wd];
    return Scaffold(
      appBar: AppBar(title: Text(widget.title), actions: [
        Padding(padding: const EdgeInsets.only(right: 8), child: FilledButton(onPressed: _save, child: const Text('Save'))),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: _name, maxLength: 100, decoration: const InputDecoration(labelText: 'Routine name', counterText: '')),
        if (widget.description != null) ...[
          const SizedBox(height: 10),
          TextField(controller: _desc, maxLines: 2, maxLength: 1000, decoration: const InputDecoration(labelText: 'Description', hintText: "Who it's for, goals", counterText: '')),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: _active, onChanged: (v) => setState(() => _active = v), title: const Text('Members can pick this routine themselves')),
        ],
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final w in week)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  selected: _wd == w,
                  onSelected: (_) => setState(() => _wd = w),
                  label: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(dayShort[w], style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(_days[w] == null ? 'Rest' : ('${_days[w]!['bodyPart']}'.split(' ').first.isEmpty ? '…' : '${_days[w]!['bodyPart']}'.split(' ').first),
                      style: TextStyle(fontSize: 10.5, color: t.ink3)),
                  ]),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 14),
        if (cur == null)
          Card(child: EmptyState(
            icon: Icons.self_improvement_outlined, title: '${dayNames[_wd]} is a rest day',
            action: FilledButton.icon(
              onPressed: () => setState(() => _days[_wd] = {'bodyPart': '', 'exercises': [{'_k': _seq++, 'name': '', 'sets': 3, 'reps': '10'}]}),
              icon: const Icon(Icons.add), label: Text('Plan a workout for ${dayNames[_wd]}'),
            ),
          ))
        else ...[
          TextFormField(
            key: ValueKey('bp$_wd-${cur['bodyPart'] is String && bodyPartSuggestions.contains(cur['bodyPart']) ? cur['bodyPart'] : ''}'), initialValue: '${cur['bodyPart']}', maxLength: 80,
            decoration: InputDecoration(labelText: '${dayNames[_wd]}: body part', counterText: ''),
            onChanged: (v) => cur['bodyPart'] = v,
          ),
          Wrap(spacing: 6, children: [
            for (final s in bodyPartSuggestions)
              ActionChip(label: Text(s), onPressed: () => setState(() => cur['bodyPart'] = s)),
          ]),
          const SizedBox(height: 12),
          for (var i = 0; i < _ex.length; i++) _ExerciseCard(
            key: ValueKey('ex${_ex[i]['_k']}'),
            e: _ex[i], index: i, count: _ex.length,
            onMove: (dir) => setState(() { final x = _ex.removeAt(i); _ex.insert(i + dir, x); }),
            onDelete: () => setState(() => _ex.removeAt(i)),
          ),
          Row(children: [
            OutlinedButton.icon(
              onPressed: _ex.length >= 25 ? null : () => setState(() => _ex.add({'_k': _seq++, 'name': '', 'sets': 3, 'reps': '10'})),
              icon: const Icon(Icons.add), label: const Text('Add exercise'),
            ),
            const Spacer(),
            TextButton.icon(onPressed: () => setState(() => _days.remove(_wd)), icon: const Icon(Icons.delete_outline), label: const Text('Make rest day')),
          ]),
        ],
      ]),
    );
  }
}

class _ExerciseCard extends StatelessWidget {
  final Map<String, dynamic> e;
  final int index, count;
  final void Function(int dir) onMove;
  final VoidCallback onDelete;
  const _ExerciseCard({super.key, required this.e, required this.index, required this.count, required this.onMove, required this.onDelete});

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 8),
          child: Column(children: [
            Row(children: [
              Expanded(child: TextFormField(initialValue: '${e['name'] ?? ''}', decoration: InputDecoration(labelText: 'Exercise ${index + 1}', hintText: 'Bench press'),
                onChanged: (v) => e['name'] = v)),
              IconButton(tooltip: 'Move up', onPressed: index == 0 ? null : () => onMove(-1), icon: const Icon(Icons.arrow_upward, size: 20)),
              IconButton(tooltip: 'Move down', onPressed: index == count - 1 ? null : () => onMove(1), icon: const Icon(Icons.arrow_downward, size: 20)),
              IconButton(tooltip: 'Remove', onPressed: onDelete, icon: const Icon(Icons.delete_outline, size: 20)),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              SizedBox(width: 80, child: TextFormField(initialValue: e['sets'] == null ? '' : '${e['sets']}', keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Sets'), onChanged: (v) => e['sets'] = v)),
              const SizedBox(width: 8),
              Expanded(child: TextFormField(initialValue: '${e['reps'] ?? ''}', decoration: const InputDecoration(labelText: 'Reps / time', hintText: '8-12'),
                onChanged: (v) => e['reps'] = v)),
              const SizedBox(width: 8),
            ]),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextFormField(initialValue: '${e['notes'] ?? ''}', decoration: const InputDecoration(labelText: 'Notes (optional)'), onChanged: (v) => e['notes'] = v),
            ),
          ]),
        ),
      );
}
