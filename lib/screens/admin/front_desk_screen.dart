import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../scan_screen.dart';

/// Scan a member card (or type the code): first scan punches in, the next punches out.
class FrontDeskScreen extends StatefulWidget {
  const FrontDeskScreen({super.key});
  @override
  State<FrontDeskScreen> createState() => _FrontDeskScreenState();
}

class _FrontDeskScreenState extends State<FrontDeskScreen> {
  final _code = TextEditingController();
  final _today = GlobalKey<LoaderState<Map<String, dynamic>>>();
  Map<String, dynamic>? _result; // {kind: in|out|err, ...}
  bool _busy = false;

  Future<void> _check(String code) async {
    if (code.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      final r = await Api.I.post('/attendance/scan', {'memberCode': code.trim(), 'source': 'qr'});
      setState(() => _result = {'kind': r.map['action'] == 'punch_in' ? 'in' : 'out', ...(r.map['attendance'] as Map).cast<String, dynamic>()});
      _today.currentState?.reload();
    } on ApiException catch (e) {
      setState(() => _result = {'kind': 'err', 'message': e.friendly, 'code': code.trim().toUpperCase()});
    } finally {
      _code.clear();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _scan() async {
    final v = await ScanScreen.open(context, title: 'Scan member card', hint: "Scan the QR on the member's profile screen.", manualLabel: 'Type member code');
    if (v != null) _check(v);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tk;
    final r = _result;
    final (bg, fg) = switch (r?['kind']) { 'in' => (t.greenSoft, t.green), 'out' => (t.blueSoft, t.blue), 'err' => (t.redSoft, t.red), _ => (t.surface2, t.ink3) };
    return Scaffold(
      appBar: AppBar(title: const Text('Front desk')),
      body: Loader<Map<String, dynamic>>(
        key: _today,
        load: () async {
          final x = await Api.I.get('/attendance/today');
          return {'rows': x.list, 'meta': x.meta};
        },
        builder: (context, d, reload) {
          final rows = (d['rows'] as List).cast<Map>();
          final meta = (d['meta'] as Map?) ?? {};
          return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
            FilledButton.icon(
              onPressed: _busy ? null : _scan,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(64), textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              icon: const Icon(Icons.qr_code_scanner, size: 28), label: const Text('Scan member card'),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: TextField(controller: _code, textCapitalization: TextCapitalization.characters, onSubmitted: _check,
                decoration: const InputDecoration(hintText: 'or type code, e.g. GMS1001'))),
              const SizedBox(width: 8),
              OutlinedButton(onPressed: _busy ? null : () => _check(_code.text), child: const Text('Check')),
            ]),
            const SizedBox(height: 12),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
              child: r == null
                  ? Text('The last check appears here.', style: TextStyle(color: fg))
                  : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                        r['kind'] == 'in' ? 'Punched in at ${time(r['punch_in_at'])}'
                          : r['kind'] == 'out' ? 'Punched out · ${duration(r['duration_minutes'])} session'
                          : 'Not checked in · ${r['code']}',
                        style: TextStyle(color: fg, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(r['kind'] == 'err' ? '${r['message']}' : '${r['full_name']}', style: TextStyle(fontFamily: display, fontSize: 26, fontWeight: FontWeight.w600, color: r['kind'] == 'err' ? fg : t.ink)),
                      if (r['kind'] != 'err') Text('${r['member_code']}', style: context.tt.bodySmall),
                    ]),
            ),
            const SizedBox(height: 18),
            Text('Today · ${meta['inside'] ?? 0} inside, ${meta['total'] ?? 0} visits', style: context.tt.titleLarge),
            const SizedBox(height: 8),
            if (rows.isEmpty) const Card(child: EmptyState(icon: Icons.event_available_outlined, title: 'No check-ins yet today'))
            else Card(child: Column(children: [
              for (final a in rows)
                ListTile(
                  title: Text('${a['full_name']}'),
                  subtitle: Text('${a['member_code']} · in ${time(a['punch_in_at'])}${a['punch_out_at'] != null ? ' · out ${time(a['punch_out_at'])}' : ''}'),
                  trailing: a['currently_inside'] == true
                      ? TextButton(onPressed: () async {
                          await guard(context, () => Api.I.post('/attendance/punch-out', {'memberId': a['member_id']}), success: '${a['full_name']} punched out');
                          reload();
                        }, child: const Text('Punch out'))
                      : Text(duration(a['duration_minutes']), style: numStyle(context, size: 16)),
                ),
            ])),
          ]);
        },
      ),
    );
  }
}
