import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/file_saver.dart';
import '../core/format.dart';
import '../core/theme.dart';
import 'common.dart';

/// Download a bill PDF and open it. [path] = '/invoices/:id/pdf' (admin) or '/me/invoices/:id/pdf' (member)
Future<void> openBillPdf(BuildContext context, String path, String invoiceNo) async {
  toast(context, 'Preparing $invoiceNo.pdf…');
  try {
    final bytes = await Api.I.download(path);
    final msg = await saveAndOpen(bytes, '$invoiceNo.pdf');
    if (context.mounted) toast(context, msg);
  } catch (e) {
    if (context.mounted) toast(context, e, error: true);
  }
}

class PdfButton extends StatefulWidget {
  final String path;
  final String invoiceNo;
  final bool compact;
  const PdfButton({super.key, required this.path, required this.invoiceNo, this.compact = false});
  @override
  State<PdfButton> createState() => _PdfButtonState();
}

class _PdfButtonState extends State<PdfButton> {
  bool _busy = false;
  Future<void> _go() async {
    setState(() => _busy = true);
    await openBillPdf(context, widget.path, widget.invoiceNo);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final icon = _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.picture_as_pdf_outlined);
    if (widget.compact) return IconButton(onPressed: _busy ? null : _go, icon: icon, tooltip: 'Download PDF');
    return OutlinedButton.icon(onPressed: _busy ? null : _go, icon: icon, label: const Text('Download PDF'));
  }
}

/// Read-only bill body (items, totals, payments)
class InvoiceBody extends StatelessWidget {
  final Map<String, dynamic> inv;
  const InvoiceBody(this.inv, {super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tk;
    final open = inv['status'] != 'cancelled' && toNum(inv['balance_due']) > 0;
    Widget line(String a, String b, {bool strong = false, Color? color}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Expanded(child: Text(a, style: TextStyle(fontWeight: strong ? FontWeight.w600 : FontWeight.w400, color: strong ? t.ink : t.ink2))),
            Text(b, style: numStyle(context, size: strong ? 18 : 16, color: color)),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Text('${inv['invoice_no']}', style: context.tt.titleMedium), const SizedBox(width: 8), StatusBadge(inv['status'])]),
          const SizedBox(height: 4),
          Text('${inv['full_name']} · ${inv['member_code']}', style: context.tt.bodySmall),
          Text('Issued ${date(inv['issue_date'])} · Due ${date(inv['due_date'])}', style: context.tt.bodySmall),
          if (inv['period_start'] != null) Text('Period ${date(inv['period_start'])} – ${date(inv['period_end'])}', style: context.tt.bodySmall),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(open ? 'Balance due' : 'Total', style: context.tt.labelMedium),
          Text(money(open ? inv['balance_due'] : inv['total_amount']), style: numStyle(context, size: 30, color: inv['status'] == 'overdue' ? t.red : null)),
        ]),
      ]),
      const SizedBox(height: 12),
      for (final it in (inv['items'] as List? ?? const []))
        line('${it['description']}${toNum(it['quantity']) > 1 ? ' × ${it['quantity']}' : ''}', money(it['amount'])),
      if (toNum(inv['discount']) > 0) line('Discount', '− ${money(inv['discount'])}'),
      if (toNum(inv['tax_amount']) > 0) line('Tax', money(inv['tax_amount'])),
      if (toNum(inv['late_fee']) > 0) line('Late fee', money(inv['late_fee'])),
      const Divider(),
      line('Total', money(inv['total_amount']), strong: true),
      if (toNum(inv['amount_paid']) > 0) line('Paid', '− ${money(inv['amount_paid'])}', color: t.green),
      if ((inv['payments'] as List? ?? const []).isNotEmpty) ...[
        const SizedBox(height: 10),
        Text('Payments', style: context.tt.titleSmall),
        for (final p in inv['payments'] as List)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              Expanded(child: Text('${dateTime(p['paid_at'])} · ${titleCase(p['method'])}${p['transaction_ref'] != null ? ' · ${p['transaction_ref']}' : ''}', style: context.tt.bodySmall)),
              Text(money(p['amount']), style: numStyle(context, size: 15)),
            ]),
          ),
      ],
      if ((inv['notes'] ?? '').toString().isNotEmpty) ...[const SizedBox(height: 8), Text('${inv['notes']}', style: context.tt.bodySmall)],
    ]);
  }
}

/// One row in a bill list
class InvoiceTile extends StatelessWidget {
  final Map<String, dynamic> inv;
  final VoidCallback onTap;
  final bool showMember;
  final Widget? trailing;
  const InvoiceTile(this.inv, {super.key, required this.onTap, this.showMember = false, this.trailing});

  @override
  Widget build(BuildContext context) {
    final t = context.tk;
    final open = !['paid', 'cancelled'].contains(inv['status']);
    final days = inv['days_to_due'];
    final sub = inv['period_start'] != null
        ? '${shortDate(inv['period_start'])} – ${shortDate(inv['period_end'])}'
        : 'Issued ${date(inv['issue_date'])}';
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
      title: Text(showMember ? '${inv['full_name']}' : invoiceTypeLabel(inv['invoice_type'])),
      subtitle: Text([
        if (showMember) invoiceTypeLabel(inv['invoice_type']),
        sub,
        if (open && days != null) 'due ${relDays(days)}',
      ].join(' · '), style: TextStyle(color: open && toNum(days) < 0 ? t.red : t.ink3)),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(money(open ? inv['balance_due'] : inv['total_amount']), style: numStyle(context, size: 17)),
          const SizedBox(height: 2),
          StatusBadge(inv['status']),
        ]),
        if (trailing != null) trailing!,
      ]),
    );
  }
}
