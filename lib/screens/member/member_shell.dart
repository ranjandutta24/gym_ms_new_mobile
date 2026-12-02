import 'package:flutter/material.dart';

import '../../widgets/common.dart';
import '../notifications_screen.dart';
import '../public/gym_overview_screen.dart';
import 'bills_screen.dart';
import 'calendar_screen.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'routine_screen.dart';
import 'visits_screen.dart';

class MemberShell extends StatefulWidget {
  const MemberShell({super.key});
  @override
  State<MemberShell> createState() => _MemberShellState();
}

class _MemberShellState extends State<MemberShell> {
  int _i = 0;
  // each tab is built the first time it's opened, then kept
  final _built = <int>{0};

  @override
  Widget build(BuildContext context) {
    final pages = [
      const MemberHomeScreen(),
      const CalendarScreen(),
      const RoutineScreen(),
      const MemberBillsScreen(),
      const _More(),
    ];
    return Scaffold(
      body: IndexedStack(index: _i, children: [
        for (var k = 0; k < pages.length; k++) _built.contains(k) ? pages[k] : const SizedBox(),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _i,
        onDestinationSelected: (i) => setState(() { _i = i; _built.add(i); }),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: 'Calendar'),
          NavigationDestination(icon: Icon(Icons.fitness_center_outlined), selectedIcon: Icon(Icons.fitness_center), label: 'Routine'),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'Bills'),
          NavigationDestination(icon: Icon(Icons.menu), label: 'More'),
        ],
      ),
    );
  }
}

class _More extends StatelessWidget {
  const _More();
  @override
  Widget build(BuildContext context) {
    void go(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(child: Column(children: [
          ListTile(leading: const Icon(Icons.event_available_outlined), title: const Text('Visits'), subtitle: const Text('Check-in history'), onTap: () => go(const VisitsScreen())),
          const Divider(),
          ListTile(leading: const Icon(Icons.notifications_outlined), title: const Text('Notifications'), onTap: () => go(const NotificationsScreen())),
          const Divider(),
          ListTile(leading: const Icon(Icons.person_outline), title: const Text('Profile and member card'), onTap: () => go(const ProfileScreen())),
          const Divider(),
          ListTile(leading: const Icon(Icons.storefront_outlined), title: const Text('The gym'), subtitle: const Text('Plans, events, timings, contact'), onTap: () => go(const GymOverviewScreen())),
        ])),
        const SizedBox(height: 24),
        const Center(child: Brand()),
      ]),
    );
  }
}
