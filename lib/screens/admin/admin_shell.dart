import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../widgets/common.dart';
import '../notifications_screen.dart';
import '../public/gym_overview_screen.dart';
import 'accounts_screen.dart';
import 'bills_screen.dart';
import 'dashboard_screen.dart';
import 'front_desk_screen.dart';
import 'gym_page_screen.dart';
import 'members_screen.dart';
import 'plans_screen.dart';
import 'routines_screen.dart';
import 'settings_screen.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({super.key});
  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _i = 0;
  final _built = <int>{0};

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardScreen(onOpenTab: (i) => setState(() { _i = i; _built.add(i); })),
      const FrontDeskScreen(),
      const MembersScreen(),
      const AdminBillsScreen(),
      const _AdminMore(),
    ];
    return Scaffold(
      body: IndexedStack(index: _i, children: [for (var k = 0; k < pages.length; k++) _built.contains(k) ? pages[k] : const SizedBox()]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _i,
        onDestinationSelected: (i) => setState(() { _i = i; _built.add(i); }),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Dashboard'),
          NavigationDestination(icon: Icon(Icons.qr_code_scanner), label: 'Front desk'),
          NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'Members'),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'Bills'),
          NavigationDestination(icon: Icon(Icons.menu), label: 'More'),
        ],
      ),
    );
  }
}

class _AdminMore extends StatefulWidget {
  const _AdminMore();
  @override
  State<_AdminMore> createState() => _AdminMoreState();
}

class _AdminMoreState extends State<_AdminMore> {
  int _pending = 0;
  @override
  void initState() {
    super.initState();
    Api.I.get('/users', {'status': 'pending', 'limit': 1}).then((r) {
      if (mounted) setState(() => _pending = toNum(r.meta?['total']).toInt());
    }).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    void go(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    Widget tile(IconData i, String t, String s, Widget w, {int pill = 0}) => ListTile(
          leading: Icon(i), title: Text(t), subtitle: Text(s),
          trailing: pill > 0 ? Badge2('$pill', tone: 'yellow', dot: false) : const Icon(Icons.chevron_right),
          onTap: () => go(w),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(child: Column(children: [
          tile(Icons.account_balance_wallet_outlined, 'Payments', 'Money received, reverse mistakes', const PaymentsScreen()),
          const Divider(),
          tile(Icons.verified_user_outlined, 'Accounts', 'Approve registrations, activate, unlock', const AccountsScreen(), pill: _pending),
        ])),
        const SizedBox(height: 12),
        Card(child: Column(children: [
          tile(Icons.fitness_center_outlined, 'Plans', 'Membership plans and prices', const PlansScreen()),
          const Divider(),
          tile(Icons.checklist, 'Routines', 'Workout templates and assigning', const AdminRoutinesScreen()),
          const Divider(),
          tile(Icons.public, 'Gym page', 'Details, photos, events, days off, entrance QR', const GymPageScreen()),
          const Divider(),
          tile(Icons.storefront_outlined, 'View public gym page', 'What visitors see', const GymOverviewScreen()),
        ])),
        const SizedBox(height: 12),
        Card(child: Column(children: [
          tile(Icons.notifications_outlined, 'Notifications', 'Registrations, reminders, message members', const NotificationsScreen()),
          const Divider(),
          tile(Icons.settings_outlined, 'Settings', 'Rules, automatic tasks, your account', const SettingsScreen()),
        ])),
        const SizedBox(height: 24),
        const Center(child: Brand()),
      ]),
    );
  }
}
