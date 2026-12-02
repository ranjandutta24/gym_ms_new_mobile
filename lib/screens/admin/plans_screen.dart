import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../public/gym_overview_screen.dart' show planColor;

class PlansScreen extends StatefulWidget {
  const PlansScreen({super.key});
  @override
  State<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends State<PlansScreen> {
  final _key = GlobalKey<LoaderState<List<Map<String, dynamic>>>>();

  Future<void> _edit([Map<String, dynamic>? p]) async {
    final name = TextEditingController(text: p?['name'] ?? '');
    final months = TextEditingController(text: '${p?['duration_months'] ?? 1}');
    final fee = TextEditingController(text: p == null ? '' : '${toNum(p['monthly_fee'])}');
    final desc = TextEditingController(text: p?['description'] ?? '');
    var active = p?['is_active'] ?? true;
    final ok = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, builder: (c) => StatefulBuilder(builder: (c, set) => Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(c).viewInsets.bottom + 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(p == null ? 'New plan' : 'Edit plan', style: c.tt.headlineSmall),
        const SizedBox(height: 12),
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Name', hintText: 'Quarterly')),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: TextField(controller: months, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Length (months)'))),
          const SizedBox(width: 10),
          Expanded(child: TextField(controller: fee, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Fee per month (₹)'))),
        ]),
        const SizedBox(height: 10),
        TextField(controller: desc, decoration: const InputDecoration(labelText: 'Description')),
        SwitchListTile(contentPadding: EdgeInsets.zero, value: active == true, onChanged: (v) => set(() => active = v), title: const Text('Offer this plan to new members')),
        if (p != null) const Padding(padding: EdgeInsets.only(bottom: 10), child: Note('Price changes apply to new memberships only.')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(p == null ? 'Create plan' : 'Save plan')),
      ]),
    )));
    if (ok != true || !mounted) return;
    final body = {
      'name': name.text.trim(), 'durationMonths': int.tryParse(months.text) ?? 1, 'monthlyFee': num.tryParse(fee.text) ?? 0,
      if (desc.text.trim().isNotEmpty) 'description': desc.text.trim(), 'isActive': active,
    };
    if (await guard(context, () => p == null ? Api.I.post('/plans', body) : Api.I.put('/plans/${p['id']}', body), success: p == null ? 'Plan created' : 'Plan saved') != null) {
      _key.currentState?.reload();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Plans')),
        floatingActionButton: FloatingActionButton.extended(onPressed: () => _edit(), icon: const Icon(Icons.add), label: const Text('New plan')),
        body: Loader<List<Map<String, dynamic>>>(
          key: _key,
          load: () async => (await Api.I.get('/plans', {'all': 'true'})).list,
          builder: (context, plans, _) => ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 90), children: [
            if (plans.isEmpty) const EmptyState(icon: Icons.fitness_center, title: 'No plans yet'),
            if (plans.isNotEmpty) Card(child: Column(children: [
              for (final p in plans) ListTile(
                leading: CircleAvatar(backgroundColor: planColor(toNum(p['duration_months'])), child: Text('${p['duration_months']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
                title: Text('${p['name']}'),
                subtitle: Text('${money(p['monthly_fee'])}/month · ${money(p['total_price'])} total · ${p['active_members']} members'),
                trailing: p['is_active'] == true ? const Badge2('Offered', tone: 'green') : const Badge2('Hidden'),
                onTap: () => _edit(p),
              ),
            ])),
          ]),
        ),
      );
}
