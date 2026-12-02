import 'package:flutter/material.dart';

import '../../core/api.dart';
import '../../widgets/common.dart';
import '../../widgets/invoice.dart';

class MemberBillsScreen extends StatefulWidget {
  const MemberBillsScreen({super.key});
  @override
  State<MemberBillsScreen> createState() => _MemberBillsScreenState();
}

class _MemberBillsScreenState extends State<MemberBillsScreen> {
  String _tab = 'open';

  void _open(Map<String, dynamic> inv) {
    showModalBottomSheet(context: context, isScrollControlled: true, builder: (c) => SizedBox(
      height: MediaQuery.of(c).size.height * 0.85,
      child: Loader<Map<String, dynamic>>(
        load: () async => (await Api.I.get('/me/invoices/${inv['id']}')).map,
        builder: (c, full, _) => ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
          InvoiceBody(full),
          const SizedBox(height: 16),
          PdfButton(path: '/me/invoices/${inv['id']}/pdf', invoiceNo: '${full['invoice_no']}'),
        ]),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Bills')),
        body: PagedList(
          key: ValueKey(_tab),
          header: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SegmentedButton<String>(
              segments: const [ButtonSegment(value: 'open', label: Text('To pay')), ButtonSegment(value: 'paid', label: Text('Paid')), ButtonSegment(value: 'all', label: Text('All'))],
              selected: {_tab},
              onSelectionChanged: (s) => setState(() => _tab = s.first),
            ),
          ),
          fetch: (page) => Api.I.get('/me/invoices', {'page': page, 'status': _tab == 'all' ? null : _tab}),
          empty: EmptyState(icon: Icons.receipt_long_outlined, title: _tab == 'open' ? "You're all paid up" : 'No bills here',
            message: _tab == 'open' ? 'New monthly bills appear here when your next month starts.' : null),
          itemBuilder: (context, inv) => InvoiceTile(inv, onTap: () => _open(inv),
            trailing: PdfButton(path: '/me/invoices/${inv['id']}/pdf', invoiceNo: '${inv['invoice_no']}', compact: true)),
        ),
      );
}
