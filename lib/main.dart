import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'core/auth.dart';
import 'core/prefs.dart';
import 'core/theme.dart';
import 'screens/admin/admin_shell.dart';
import 'screens/auth/login_screen.dart';
import 'screens/member/member_shell.dart';
import 'widgets/common.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Prefs.I.load();
  final auth = AuthController();
  auth.restore(); // uses the stored refresh token; shows splash meanwhile
  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider<Prefs>.value(value: Prefs.I),
      ChangeNotifierProvider<AuthController>.value(value: auth),
    ],
    child: const GymApp(),
  ));
}

class GymApp extends StatelessWidget {
  const GymApp({super.key});

  @override
  Widget build(BuildContext context) {
    final prefs = context.watch<Prefs>();
    return MaterialApp(
      title: 'Gym Manager',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: prefs.theme,
      home: const AuthGate(),
    );
  }
}

/// Splash -> login, or the right area for the signed-in role.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final dark = Theme.of(context).brightness == Brightness.dark;
    SystemChrome.setSystemUIOverlayStyle(dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: switch (auth.status) {
        AuthStatus.loading => const Scaffold(key: ValueKey('splash'), body: Center(child: PlateMark(size: 56))),
        AuthStatus.guest => const LoginScreen(key: ValueKey('login')),
        AuthStatus.authed => auth.isAdmin
            ? AdminShell(key: ValueKey('admin-${auth.user?['id']}'))
            : MemberShell(key: ValueKey('member-${auth.user?['id']}')),
      },
    );
  }
}
