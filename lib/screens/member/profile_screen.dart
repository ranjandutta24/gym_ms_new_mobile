import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../widgets/account.dart';
import '../../widgets/common.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _key = GlobalKey<LoaderState<Map<String, dynamic>>>();

  Future<void> _edit(Map<String, dynamic> p) async {
    final c = {
      'address': TextEditingController(text: p['address'] ?? ''),
      'emergencyContactName': TextEditingController(text: p['emergency_contact_name'] ?? ''),
      'emergencyContactPhone': TextEditingController(text: p['emergency_contact_phone'] ?? ''),
      'medicalNotes': TextEditingController(text: p['medical_notes'] ?? ''),
    };
    final ok = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, builder: (s) => Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(s).viewInsets.bottom + 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Contact and health', style: s.tt.headlineSmall),
        const SizedBox(height: 12),
        TextField(controller: c['address'], maxLines: 2, decoration: const InputDecoration(labelText: 'Address')),
        const SizedBox(height: 10),
        TextField(controller: c['emergencyContactName'], decoration: const InputDecoration(labelText: 'Emergency contact')),
        const SizedBox(height: 10),
        TextField(controller: c['emergencyContactPhone'], keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Their phone')),
        const SizedBox(height: 10),
        TextField(controller: c['medicalNotes'], maxLines: 3, decoration: const InputDecoration(labelText: 'Health notes for trainers', hintText: 'Injuries, conditions')),
        const SizedBox(height: 16),
        FilledButton(onPressed: () => Navigator.pop(s, true), child: const Text('Save profile')),
      ]),
    ));
    if (ok != true || !mounted) return;
    final body = {for (final e in c.entries) if (e.value.text.trim().isNotEmpty) e.key: e.value.text.trim()};
    if (body.isEmpty) return;
    await guard(context, () => Api.I.put('/me/profile', body), success: 'Profile saved');
    _key.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Profile')),
        body: Loader<Map<String, dynamic>>(
          key: _key,
          load: () async => (await Api.I.get('/me/profile')).map,
          builder: (context, p, _) => ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
            Row(children: [
              Avatar(p['full_name'], size: 56),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${p['full_name']}', style: context.tt.headlineMedium),
                Text('${p['member_code']} · member since ${date(p['registration_date'])}', style: context.tt.bodySmall),
              ])),
            ]),
            const SizedBox(height: 14),
            // member card: front desk scans this to check you in or out
            Section(title: 'Member card', child: Column(children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                child: QrImageView(data: '${p['member_code']}', size: 180, backgroundColor: Colors.white),
              ),
              const SizedBox(height: 8),
              Text('${p['member_code']}', style: numStyle(context, size: 26, weight: FontWeight.w700)),
              Text('Show this at the front desk to check in or out.', style: context.tt.bodySmall),
            ])),
            const SizedBox(height: 14),
            Section(title: 'Membership', child: Column(children: [
              Fact('Phone', p['phone']),
              Fact('Email', p['email']),
              Fact('Plan', p['plan_name'] ?? 'None'),
              Fact('Valid until', date(p['end_date'])),
              const SizedBox(height: 6),
              Text('To change your name, phone or email, ask the front desk.', style: context.tt.labelSmall),
            ])),
            const SizedBox(height: 14),
            Section(title: 'Contact and health', trailing: TextButton(onPressed: () => _edit(p), child: const Text('Edit')), child: Column(children: [
              Fact('Address', p['address']),
              Fact('Emergency contact', [p['emergency_contact_name'], p['emergency_contact_phone']].where((e) => e != null && '$e'.isNotEmpty).join(' · ')),
              Fact('Health notes', p['medical_notes']),
            ])),
            const SizedBox(height: 14),
            const DevicesSection(),
            const SizedBox(height: 14),
            const AppPrefsSection(),
          ]),
        ),
      );
}
