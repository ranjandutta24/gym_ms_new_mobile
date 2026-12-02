import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';

/// Forgot password -> server creates a reset token. In development the API returns it
/// (devResetToken) so you can continue straight away; in production it is sent by email/SMS.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});
  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _login = TextEditingController();
  bool _busy = false;
  String? _message, _devToken;

  Future<void> _send() async {
    setState(() => _busy = true);
    try {
      final r = await Api.I.post('/auth/forgot-password', {'login': _login.text.trim()}, true);
      setState(() { _message = '${r.map['message']}'; _devToken = r.map['devResetToken'] as String?; });
    } catch (e) {
      if (mounted) toast(context, e, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Forgot password')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          if (_message != null) ...[
            Note(_message!, tone: 'green', icon: Icons.mark_email_read_outlined),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => ResetPasswordScreen(token: _devToken))),
              child: Text(_devToken != null ? 'Continue (development mode)' : 'I have a reset code'),
            ),
          ] else ...[
            Text("Enter your email or phone and we'll send you a reset code.", style: context.tt.bodyMedium?.copyWith(color: context.tk.ink2)),
            const SizedBox(height: 14),
            TextField(controller: _login, decoration: const InputDecoration(labelText: 'Email or phone')),
            const SizedBox(height: 16),
            FilledButton(onPressed: _busy ? null : _send, child: const Text('Send reset code')),
            TextButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ResetPasswordScreen())),
              child: const Text('I already have a code'),
            ),
          ],
        ]),
      );
}

class ResetPasswordScreen extends StatefulWidget {
  final String? token;
  const ResetPasswordScreen({super.key, this.token});
  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  late final _token = TextEditingController(text: widget.token ?? '');
  final _pw = TextEditingController(), _pw2 = TextEditingController();
  bool _busy = false;

  Future<void> _save() async {
    if (_pw.text != _pw2.text) return toast(context, "Passwords don't match", error: true);
    setState(() => _busy = true);
    final ok = await guard(context, () => Api.I.post('/auth/reset-password', {'token': _token.text.trim(), 'newPassword': _pw.text}, true),
        success: 'Password changed. Sign in with your new password.');
    if (mounted) setState(() => _busy = false);
    if (ok != null && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('New password')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          if (widget.token == null) ...[
            TextField(controller: _token, decoration: const InputDecoration(labelText: 'Reset code')),
            const SizedBox(height: 12),
          ],
          TextField(controller: _pw, obscureText: true, decoration: const InputDecoration(labelText: 'New password', helperText: 'At least 8 characters with a letter and a number')),
          const SizedBox(height: 12),
          TextField(controller: _pw2, obscureText: true, decoration: const InputDecoration(labelText: 'Repeat new password')),
          const SizedBox(height: 18),
          FilledButton(onPressed: _busy ? null : _save, child: const Text('Change password')),
        ]),
      );
}
