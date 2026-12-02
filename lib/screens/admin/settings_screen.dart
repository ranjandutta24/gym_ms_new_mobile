import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../widgets/account.dart';
import '../../widgets/common.dart';

/// Rules the app and the nightly tasks follow + the admin's own account
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static const groups = [
    ('Gym', [('default_registration_fee', 'Registration fee (₹)', 'Pre-filled when registering a member')]),
    ('Sign-in and sessions', [
      ('session_idle_timeout_minutes', 'Sign out after inactivity, web (min)', null),
      ('session_max_lifetime_hours', 'Longest web session (hours)', null),
      ('mobile_session_idle_timeout_minutes', 'Sign out after inactivity, app (min)', '1440 = one day'),
      ('mobile_session_max_days', 'Longest app session (days)', null),
      ('max_failed_logins', 'Wrong passwords before lock', null),
      ('lockout_minutes', 'Lock duration (min)', null),
    ]),
    ('Bills and reminders', [
      ('bill_due_days', 'Days to pay a bill', 'Due date = bill date + this'),
      ('due_reminder_days', 'Remind members (days before due)', null),
      ('upcoming_due_window_days', 'Dashboard "due soon" window (days)', null),
      ('late_fee_amount', 'Late fee (₹)', '0 = no late fee'),
      ('late_fee_grace_days', 'Grace days before late fee', null),
    ]),
    ('Attendance and memberships', [
      ('block_attendance_on_overdue', 'Block check-in when a bill is overdue', 'bool'),
      ('auto_punch_out_hours', 'Auto punch-out after (hours)', null),
      ('auto_deactivate_after_days', 'Deactivate members (days after plan ends)', null),
    ]),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Settings')),
        body: Loader<Map<String, dynamic>>(
          load: () async {
            final r = await Future.wait([Api.I.get('/settings'), Api.I.get('/jobs')]);
            return {'s': {for (final x in r[0].list) '${x['key']}': '${x['value']}'}, 'jobs': r[1].list};
          },
          builder: (context, d, reload) {
            final s = (d['s'] as Map).cast<String, String>();
            Future<void> save(String key, String value) async {
              await guard(context, () => Api.I.put('/settings', {key: value}), success: 'Saved');
              reload();
            }
            return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
              for (final g in groups) ...[
                Section(title: g.$1, padding: EdgeInsets.zero, child: Column(children: [
                  for (final k in g.$2) if (s.containsKey(k.$1))
                    k.$3 == 'bool'
                        ? SwitchListTile(title: Text(k.$2), value: s[k.$1] == '1', onChanged: (v) => save(k.$1, v ? '1' : '0'))
                        : ListTile(
                            title: Text(k.$2), subtitle: k.$3 == null ? null : Text(k.$3!),
                            trailing: Text(s[k.$1] ?? '', style: numStyle(context, size: 18)),
                            onTap: () async {
                              final c = TextEditingController(text: s[k.$1]);
                              final v = await showDialog<String>(context: context, builder: (dc) => AlertDialog(
                                title: Text(k.$2),
                                content: TextField(controller: c, autofocus: true, keyboardType: TextInputType.number),
                                actions: [TextButton(onPressed: () => Navigator.pop(dc), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(dc, c.text.trim()), child: const Text('Save'))],
                              ));
                              if (v != null && v != s[k.$1]) await save(k.$1, v);
                            },
                          ),
                ])),
                const SizedBox(height: 14),
              ],
              Section(title: 'Automatic tasks', padding: EdgeInsets.zero, child: Column(children: [
                for (final j in (d['jobs'] as List).cast<Map>())
                  ListTile(
                    title: Text('${j['description']}'),
                    subtitle: Text(j['lastRun'] == null ? 'Not run since server start' : 'Last run ${dateTime(j['lastRun']['at'])}${j['lastRun']['error'] != null ? ' · failed' : ' · ${j['lastRun']['affected'] ?? 0} updated'}'),
                    trailing: TextButton(onPressed: () async {
                      final r = await guard(context, () => Api.I.post('/jobs/${j['name']}/run'));
                      if (r != null && context.mounted) toast(context, r.map['skipped'] != null ? 'Already running on another server' : 'Done · ${r.map['affected'] ?? 0} updated');
                      reload();
                    }, child: const Text('Run now')),
                  ),
              ])),
              const SizedBox(height: 14),
              const DevicesSection(),
              const SizedBox(height: 14),
              const AppPrefsSection(),
            ]);
          },
        ),
      );
}
