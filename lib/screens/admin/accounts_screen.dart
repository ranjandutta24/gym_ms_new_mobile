import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api.dart';
import '../../core/auth.dart';
import '../../core/format.dart';
import '../../widgets/common.dart';
import 'members_screen.dart';

/// Who can sign in: approve registrations, activate / deactivate, unlock, add admins
class AccountsScreen extends StatefulWidget {
  const AccountsScreen({super.key});
  @override
  State<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends State<AccountsScreen> {
  String _status = 'pending';
  int _v = 0;

  Future<void> _change(Map u, String status) async {
    final name = '${u['full_name'] ?? u['email'] ?? u['phone']}';
    final reason = await confirm(context,
      title: '${status == 'active' ? (u['status'] == 'pending' ? 'Approve' : 'Activate') : 'Deactivate'} $name?',
      message: status == 'active' ? 'They can sign in and, with a plan, check in.' : "They're signed out on every device.",
      confirmLabel: status == 'active' ? (u['status'] == 'pending' ? 'Approve' : 'Activate') : 'Deactivate', destructive: status != 'active', withReason: true);
    if (reason == null || !mounted) return;
    if (await guard(context, () => Api.I.patch('/users/${u['id']}/status', {'status': status, if (reason.isNotEmpty) 'reason': reason}),
        success: status == 'active' ? 'Account activated' : 'Account deactivated') != null) {
      setState(() => _v++);
    }
  }

  Future<void> _addAdmin() async {
    final email = TextEditingController(), phone = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('Add admin'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
        const SizedBox(height: 10),
        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone')),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Add admin'))],
    ));
    if (ok != true || !mounted) return;
    final r = await guard(context, () => Api.I.post('/users/admins', {
      if (email.text.trim().isNotEmpty) 'email': email.text.trim(), if (phone.text.trim().isNotEmpty) 'phone': phone.text.trim(),
    }));
    if (r != null && mounted) {
      await showTempPassword(context, 'Admin added', r.map['temporaryPassword'] as String?);
      setState(() => _v++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = context.read<AuthController>().user?['id'];
    return Scaffold(
      appBar: AppBar(title: const Text('Accounts'), actions: [IconButton(tooltip: 'Add admin', onPressed: _addAdmin, icon: const Icon(Icons.admin_panel_settings_outlined))]),
      body: PagedList(
        key: ValueKey('$_status|$_v'),
        header: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
            for (final s in const [('pending', 'Waiting for approval'), ('active', 'Active'), ('inactive', 'Inactive'), ('all', 'All')])
              Padding(padding: const EdgeInsets.only(right: 6), child: ChoiceChip(label: Text(s.$2), selected: _status == s.$1, onSelected: (_) => setState(() => _status = s.$1))),
          ])),
        ),
        fetch: (page) => Api.I.get('/users', {'page': page, 'status': _status == 'all' ? null : _status}),
        empty: EmptyState(icon: Icons.verified_user_outlined, title: _status == 'pending' ? 'No one is waiting for approval' : 'No accounts'),
        itemBuilder: (context, u) => ListTile(
          leading: Avatar(u['full_name'] ?? 'Admin'),
          title: Text('${u['full_name'] ?? u['email'] ?? u['phone']}${u['id'] == me ? ' (you)' : ''}'),
          subtitle: Text('${u['role'] == 'admin' ? 'Admin' : u['member_code']} · ${u['last_login_at'] == null ? 'never signed in' : 'signed in ${dateTime(u['last_login_at'])}'}'),
          onTap: u['member_id'] == null ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => MemberDetailScreen(memberId: '${u['member_id']}'))),
          trailing: u['id'] == me ? StatusBadge(u['status']) : Row(mainAxisSize: MainAxisSize.min, children: [
            if (u['is_locked'] == true) const Badge2('Locked', tone: 'red'),
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'unlock') {
                  if (await guard(context, () => Api.I.post('/users/${u['id']}/unlock'), success: 'Unlocked') != null) setState(() => _v++);
                } else {
                  _change(u, v);
                }
              },
              itemBuilder: (_) => [
                if (u['status'] != 'active') PopupMenuItem(value: 'active', child: Text(u['status'] == 'pending' ? 'Approve' : 'Activate')),
                if (u['status'] == 'active') const PopupMenuItem(value: 'inactive', child: Text('Deactivate')),
                if (u['status'] == 'active') const PopupMenuItem(value: 'suspended', child: Text('Suspend')),
                if (u['is_locked'] == true) const PopupMenuItem(value: 'unlock', child: Text('Unlock')),
              ],
              child: Padding(padding: const EdgeInsets.all(8), child: StatusBadge(u['status'])),
            ),
          ]),
        ),
      ),
    );
  }
}
