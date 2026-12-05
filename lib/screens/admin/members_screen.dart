import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../../widgets/invoice.dart';
import '../../widgets/routine.dart';
import 'bills_screen.dart';

/* ===================================================================== list */

class MembersScreen extends StatefulWidget {
  const MembersScreen({super.key});
  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  String _search = '', _status = '';
  Timer? _deb;
  int _v = 0; // bump to refresh the list

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Members')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () async {
            final id = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const RegisterMemberScreen()));
            setState(() => _v++);
            if (id != null && context.mounted) Navigator.push(context, MaterialPageRoute(builder: (_) => MemberDetailScreen(memberId: id)));
          },
          icon: const Icon(Icons.person_add_alt), label: const Text('Register'),
        ),
        body: PagedList(
          key: ValueKey('$_search|$_status|$_v'),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 90),
          header: Column(children: [
            TextFormField(
              initialValue: _search,
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Name, code, phone or email'),
              onChanged: (v) { _deb?.cancel(); _deb = Timer(const Duration(milliseconds: 350), () => setState(() => _search = v)); },
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
              for (final s in const [('', 'All'), ('active', 'Active'), ('pending', 'Pending'), ('inactive', 'Inactive')])
                Padding(padding: const EdgeInsets.only(right: 6), child: ChoiceChip(label: Text(s.$2), selected: _status == s.$1, onSelected: (_) => setState(() => _status = s.$1))),
            ])),
            const SizedBox(height: 8),
          ]),
          fetch: (page) => Api.I.get('/members', {'page': page, 'search': _search, 'status': _status}),
          empty: const EmptyState(icon: Icons.groups_outlined, title: 'No members found'),
          itemBuilder: (context, m) => ListTile(
            leading: Avatar(m['full_name']),
            title: Text('${m['full_name']}'),
            subtitle: Text('${m['member_code']} · ${m['plan_name'] ?? 'No plan'}${m['membership_status'] == 'active' ? ' until ${shortDate(m['end_date'])}' : ''}'),
            trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
              StatusBadge(m['account_status']),
              if (toNum(m['total_due']) > 0) Text(money(m['total_due']), style: TextStyle(color: context.tk.red, fontWeight: FontWeight.w600, fontSize: 13)),
            ]),
            onTap: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => MemberDetailScreen(memberId: '${m['member_id']}')));
              setState(() => _v++);
            },
          ),
        ),
      );
}

/// Shows a one-time temporary password
Future<void> showTempPassword(BuildContext context, String title, String? pw, {String? who}) => showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (who != null) Text(who, style: const TextStyle(fontWeight: FontWeight.w600)),
          if (pw != null) ...[
            const SizedBox(height: 8),
            Text("Give the member this temporary password. It's shown only once.", style: c.tt.bodySmall),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: SelectableText(pw, style: numStyle(c, size: 28))),
              IconButton(tooltip: 'Copy', icon: const Icon(Icons.copy), onPressed: () { Clipboard.setData(ClipboardData(text: pw)); toast(c, 'Copied'); }),
            ]),
          ],
        ]),
        actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Done'))],
      ),
    );

/* ===================================================================== register */

class RegisterMemberScreen extends StatefulWidget {
  const RegisterMemberScreen({super.key});
  @override
  State<RegisterMemberScreen> createState() => _RegisterMemberScreenState();
}

class _RegisterMemberScreenState extends State<RegisterMemberScreen> {
  final _f = {for (final k in ['fullName', 'phone', 'email', 'address', 'emergencyContactName', 'emergencyContactPhone', 'medicalNotes', 'registrationFee', 'password', 'transactionRef']) k: TextEditingController()};
  String _gender = '', _method = 'cash';
  int? _planId;
  bool _payNow = true, _busy = false;
  List<Map<String, dynamic>> _plans = [];
  ApiException? _err;

  @override
  void initState() {
    super.initState();
    Api.I.get('/plans').then((r) { if (mounted) setState(() => _plans = r.list); }).catchError((_) {});
    Api.I.get('/settings').then((r) {
      final fee = r.list.firstWhere((s) => s['key'] == 'default_registration_fee', orElse: () => {})['value'];
      if (mounted && fee != null && _f['registrationFee']!.text.isEmpty) setState(() => _f['registrationFee']!.text = '$fee');
    }).catchError((_) {});
  }

  Future<void> _save() async {
    String? v(String k) => _f[k]!.text.trim().isEmpty ? null : _f[k]!.text.trim();
    final fee = num.tryParse(_f['registrationFee']!.text.trim());
    final body = <String, dynamic>{
      'fullName': v('fullName'), 'phone': v('phone'), 'email': v('email'), 'address': v('address'),
      'emergencyContactName': v('emergencyContactName'), 'emergencyContactPhone': v('emergencyContactPhone'),
      'medicalNotes': v('medicalNotes'), 'password': v('password'), 'status': 'active',
      if (_gender.isNotEmpty) 'gender': _gender,
      'registrationFee': ?fee,
      'planId': ?_planId,
      if (_payNow && (fee ?? 0) > 0) 'registrationPayment': {'method': _method, 'transactionRef': ?v('transactionRef')},
    }..removeWhere((k, val) => val == null);
    setState(() { _busy = true; _err = null; });
    try {
      final r = await Api.I.post('/members', body);
      final m = (r.map['member'] as Map).cast<String, dynamic>();
      if (!mounted) return;
      await showTempPassword(context, 'Member registered', r.map['temporaryPassword'] as String?, who: '${m['full_name']} · ${m['member_code']}');
      if (mounted) Navigator.pop(context, '${m['member_id']}');
    } on ApiException catch (e) {
      setState(() => _err = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _tf(String k, String label, {TextInputType? kb, String? hint, int lines = 1}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(controller: _f[k], keyboardType: kb, maxLines: lines,
          decoration: InputDecoration(labelText: label, hintText: hint, errorText: _err?.fieldErrors[k])),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Register member')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          if (_err != null && _err!.fieldErrors.isEmpty) ...[ErrorBox(error: _err!), const SizedBox(height: 10)],
          Text('Personal details', style: context.tt.titleLarge),
          const SizedBox(height: 8),
          _tf('fullName', 'Full name'),
          _tf('phone', 'Phone', kb: TextInputType.phone, hint: 'Used to sign in'),
          _tf('email', 'Email', kb: TextInputType.emailAddress),
          Padding(padding: const EdgeInsets.only(bottom: 10), child: DropdownButtonFormField<String>(
            initialValue: _gender, decoration: const InputDecoration(labelText: 'Gender'),
            items: const [DropdownMenuItem(value: '', child: Text('—')), DropdownMenuItem(value: 'female', child: Text('Female')), DropdownMenuItem(value: 'male', child: Text('Male')), DropdownMenuItem(value: 'other', child: Text('Other'))],
            onChanged: (v) => _gender = v ?? '',
          )),
          _tf('address', 'Address'),
          _tf('emergencyContactName', 'Emergency contact'),
          _tf('emergencyContactPhone', 'Emergency phone', kb: TextInputType.phone),
          _tf('medicalNotes', 'Health notes', hint: 'Injuries, conditions', lines: 2),
          const SizedBox(height: 6),
          Text('Registration and plan', style: context.tt.titleLarge),
          const SizedBox(height: 8),
          _tf('registrationFee', 'Registration fee (₹)', kb: TextInputType.number),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: _payNow, onChanged: (v) => setState(() => _payNow = v), title: const Text('Registration fee paid now')),
          if (_payNow) ...[
            Padding(padding: const EdgeInsets.only(bottom: 10), child: DropdownButtonFormField<String>(
              initialValue: _method, decoration: const InputDecoration(labelText: 'Paid by'),
              items: const [DropdownMenuItem(value: 'cash', child: Text('Cash')), DropdownMenuItem(value: 'upi', child: Text('UPI')), DropdownMenuItem(value: 'card', child: Text('Card')), DropdownMenuItem(value: 'bank_transfer', child: Text('Bank transfer'))],
              onChanged: (v) => _method = v ?? 'cash',
            )),
            _tf('transactionRef', 'Reference (optional)'),
          ],
          DropdownButtonFormField<int?>(
            initialValue: _planId, decoration: const InputDecoration(labelText: 'Plan', helperText: 'Starts today. You can also assign one later.'),
            items: [
              const DropdownMenuItem<int?>(value: null, child: Text('No plan yet')),
              for (final p in _plans) DropdownMenuItem<int?>(value: toNum(p['id']).toInt(), child: Text('${p['name']} · ${money(p['monthly_fee'])}/month')),
            ],
            onChanged: (v) => _planId = v,
          ),
          const SizedBox(height: 10),
          _tf('password', 'Password', hint: 'Leave empty to generate a temporary one'),
          const SizedBox(height: 8),
          FilledButton(onPressed: _busy ? null : _save, style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)), child: const Text('Register member')),
        ]),
      );
}

/* ===================================================================== detail */

class MemberDetailScreen extends StatefulWidget {
  final String memberId;
  const MemberDetailScreen({super.key, required this.memberId});
  @override
  State<MemberDetailScreen> createState() => _MemberDetailScreenState();
}

class _MemberDetailScreenState extends State<MemberDetailScreen> {
  final _key = GlobalKey<LoaderState<Map<String, dynamic>>>();
  String get _id => widget.memberId;
  void _reload() => _key.currentState?.reload();

  Future<Map<String, dynamic>> _load() async {
    final m = (await Api.I.get('/members/$_id')).map;
    final r = await Future.wait([
      Api.I.get('/members/$_id/memberships', {'limit': 50}),
      Api.I.get('/members/$_id/invoices', {'limit': 50}),
      Api.I.get('/users/${m['user_id']}'),
      Api.I.get('/routines/members/$_id'),
    ]);
    return {'m': m, 'ms': r[0].list, 'inv': r[1].list, 'acc': r[2].map, 'routine': r[3].data};
  }

  Future<void> _act(Future<dynamic> Function() fn, String msg) async {
    if (await guard(context, fn, success: msg) != null) _reload();
  }

  Future<void> _setStatus(Map m, String status) async {
    final reason = await confirm(context,
      title: status == 'active' ? 'Activate ${m['full_name']}?' : 'Deactivate ${m['full_name']}?',
      message: status == 'active' ? 'The member can sign in and check in again.' : "Signed out on every device; can't check in until reactivated.",
      confirmLabel: status == 'active' ? 'Activate' : 'Deactivate', destructive: status != 'active', withReason: true);
    if (reason == null) return;
    await _act(() => Api.I.patch('/users/${m['user_id']}/status', {'status': status, if (reason.isNotEmpty) 'reason': reason}),
        status == 'active' ? 'Account activated' : 'Account deactivated');
  }

  Future<void> _assignPlan({Map? renewFrom}) async {
    final plans = await guard(context, () async => (await Api.I.get('/plans')).list);
    if (plans == null || plans.isEmpty || !mounted) return;
    int planId = toNum(renewFrom?['plan_id'] ?? plans.first['id']).toInt();
    bool autoRenew = renewFrom?['auto_renew'] == true;
    final ok = await showModalBottomSheet<bool>(context: context, builder: (c) => StatefulBuilder(builder: (c, set) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(renewFrom != null ? 'Renew membership' : 'Assign plan', style: c.tt.headlineSmall),
        const SizedBox(height: 6),
        Text(renewFrom != null ? 'Starts the day after the current plan ends.' : 'Starts today, or after the current plan if one is running.', style: c.tt.bodySmall),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          initialValue: planId, decoration: const InputDecoration(labelText: 'Plan'),
          items: [for (final p in plans) DropdownMenuItem(value: toNum(p['id']).toInt(), child: Text('${p['name']} · ${p['duration_months']} mo · ${money(p['monthly_fee'])}/mo'))],
          onChanged: (v) => set(() => planId = v ?? planId),
        ),
        SwitchListTile(contentPadding: EdgeInsets.zero, value: autoRenew, onChanged: (v) => set(() => autoRenew = v), title: const Text('Renew automatically when it ends')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(renewFrom != null ? 'Add renewal' : 'Assign plan')),
      ]),
    )));
    if (ok != true) return;
    await _act(
      () => renewFrom != null
          ? Api.I.post('/memberships/${renewFrom['id']}/renew', {'planId': planId, 'autoRenew': autoRenew})
          : Api.I.post('/memberships', {'memberId': _id, 'planId': planId, 'autoRenew': autoRenew}),
      renewFrom != null ? 'Renewal added' : 'Plan assigned',
    );
  }

  Future<void> _membershipStatus(Map cur, String status) async {
    const labels = {
      'frozen': ('Freeze membership?', 'Freeze', "The member can't check in and no new bills are created while frozen."),
      'active': ('Unfreeze membership?', 'Unfreeze', 'The end date moves out by the number of days it was frozen.'),
      'cancelled': ('Cancel this plan?', 'Cancel plan', "This can't be undone. Bills already issued stay open."),
    };
    final l = labels[status]!;
    final reason = await confirm(context, title: l.$1, message: l.$3, confirmLabel: l.$2, destructive: status == 'cancelled', withReason: true);
    if (reason == null) return;
    await _act(() => Api.I.patch('/memberships/${cur['id']}/status', {'status': status, if (reason.isNotEmpty) 'reason': reason}), 'Membership updated');
  }

  Future<void> _edit(Map m) async {
    final f = {
      'fullName': TextEditingController(text: m['full_name'] ?? ''), 'phone': TextEditingController(text: m['phone'] ?? ''),
      'email': TextEditingController(text: m['email'] ?? ''), 'address': TextEditingController(text: m['address'] ?? ''),
      'emergencyContactName': TextEditingController(text: m['emergency_contact_name'] ?? ''),
      'emergencyContactPhone': TextEditingController(text: m['emergency_contact_phone'] ?? ''),
      'medicalNotes': TextEditingController(text: m['medical_notes'] ?? ''),
    };
    const labels = {'fullName': 'Full name', 'phone': 'Phone', 'email': 'Email', 'address': 'Address', 'emergencyContactName': 'Emergency contact', 'emergencyContactPhone': 'Emergency phone', 'medicalNotes': 'Health notes'};
    final ok = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, builder: (c) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), children: [
        Text('Edit member', style: c.tt.headlineSmall),
        const SizedBox(height: 10),
        for (final e in f.entries) Padding(padding: const EdgeInsets.only(bottom: 10), child: TextField(controller: e.value, decoration: InputDecoration(labelText: labels[e.key]))),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save changes')),
      ]),
    ));
    if (ok != true) return;
    await _act(() => Api.I.put('/members/$_id', {for (final e in f.entries) if (e.value.text.trim().isNotEmpty) e.key: e.value.text.trim()}), 'Member details saved');
  }

  Future<void> _routineAssign() async {
    final tpls = await guard(context, () async => (await Api.I.get('/routines/templates')).list);
    if (tpls == null || !mounted) return;
    if (tpls.isEmpty) return toast(context, 'Create a routine template first (More → Routines)', error: true);
    final t = await showModalBottomSheet<Map<String, dynamic>>(context: context, builder: (c) => ListView(shrinkWrap: true, padding: const EdgeInsets.only(bottom: 20), children: [
      Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text('Assign a routine', style: c.tt.headlineSmall)),
      for (final t in tpls) ListTile(title: Text('${t['name']}'), subtitle: Text('${(t['days'] as List).length} training days'), onTap: () => Navigator.pop(c, t)),
    ]));
    if (t == null) return;
    await _act(() => Api.I.post('/routines/templates/${t['id']}/assign', {'memberIds': [_id]}), 'Routine assigned');
  }

  Future<void> _routineEdit(Map? routine) async {
    final r = await Navigator.push<Map<String, dynamic>>(context, MaterialPageRoute(builder: (_) => RoutineEditorScreen(
      title: 'Member routine', name: '${routine?['name'] ?? 'Personal routine'}', days: routineDays(routine?['days']))));
    if (r == null) return;
    await _act(() => Api.I.put('/routines/members/$_id', r), 'Routine saved');
  }

  Future<void> _deleteMember(Map m) async {
    final deleted = await showDialog<bool>(
      context: context,
      builder: (c) => _DeleteMemberDialog(memberId: _id, memberCode: '${m['member_code']}', fullName: '${m['full_name']}'),
    );
    if (deleted == true && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Member')),
        body: Loader<Map<String, dynamic>>(key: _key, load: _load, scroll: true, builder: (context, d, _) {
          final t = context.tk;
          final m = (d['m'] as Map).cast<String, dynamic>();
          final acc = (d['acc'] as Map).cast<String, dynamic>();
          final ms = (d['ms'] as List).cast<Map>();
          final inv = (d['inv'] as List).cast<Map>().map((e) => e.cast<String, dynamic>()).toList();
          final routine = (d['routine'] as Map?)?.cast<String, dynamic>();
          final cur = ms.where((x) => x['id'] == m['membership_id']).firstOrNull;
          final active = m['account_status'] == 'active';
          return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
            Row(children: [
              Avatar(m['full_name'], size: 56),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${m['full_name']}', style: context.tt.headlineMedium),
                Text('${m['member_code']} · joined ${date(m['registration_date'])}', style: context.tt.bodySmall),
                const SizedBox(height: 4),
                Wrap(spacing: 6, children: [StatusBadge(m['account_status']), if (acc['is_locked'] == true) const Badge2('Locked', tone: 'red')]),
              ])),
            ]),
            const SizedBox(height: 12),
            if (m['account_status'] == 'pending') ...[
              const Note('Registered online and waiting for activation. Collect the registration fee, assign a plan and activate.', tone: 'yellow'),
              const SizedBox(height: 10),
            ],
            Row(children: [
              Expanded(child: OutlinedButton.icon(onPressed: () => _edit(m), icon: const Icon(Icons.edit_outlined), label: const Text('Edit'))),
              const SizedBox(width: 8),
              Expanded(child: active
                  ? OutlinedButton.icon(onPressed: () => _setStatus(m, 'inactive'), icon: const Icon(Icons.person_off_outlined), label: const Text('Deactivate'))
                  : FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: t.green), onPressed: () => _setStatus(m, 'active'), icon: const Icon(Icons.how_to_reg), label: const Text('Activate'))),
            ]),
            const SizedBox(height: 14),
            Section(
              title: 'Membership',
              trailing: cur != null ? StatusBadge(cur['status']) : null,
              child: cur == null
                  ? Column(children: [
                      Text("No plan. The member can't check in until they have one.", style: TextStyle(color: t.ink2)),
                      const SizedBox(height: 10),
                      FilledButton.icon(onPressed: () => _assignPlan(), icon: const Icon(Icons.add), label: const Text('Assign plan')),
                    ])
                  : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(children: [
                        Expanded(child: Text('${cur['plan_name']}', style: context.tt.headlineMedium)),
                        if (cur['status'] == 'active') Text('${cur['days_left']} days left', style: numStyle(context, size: 18)),
                      ]),
                      Text('${date(cur['start_date'])} – ${date(cur['end_date'])} · ${money(cur['monthly_fee'])}/month${cur['auto_renew'] == true ? ' · auto renew' : ''}', style: context.tt.bodySmall),
                      for (final q in ms.where((x) => x['status'] == 'active' && '${x['start_date']}'.compareTo('${cur['end_date']}') > 0))
                        Text('Next: ${q['plan_name']} from ${date(q['start_date'])}', style: context.tt.bodySmall),
                      const SizedBox(height: 10),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        if (cur['status'] != 'cancelled') OutlinedButton(onPressed: () => _assignPlan(renewFrom: cur), child: const Text('Renew')),
                        if (cur['status'] == 'active') OutlinedButton(onPressed: () => _membershipStatus(cur, 'frozen'), child: const Text('Freeze')),
                        if (cur['status'] == 'frozen') OutlinedButton(onPressed: () => _membershipStatus(cur, 'active'), child: const Text('Unfreeze')),
                        if (cur['status'] == 'active' || cur['status'] == 'frozen') TextButton(onPressed: () => _membershipStatus(cur, 'cancelled'), child: const Text('Cancel plan')),
                        TextButton(onPressed: () => _assignPlan(), child: const Text('Assign another')),
                      ]),
                    ]),
            ),
            const SizedBox(height: 14),
            Section(
              title: 'Bills',
              trailing: toNum(m['total_due']) > 0 ? Text('Due ${money(m['total_due'])}  ', style: TextStyle(color: t.red, fontWeight: FontWeight.w700)) : null,
              padding: EdgeInsets.zero,
              child: inv.isEmpty
                  ? const Padding(padding: EdgeInsets.all(16), child: Text('No bills yet. Bills are created when a plan is assigned.'))
                  : Column(children: [for (final i in inv) InvoiceTile(i, onTap: () async { if (await showAdminBill(context, '${i['id']}')) _reload(); })]),
            ),
            const SizedBox(height: 14),
            Section(
              title: 'Workout routine',
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                TextButton(onPressed: _routineAssign, child: const Text('Assign')),
                TextButton(onPressed: () => _routineEdit(routine), child: Text(routine == null ? 'Create' : 'Edit')),
              ]),
              child: routine == null
                  ? Text('No routine yet.', style: TextStyle(color: t.ink2))
                  : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${routine['name']}', style: context.tt.titleLarge),
                      Text(routine['template_name'] != null ? 'From "${routine['template_name']}"' : 'Personal routine', style: context.tt.bodySmall),
                      const SizedBox(height: 8),
                      RoutineWeekView(days: routineDays(routine['days']), today: apiWeekday(DateTime.now()), compact: true),
                    ]),
            ),
            const SizedBox(height: 14),
            Section(title: 'Details', child: Column(children: [
              Fact('Phone', m['phone']), Fact('Email', m['email']), Fact('Gender', titleCase(m['gender'])),
              Fact('Date of birth', date(m['date_of_birth'])), Fact('Address', m['address']),
              Fact('Emergency', [m['emergency_contact_name'], m['emergency_contact_phone']].where((e) => e != null && '$e'.isNotEmpty).join(' · ')),
              Fact('Health notes', m['medical_notes']), Fact('Registration fee', money(m['registration_fee'])),
              Fact('Last visit', m['last_visit'] == null ? 'Never' : dateTime(m['last_visit'])),
            ])),
            const SizedBox(height: 14),
            Section(title: 'Sign-in', child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Fact('Last sign-in', acc['last_login_at'] == null ? 'Never' : dateTime(acc['last_login_at'])),
              Fact('Signed-in devices', '${acc['active_sessions']}'),
              Wrap(spacing: 8, children: [
                OutlinedButton(onPressed: () async {
                  final ok = await confirm(context, title: 'Reset password?', message: 'A temporary password is created and the member is signed out everywhere.', confirmLabel: 'Reset password');
                  if (ok == null || !context.mounted) return;
                  final r = await guard(context, () => Api.I.post('/users/${m['user_id']}/reset-password', {}));
                  if (r != null && context.mounted) await showTempPassword(context, 'Password reset', r.map['temporaryPassword'] as String?);
                  _reload();
                }, child: const Text('Reset password')),
                if (acc['is_locked'] == true) OutlinedButton(onPressed: () => _act(() => Api.I.post('/users/${m['user_id']}/unlock'), 'Unlocked'), child: const Text('Unlock')),
                if (toNum(acc['active_sessions']) > 0) TextButton(onPressed: () => _act(() => Api.I.post('/users/${m['user_id']}/force-logout'), 'Signed out'), child: const Text('Sign out devices')),
              ]),
            ])),
            const SizedBox(height: 14),
            Section(
              title: 'Danger zone',
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text("Permanently delete this member and all their data. This can't be undone.", style: TextStyle(color: t.ink2)),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: t.red, side: BorderSide(color: t.red)),
                  onPressed: () => _deleteMember(m),
                  icon: const Icon(Icons.delete_forever),
                  label: const Text('Delete member'),
                ),
              ]),
            ),
          ]);
        }),
      );
}

/* ===================================================================== delete dialog */

class _DeleteMemberDialog extends StatefulWidget {
  final String memberId;
  final String memberCode;
  final String fullName;
  const _DeleteMemberDialog({required this.memberId, required this.memberCode, required this.fullName});
  @override
  State<_DeleteMemberDialog> createState() => _DeleteMemberDialogState();
}

class _DeleteMemberDialogState extends State<_DeleteMemberDialog> {
  Map<String, dynamic>? _preview;
  Object? _error;
  bool _loading = true;
  final _code = TextEditingController();
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    _loadPreview();
  }

  Future<void> _loadPreview() async {
    setState(() { _loading = true; _error = null; });
    try {
      final r = await Api.I.get('/members/${widget.memberId}/delete-preview');
      if (mounted) setState(() { _preview = r.map; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e; _loading = false; });
    }
  }

  Future<void> _delete() async {
    setState(() => _deleting = true);
    try {
      await Api.I.delete('/members/${widget.memberId}', {'confirm': _code.text.trim()});
      if (mounted) {
        toast(context, '${widget.fullName} (${widget.memberCode}) and all their data were deleted');
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        toast(context, e, error: true);
        setState(() => _deleting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tk;
    final matches = _code.text.trim().toUpperCase() == widget.memberCode.toUpperCase();
    return AlertDialog(
      title: Text('Delete ${widget.fullName}?', style: context.tt.headlineSmall),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: t.red.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.warning_amber_rounded, color: t.red, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(
              "This can't be undone. The member's sign-in account and every record linked to them are removed, including payment history.",
              style: context.tt.bodySmall,
            )),
          ]),
        ),
        const SizedBox(height: 16),
        if (_loading) const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
        else if (_error != null) ...[
          ErrorBox(error: _error!, onRetry: _loadPreview),
          const SizedBox(height: 10),
        ]
        else if (_preview != null) ...[
          Text('What will be deleted:', style: context.tt.titleSmall),
          const SizedBox(height: 8),
          for (final row in [
            ['Bills', _preview!['invoices']],
            ['Payments', _preview!['payments'] != null && toNum(_preview!['payments']) > 0
                ? '${_preview!['payments']} (${money(_preview!['payments_total'])})' : '0'],
            ['Memberships', _preview!['memberships']],
            ['Attendance visits', _preview!['visits']],
            ['Workout routine', _preview!['routines']],
            ['Notifications', _preview!['notifications']],
            ['Account history', _preview!['status_changes']],
            ['Login attempts', _preview!['login_attempts']],
            ['Signed-in sessions', _preview!['sessions']],
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(children: [
                Expanded(child: Text('${row[0]}', style: TextStyle(color: t.ink2))),
                Text('${row[1]}', style: const TextStyle(fontWeight: FontWeight.w600)),
              ]),
            ),
          const SizedBox(height: 16),
          Text('Type the member code to confirm:', style: context.tt.bodySmall),
          const SizedBox(height: 8),
          TextField(
            controller: _code,
            decoration: InputDecoration(
              hintText: widget.memberCode,
              errorText: _code.text.trim().isNotEmpty && !matches ? 'Code does not match' : null,
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ])),
      actions: [
        TextButton(onPressed: _deleting ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: t.red, foregroundColor: t.onSolid),
          onPressed: _deleting || !matches || _preview == null ? null : _delete,
          child: _deleting ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Delete permanently'),
        ),
      ],
    );
  }
}
