import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/auth.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _list = GlobalKey<PagedListState>();
  bool _unread = false;

  static const _tone = {'overdue': Plate.red, 'due_reminder': Plate.yellow, 'membership_expiry': Plate.yellow, 'account_status': Plate.blue};

  Future<void> _broadcast() async {
    final title = TextEditingController(), msg = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('Message all active members'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: title, decoration: const InputDecoration(labelText: 'Title', hintText: 'Gym closed on Sunday')),
        const SizedBox(height: 10),
        TextField(controller: msg, maxLines: 4, decoration: const InputDecoration(labelText: 'Message')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Send message')),
      ],
    ));
    if (ok != true || !mounted) return;
    final r = await guard(context, () => Api.I.post('/notifications/broadcast', {'title': title.text.trim(), 'message': msg.text.trim()}));
    if (r != null && mounted) toast(context, 'Sent to ${r.map['sent']} members');
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.read<AuthController>().isAdmin;
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications'), actions: [
        IconButton(tooltip: 'Mark all read', icon: const Icon(Icons.done_all), onPressed: () async {
          await guard(context, () => Api.I.patch('/notifications/read-all'));
          _list.currentState?.refresh();
        }),
      ]),
      floatingActionButton: admin ? FloatingActionButton.extended(onPressed: _broadcast, icon: const Icon(Icons.campaign_outlined), label: const Text('Message members')) : null,
      body: PagedList(
        key: _list,
        header: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: SegmentedButton<bool>(
            segments: const [ButtonSegment(value: false, label: Text('All')), ButtonSegment(value: true, label: Text('Unread'))],
            selected: {_unread},
            onSelectionChanged: (s) { setState(() => _unread = s.first); _list.currentState?.refresh(); },
          ),
        ),
        fetch: (page) => Api.I.get('/notifications', {'page': page, 'unread': _unread ? 'true' : null}),
        empty: const EmptyState(icon: Icons.notifications_off_outlined, title: "You're up to date", message: 'New reminders and messages appear here.'),
        itemBuilder: (context, n) => ListTile(
          leading: Container(width: 10, height: 10, margin: const EdgeInsets.only(top: 6),
            decoration: BoxDecoration(shape: BoxShape.circle, color: n['is_read'] == true ? Colors.transparent : (_tone[n['type']] ?? context.tk.ink3))),
          minLeadingWidth: 10,
          title: Text('${n['title']}', style: TextStyle(fontWeight: n['is_read'] == true ? FontWeight.w500 : FontWeight.w700)),
          subtitle: Text('${n['message']}\n${dateTime(n['created_at'])}'),
          isThreeLine: true,
          onTap: n['is_read'] == true ? null : () async {
            try { await Api.I.patch('/notifications/${n['id']}/read'); } catch (_) {}
            _list.currentState?.refresh();
          },
        ),
      ),
    );
  }
}
