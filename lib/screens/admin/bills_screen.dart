import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../../widgets/invoice.dart';

/// Admin bill sheet: view, record payment, cancel, PDF. Returns true when something changed.
/// (Always returns true so the caller refreshes its list after the sheet closes.)
Future<bool> showAdminBill(BuildContext context, String id) async {
  await showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (c) => SizedBox(
    height: MediaQuery.of(c).size.height * 0.9,
    child: _AdminBill(id: id),
  ));
  return true;
}

class _AdminBill extends StatefulWidget {
  final String id;
  const _AdminBill({required this.id});
  @override
  State<_AdminBill> createState() => _AdminBillState();
}

class _AdminBillState extends State<_AdminBill> {
  final _key = GlobalKey<LoaderState<Map<String, dynamic>>>();
  final _amount = TextEditingController(), _ref = TextEditingController();
  String _method = 'cash';
  bool _busy = false;

  Future<void> _pay(Map inv) async {
    final amt = num.tryParse(_amount.text.trim());
    if (amt == null || amt <= 0) return toast(context, 'Enter the amount received', error: true);
    setState(() => _busy = true);
    final r = await guard(context, () => Api.I.post('/invoices/${widget.id}/payments', {
      'amount': amt, 'method': _method, if (_ref.text.trim().isNotEmpty) 'transactionRef': _ref.text.trim(),
    }), success: 'Payment of ${money(amt)} recorded');
    if (mounted) setState(() => _busy = false);
    if (r != null) { _amount.clear(); _ref.clear(); _key.currentState?.reload(); }
  }

  @override
  Widget build(BuildContext context) => Loader<Map<String, dynamic>>(
          key: _key,
          load: () async => (await Api.I.get('/invoices/${widget.id}')).map,
          builder: (context, inv, _) {
            final open = ['unpaid', 'partial', 'overdue'].contains(inv['status']);
            if (open && _amount.text.isEmpty) _amount.text = '${toNum(inv['balance_due'])}';
            return ListView(padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 24), children: [
              InvoiceBody(inv),
              const SizedBox(height: 14),
              if (open) Section(title: 'Record payment', child: Column(children: [
                TextField(controller: _amount, keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: 'Amount (₹)', helperText: 'Balance ${money(inv['balance_due'])}')),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _method, decoration: const InputDecoration(labelText: 'Paid by'),
                  items: const [
                    DropdownMenuItem(value: 'cash', child: Text('Cash')), DropdownMenuItem(value: 'upi', child: Text('UPI')),
                    DropdownMenuItem(value: 'card', child: Text('Card')), DropdownMenuItem(value: 'bank_transfer', child: Text('Bank transfer')),
                    DropdownMenuItem(value: 'online', child: Text('Online')),
                  ],
                  onChanged: (v) => _method = v ?? 'cash',
                ),
                const SizedBox(height: 10),
                TextField(controller: _ref, decoration: const InputDecoration(labelText: 'Reference (optional)', hintText: 'UPI / card transaction id')),
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: context.tk.green, minimumSize: const Size.fromHeight(48)),
                  onPressed: _busy ? null : () => _pay(inv), icon: const Icon(Icons.payments_outlined), label: const Text('Record payment'),
                ),
              ])),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: PdfButton(path: '/invoices/${widget.id}/pdf', invoiceNo: '${inv['invoice_no']}')),
                if (inv['status'] != 'cancelled' && toNum(inv['amount_paid']) == 0) ...[
                  const SizedBox(width: 8),
                  TextButton(onPressed: () async {
                    final reason = await confirm(context, title: 'Cancel this bill?', message: 'The member will no longer owe this amount.', confirmLabel: 'Cancel bill', destructive: true, withReason: true);
                    if (reason == null || !context.mounted) return;
                    final r = await guard(context, () => Api.I.post('/invoices/${widget.id}/cancel', {if (reason.isNotEmpty) 'reason': reason}), success: 'Bill cancelled');
                    if (r != null) _key.currentState?.reload();
                  }, child: const Text('Cancel bill')),
                ],
              ]),
            ]);
          },
        );
}

/* ===================================================================== list */

class AdminBillsScreen extends StatefulWidget {
  const AdminBillsScreen({super.key});
  @override
  State<AdminBillsScreen> createState() => _AdminBillsScreenState();
}

class _AdminBillsScreenState extends State<AdminBillsScreen> {
  String _status = 'open', _search = '';
  Timer? _deb;
  int _v = 0;

  Future<void> _generate() async {
    final now = DateTime.now();
    final month = await showDialog<DateTime>(context: context, builder: (c) => SimpleDialog(
      title: const Text('Create monthly bills'),
      children: [
        Padding(padding: const EdgeInsets.fromLTRB(24, 0, 24, 8), child: Text('Bills every active membership whose next month starts in the chosen month. Existing bills are skipped. This also runs automatically every night.', style: c.tt.bodySmall)),
        for (final m in [DateTime(now.year, now.month), DateTime(now.year, now.month + 1)])
          SimpleDialogOption(onPressed: () => Navigator.pop(c, m), child: Text(monthLabel(m), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
      ],
    ));
    if (month == null || !mounted) return;
    final r = await guard(context, () => Api.I.post('/invoices/generate-monthly', {'month': isoMonth(month)}));
    if (r != null && mounted) {
      final n = toNum(r.map['created']);
      toast(context, n > 0 ? '$n bills created for ${monthLabel(month)}' : 'All bills for ${monthLabel(month)} already exist');
      setState(() => _v++);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Bills'), actions: [
          IconButton(tooltip: 'Create monthly bills', onPressed: _generate, icon: const Icon(Icons.event_repeat)),
        ]),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () async { if (await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const NewBillScreen())) == true) setState(() => _v++); },
          icon: const Icon(Icons.note_add_outlined), label: const Text('New bill'),
        ),
        body: PagedList(
          key: ValueKey('$_status|$_search|$_v'),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 90),
          header: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
              for (final s in const [('open', 'To collect'), ('overdue', 'Overdue'), ('paid', 'Paid'), ('cancelled', 'Cancelled'), ('all', 'All')])
                Padding(padding: const EdgeInsets.only(right: 6), child: ChoiceChip(label: Text(s.$2), selected: _status == s.$1, onSelected: (_) => setState(() => _status = s.$1))),
            ])),
            const SizedBox(height: 8),
            TextFormField(initialValue: _search, decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Member or bill number'),
              onChanged: (v) { _deb?.cancel(); _deb = Timer(const Duration(milliseconds: 350), () => setState(() => _search = v)); }),
            const SizedBox(height: 8),
          ]),
          fetch: (page) => Api.I.get('/invoices', {'page': page, 'status': _status == 'all' ? null : _status, 'search': _search}),
          empty: EmptyState(icon: Icons.receipt_long_outlined, title: _status == 'open' ? 'Nothing to collect' : 'No bills match'),
          itemBuilder: (context, inv) => InvoiceTile(inv, showMember: true, onTap: () async { if (await showAdminBill(context, '${inv['id']}')) setState(() => _v++); }),
        ),
      );
}

/* ===================================================================== manual bill */

class NewBillScreen extends StatefulWidget {
  const NewBillScreen({super.key});
  @override
  State<NewBillScreen> createState() => _NewBillScreenState();
}

class _NewBillScreenState extends State<NewBillScreen> {
  Map<String, dynamic>? _member;
  final _items = <Map<String, TextEditingController>>[];
  final _discount = TextEditingController();
  bool _busy = false;

  void _addItem() => _items.add({'d': TextEditingController(), 'q': TextEditingController(text: '1'), 'p': TextEditingController()});

  @override
  void initState() {
    super.initState();
    _addItem();
  }

  num get _total => _items.fold<num>(0, (s, it) => s + (num.tryParse(it['q']!.text) ?? 0) * (num.tryParse(it['p']!.text) ?? 0)) - (num.tryParse(_discount.text) ?? 0);

  Future<void> _save() async {
    if (_member == null) return toast(context, 'Choose a member', error: true);
    final items = [
      for (final it in _items)
        if (it['d']!.text.trim().isNotEmpty) {'description': it['d']!.text.trim(), 'quantity': int.tryParse(it['q']!.text) ?? 1, 'unitPrice': num.tryParse(it['p']!.text) ?? 0},
    ];
    if (items.isEmpty) return toast(context, 'Add at least one item', error: true);
    setState(() => _busy = true);
    final r = await guard(context, () => Api.I.post('/invoices', {
      'memberId': _member!['member_id'], 'invoiceType': 'other', 'items': items,
      if (_discount.text.trim().isNotEmpty) 'discount': num.tryParse(_discount.text.trim()) ?? 0,
    }), success: 'Bill created');
    if (mounted) setState(() => _busy = false);
    if (r != null && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('New bill')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Text('For personal training, lockers, merchandise and other one-off charges.', style: context.tt.bodySmall),
          const SizedBox(height: 12),
          Card(child: ListTile(
            leading: const Icon(Icons.person_search_outlined),
            title: Text(_member == null ? 'Choose a member' : '${_member!['full_name']}'),
            subtitle: _member == null ? null : Text('${_member!['member_code']}'),
            onTap: () async { final m = await pickMember(context); if (m != null) setState(() => _member = m); },
          )),
          const SizedBox(height: 12),
          for (var i = 0; i < _items.length; i++)
            Card(margin: const EdgeInsets.only(bottom: 8), child: Padding(padding: const EdgeInsets.all(12), child: Column(children: [
              Row(children: [
                Expanded(child: TextField(controller: _items[i]['d'], decoration: InputDecoration(labelText: 'Item ${i + 1}', hintText: 'Personal training session'))),
                IconButton(onPressed: _items.length == 1 ? null : () => setState(() => _items.removeAt(i)), icon: const Icon(Icons.delete_outline)),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                SizedBox(width: 80, child: TextField(controller: _items[i]['q'], keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Qty'))),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: _items[i]['p'], keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Price (₹)'))),
              ]),
            ]))),
          Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: () => setState(_addItem), icon: const Icon(Icons.add), label: const Text('Add item'))),
          TextField(controller: _discount, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Discount (₹)')),
          const SizedBox(height: 16),
          Row(children: [
            Text('Total', style: context.tt.titleMedium), const Spacer(),
            Text(money(_total < 0 ? 0 : _total), style: numStyle(context, size: 26)),
          ]),
          const SizedBox(height: 12),
          FilledButton(onPressed: _busy ? null : _save, child: const Text('Create bill')),
        ]),
      );
}

/* ===================================================================== payments */

class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});
  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  DateTimeRange _range = DateTimeRange(start: DateTime(DateTime.now().year, DateTime.now().month), end: DateTime.now());
  num? _sum;
  int _v = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Payments'), actions: [
          IconButton(tooltip: 'Choose dates', icon: const Icon(Icons.date_range), onPressed: () async {
            final r = await showDateRangePicker(context: context, firstDate: DateTime(2020), lastDate: DateTime.now(), initialDateRange: _range);
            if (r != null) setState(() { _range = r; _v++; });
          }),
        ]),
        body: PagedList(
          key: ValueKey(_v),
          header: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(children: [
              Expanded(child: Text('${date(_range.start)} – ${date(_range.end)}', style: context.tt.bodySmall)),
              if (_sum != null) Text(money(_sum), style: numStyle(context, size: 22)),
            ]),
          ),
          fetch: (page) async {
            final r = await Api.I.get('/payments', {'page': page, 'from': isoDate(_range.start), 'to': isoDate(_range.end)});
            final sum = r.meta?['sumAmount'];
            WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted && sum != _sum) setState(() => _sum = toNum(sum)); });
            return r;
          },
          empty: const EmptyState(icon: Icons.account_balance_wallet_outlined, title: 'No payments in this period'),
          itemBuilder: (context, p) => ListTile(
            title: Text('${p['full_name']}'),
            subtitle: Text('${dateTime(p['paid_at'])} · ${titleCase(p['method'])} · ${p['invoice_no']}'),
            trailing: Text(money(p['amount']), style: numStyle(context, size: 17)),
            onTap: () => showAdminBill(context, '${p['invoice_id']}'),
            onLongPress: () async {
              final ok = await confirm(context, title: 'Reverse this payment?', message: '${money(p['amount'])} from ${p['full_name']}. Use only for payments entered by mistake.', confirmLabel: 'Reverse payment', destructive: true);
              if (ok == null || !context.mounted) return;
              if (await guard(context, () => Api.I.delete('/payments/${p['id']}'), success: 'Payment reversed') != null) setState(() => _v++);
            },
          ),
        ),
      );
}
