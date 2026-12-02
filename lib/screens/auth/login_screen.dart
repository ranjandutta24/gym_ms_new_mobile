import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api.dart';
import '../../core/auth.dart';
import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../public/gym_overview_screen.dart';
import 'register_screen.dart';
import 'password_screens.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _id = TextEditingController();
  final _pw = TextEditingController();
  bool _show = false, _busy = false;
  ApiException? _error;

  Future<void> _submit() async {
    if (_id.text.trim().isEmpty || _pw.text.isEmpty) return;
    setState(() { _busy = true; _error = null; });
    try {
      await context.read<AuthController>().login(_id.text, _pw.text);
    } on ApiException catch (e) {
      setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final t = context.tk;
    return Scaffold(
      body: SafeArea(
        top: false,
        child: ListView(padding: EdgeInsets.zero, children: [
          const _Hero(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            child: AutofillGroup(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Welcome back', style: context.tt.displaySmall),
              const SizedBox(height: 4),
              Text('Sign in with the email or phone number you registered with.', style: context.tt.bodyMedium?.copyWith(color: t.ink2)),
              const SizedBox(height: 18),
              if (auth.signOutReason != null && _error == null) ...[Note(auth.signOutReason!, tone: 'yellow', icon: Icons.schedule), const SizedBox(height: 12)],
              if (_error != null) ...[ErrorBox(error: _error!), const SizedBox(height: 12)],
              TextField(
                controller: _id, keyboardType: TextInputType.emailAddress, textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.username],
                decoration: const InputDecoration(labelText: 'Email or phone', prefixIcon: Icon(Icons.person_outline)),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _pw, obscureText: !_show, textInputAction: TextInputAction.done, onSubmitted: (_) => _submit(),
                autofillHints: const [AutofillHints.password],
                decoration: InputDecoration(
                  labelText: 'Password', prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(onPressed: () => setState(() => _show = !_show), icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                    tooltip: _show ? 'Hide password' : 'Show password'),
                ),
              ),
              Align(alignment: Alignment.centerLeft, child: TextButton(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ForgotPasswordScreen())),
                child: const Text('Forgot password?'),
              )),
              const SizedBox(height: 4),
              FilledButton(
                onPressed: _busy ? null : _submit,
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                child: _busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)) : const Text('Sign in'),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterScreen())),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                child: const Text('New to the gym? Create a member account'),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GymOverviewScreen())),
                icon: const Icon(Icons.storefront_outlined), label: const Text('See the gym, plans and timings'),
              ),
              const SizedBox(height: 18),
              const _ServerRow(),
            ])),
          ),
        ]),
      ),
    );
  }
}

/// Blue hero with a loaded barbell (same story as the web login)
class _Hero extends StatelessWidget {
  const _Hero();
  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Container(
      color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF173F8C) : Plate.blue,
      padding: EdgeInsets.fromLTRB(20, top + 16, 12, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [const Brand(onColor: true, textColor: Colors.white), const Spacer(), const ThemeButton(color: Colors.white)]),
        const SizedBox(height: 18),
        const SizedBox(height: 92, child: _Barbell()),
        const SizedBox(height: 14),
        const Text('Train.\nCheck in.\nStay paid up.', style: TextStyle(fontFamily: display, fontWeight: FontWeight.w700, fontSize: 38, height: 0.98, color: Colors.white)),
      ]),
    );
  }
}

class _Barbell extends StatefulWidget {
  const _Barbell();
  @override
  State<_Barbell> createState() => _BarbellState();
}

class _BarbellState extends State<_Barbell> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..forward();
  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.of(context).disableAnimations;
    return AnimatedBuilder(animation: _a, builder: (_, _) => CustomPaint(size: Size.infinite, painter: _BarbellPainter(reduce ? 1 : _a.value)));
  }
}

class _BarbellPainter extends CustomPainter {
  final double t;
  _BarbellPainter(this.t);
  static const plates = [(Plate.red, 0.11), (Plate.navy, 0.095), (Plate.yellow, 0.08), (Plate.green, 0.07)];

  @override
  void paint(Canvas canvas, Size s) {
    final cy = s.height / 2;
    final chrome = Paint()..color = const Color(0xFFD5DBE0);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(s.width * 0.02, cy - 3, s.width * 0.96, 6), const Radius.circular(3)), chrome);
    final collarIn = s.width * 0.30;
    for (final side in [-1, 1]) {
      final cx = s.width / 2 + side * (s.width / 2 - collarIn);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy), width: 8, height: 22), const Radius.circular(2)), chrome);
      var x = cx + side * 6;
      for (var i = 0; i < plates.length; i++) {
        // each plate slides in from the outside, staggered
        final local = ((t - i * 0.12) / 0.5).clamp(0.0, 1.0).toDouble();
        final ease = Curves.easeOutBack.transform(local);
        final w = s.width * plates[i].$2 * 0.55;
        final off = (1 - ease) * s.width * 0.35 * side;
        final left = side > 0 ? x + off : x - w + off;
        final paint = Paint()..color = plates[i].$1.withValues(alpha: local);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(left, cy - s.height * 0.48, w, s.height * 0.96), const Radius.circular(4)), paint);
        x += side * (w + 2);
      }
    }
  }

  @override
  bool shouldRepaint(_BarbellPainter o) => o.t != t;
}

class _ServerRow extends StatelessWidget {
  const _ServerRow();
  @override
  Widget build(BuildContext context) {
    final prefs = context.watch<Prefs>();
    return Center(child: TextButton.icon(
      onPressed: () => editServer(context),
      icon: const Icon(Icons.dns_outlined, size: 18),
      label: Text('Server: ${prefs.server}', overflow: TextOverflow.ellipsis),
      style: TextButton.styleFrom(foregroundColor: context.tk.ink3),
    ));
  }
}

/// Where is the gym's API? e.g. http://192.168.1.20:4000
Future<void> editServer(BuildContext context) async {
  final ctrl = TextEditingController(text: Prefs.I.server);
  final v = await showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Gym server address'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: ctrl, keyboardType: TextInputType.url, autofocus: true,
          decoration: const InputDecoration(labelText: 'Address', hintText: 'http://192.168.1.20:4000')),
        const SizedBox(height: 10),
        Text('The computer running the GMS backend. On the Android emulator use http://10.0.2.2:4000.', style: c.tt.bodySmall),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, ctrl.text), child: const Text('Save')),
      ],
    ),
  );
  if (v == null || v.trim().isEmpty) return;
  await Prefs.I.setServer(v);
  try {
    await Api.I.get('/public/overview');
    if (context.mounted) toast(context, 'Connected to ${Prefs.I.server}');
  } catch (e) {
    if (context.mounted) toast(context, e, error: true);
  }
}

/// Cycles light -> dark -> system
class ThemeButton extends StatelessWidget {
  final Color? color;
  const ThemeButton({super.key, this.color});
  @override
  Widget build(BuildContext context) {
    final prefs = context.watch<Prefs>();
    final dark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      tooltip: dark ? 'Switch to light theme' : 'Switch to dark theme',
      color: color,
      onPressed: () => prefs.setTheme(dark ? ThemeMode.light : ThemeMode.dark),
      icon: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
    );
  }
}
