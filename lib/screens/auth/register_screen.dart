import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _name = TextEditingController(), _phone = TextEditingController(), _email = TextEditingController(), _pw = TextEditingController();
  String _gender = '';
  DateTime? _dob;
  bool _busy = false;
  ApiException? _error;
  Map<String, dynamic>? _done;

  Future<void> _submit() async {
    setState(() { _busy = true; _error = null; });
    try {
      final body = <String, dynamic>{
        'fullName': _name.text.trim(),
        if (_phone.text.trim().isNotEmpty) 'phone': _phone.text.trim(),
        if (_email.text.trim().isNotEmpty) 'email': _email.text.trim(),
        'password': _pw.text,
        if (_gender.isNotEmpty) 'gender': _gender,
        if (_dob != null) 'dateOfBirth': isoDate(_dob!),
      };
      final r = await Api.I.post('/auth/register', body, true);
      setState(() => _done = (r.map['member'] as Map).cast<String, dynamic>());
    } on ApiException catch (e) {
      setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final errs = _error?.fieldErrors ?? {};
    return Scaffold(
      appBar: AppBar(title: const Text('Join the gym')),
      body: _done != null
          ? ListView(padding: const EdgeInsets.all(20), children: [
              Note('Registration received. Your member code is ${_done!['memberCode']}.', tone: 'green', icon: Icons.check_circle_outline),
              const SizedBox(height: 14),
              Text("The front desk will activate your account after you pay the registration fee. You can sign in once it's active.",
                style: context.tt.bodyLarge?.copyWith(color: context.tk.ink2)),
              const SizedBox(height: 20),
              FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Back to sign in')),
            ])
          : ListView(padding: const EdgeInsets.all(20), children: [
              Text('Create your member account. The front desk activates it when you complete registration.', style: context.tt.bodyMedium?.copyWith(color: context.tk.ink2)),
              const SizedBox(height: 16),
              if (_error != null && errs.isEmpty) ...[ErrorBox(error: _error!), const SizedBox(height: 12)],
              TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: InputDecoration(labelText: 'Full name', errorText: errs['fullName'])),
              const SizedBox(height: 12),
              TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: 'Phone', hintText: '10-digit mobile', errorText: errs['phone'])),
              const SizedBox(height: 12),
              TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: InputDecoration(labelText: 'Email', helperText: 'Optional if you gave a phone number', errorText: errs['email'])),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: DropdownButtonFormField<String>(
                  initialValue: _gender, decoration: const InputDecoration(labelText: 'Gender'),
                  items: const [
                    DropdownMenuItem(value: '', child: Text('Prefer not to say')),
                    DropdownMenuItem(value: 'female', child: Text('Female')),
                    DropdownMenuItem(value: 'male', child: Text('Male')),
                    DropdownMenuItem(value: 'other', child: Text('Other')),
                  ],
                  onChanged: (v) => setState(() => _gender = v ?? ''),
                )),
                const SizedBox(width: 12),
                Expanded(child: InkWell(
                  onTap: () async {
                    final d = await showDatePicker(context: context, firstDate: DateTime(1930), lastDate: DateTime.now(), initialDate: DateTime(2000));
                    if (d != null) setState(() => _dob = d);
                  },
                  child: InputDecorator(decoration: const InputDecoration(labelText: 'Date of birth'), child: Text(_dob == null ? 'Choose' : date(_dob))),
                )),
              ]),
              const SizedBox(height: 12),
              TextField(controller: _pw, obscureText: true, decoration: InputDecoration(labelText: 'Password', helperText: 'At least 8 characters with a letter and a number', errorText: errs['password'])),
              const SizedBox(height: 20),
              FilledButton(onPressed: _busy ? null : _submit, style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                child: _busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)) : const Text('Create account')),
            ]),
    );
  }
}
