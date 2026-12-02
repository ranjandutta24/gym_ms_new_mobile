import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/auth.dart';
import '../core/format.dart';
import '../core/prefs.dart';
import '../core/theme.dart';
import '../screens/auth/login_screen.dart' show editServer;
import '../screens/notifications_screen.dart';
import 'common.dart';

/// Bell with unread count; opens the notifications screen
class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key});
  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  int _n = 0;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.I.get('/notifications', {'unread': 'true', 'limit': 1});
      if (mounted) setState(() => _n = toNum(r.meta?['unread']).toInt());
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: _n > 0 ? '$_n unread notifications' : 'Notifications',
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen()));
          _load();
        },
        icon: Badge(isLabelVisible: _n > 0, label: Text(_n > 99 ? '99+' : '$_n'), backgroundColor: context.tk.red, child: const Icon(Icons.notifications_outlined)),
      );
}

Future<void> changePasswordSheet(BuildContext context) {
  final cur = TextEditingController(), pw = TextEditingController(), pw2 = TextEditingController();
  return showModalBottomSheet(
    context: context, isScrollControlled: true,
    builder: (c) => Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(c).viewInsets.bottom + 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Change password', style: c.tt.headlineSmall),
        const SizedBox(height: 12),
        TextField(controller: cur, obscureText: true, decoration: const InputDecoration(labelText: 'Current password')),
        const SizedBox(height: 10),
        TextField(controller: pw, obscureText: true, decoration: const InputDecoration(labelText: 'New password', helperText: 'At least 8 characters with a letter and a number')),
        const SizedBox(height: 10),
        TextField(controller: pw2, obscureText: true, decoration: const InputDecoration(labelText: 'Repeat new password')),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () async {
            if (pw.text != pw2.text) return toast(c, "Passwords don't match", error: true);
            final ok = await guard(c, () => Api.I.post('/auth/change-password', {'currentPassword': cur.text, 'newPassword': pw.text}),
                success: 'Password changed. Other devices were signed out.');
            if (ok != null && c.mounted) Navigator.pop(c);
          },
          child: const Text('Change password'),
        ),
      ]),
    ),
  );
}

/// Signed-in devices with "sign out" per device
class DevicesSection extends StatelessWidget {
  const DevicesSection({super.key});
  @override
  Widget build(BuildContext context) => Section(
        title: 'Signed-in devices',
        padding: EdgeInsets.zero,
        child: Loader<List<Map<String, dynamic>>>(
          scroll: false,
          load: () async => (await Api.I.get('/auth/sessions')).list,
          builder: (context, rows, reload) => Column(children: [
            for (final s in rows)
              ListTile(
                leading: Icon(s['device_type'] == 'web' ? Icons.laptop_outlined : Icons.phone_android_outlined),
                title: Text('${s['device_type'] == 'web' ? 'Browser' : s['device_type'] == 'ios' ? 'iPhone app' : 'Android app'}${s['current'] == true ? '  (this device)' : ''}'),
                subtitle: Text('Active ${dateTime(s['last_activity_at'])}'),
                trailing: s['current'] == true
                    ? null
                    : TextButton(onPressed: () async {
                        await guard(context, () => Api.I.delete('/auth/sessions/${s['id']}'), success: 'Device signed out');
                        reload();
                      }, child: const Text('Sign out')),
              ),
          ]),
        ),
      );
}

/// Appearance, server, sign out - shown at the bottom of profile / settings
class AppPrefsSection extends StatelessWidget {
  const AppPrefsSection({super.key});
  @override
  Widget build(BuildContext context) {
    final prefs = context.watch<Prefs>();
    return Section(
      title: 'App',
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Theme', style: context.tt.labelMedium),
        const SizedBox(height: 6),
        SegmentedButton<ThemeMode>(
          segments: const [
            ButtonSegment(value: ThemeMode.light, label: Text('Light'), icon: Icon(Icons.light_mode_outlined)),
            ButtonSegment(value: ThemeMode.dark, label: Text('Dark'), icon: Icon(Icons.dark_mode_outlined)),
            ButtonSegment(value: ThemeMode.system, label: Text('Auto')),
          ],
          selected: {prefs.theme},
          onSelectionChanged: (s) => prefs.setTheme(s.first),
        ),
        const SizedBox(height: 8),
        ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.lock_outline), title: const Text('Change password'), onTap: () => changePasswordSheet(context)),
        ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.dns_outlined), title: const Text('Gym server'), subtitle: Text(prefs.server), onTap: () => editServer(context)),
        ListTile(
          contentPadding: EdgeInsets.zero, leading: Icon(Icons.logout, color: context.tk.red),
          title: Text('Sign out', style: TextStyle(color: context.tk.red)),
          onTap: () => context.read<AuthController>().logout(),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero, leading: const Icon(Icons.devices_other_outlined), title: const Text('Sign out on every device'),
          onTap: () async {
            final ok = await confirm(context, title: 'Sign out everywhere?', message: 'You will need to sign in again on all your devices.', confirmLabel: 'Sign out everywhere');
            if (ok != null && context.mounted) context.read<AuthController>().logout(everywhere: true);
          },
        ),
      ]),
    );
  }
}
