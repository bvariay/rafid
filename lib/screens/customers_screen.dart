import 'package:flutter/material.dart';

import '../db.dart';
import '../fmt.dart';
import '../widgets.dart';

/// Lets the cashier choose a customer (used for credit sales).
Future<Map<String, Object?>?> pickCustomer(BuildContext context) {
  return showDialog<Map<String, Object?>>(
    context: context,
    builder: (_) => const _PickCustomerDialog(),
  );
}

class _PickCustomerDialog extends StatefulWidget {
  const _PickCustomerDialog();

  @override
  State<_PickCustomerDialog> createState() => _PickCustomerDialogState();
}

class _PickCustomerDialogState extends State<_PickCustomerDialog> {
  final _q = TextEditingController();
  List<Map<String, Object?>> _rows = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final rows = await Db.customers(query: _q.text);
    if (!mounted) return;
    setState(() => _rows = rows);
  }

  Future<void> _create() async {
    final r = await contactDialog(context, 'زبون جديد');
    if (r == null) return;
    await Db.saveCustomer(r.name, r.phone);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('اختر الزبون'),
      content: SizedBox(
        width: 420,
        height: 380,
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _q,
                    decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search), labelText: 'بحث', border: OutlineInputBorder()),
                    onChanged: (_) => _load(),
                  ),
                ),
                IconButton(onPressed: _create, icon: const Icon(Icons.person_add), tooltip: 'زبون جديد'),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _rows.isEmpty
                  ? const Center(child: Text('لا يوجد زبائن'))
                  : ListView(
                      children: [
                        for (final c in _rows)
                          ListTile(
                            title: Text(c['name'] as String),
                            subtitle: Text('${c['phone'] ?? ''}'),
                            trailing: Text(money(c['balance'] as num)),
                            onTap: () => Navigator.pop(context, c),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء'))],
    );
  }
}

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  final _q = TextEditingController();
  List<Map<String, Object?>> _rows = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final rows = await Db.customers(query: _q.text);
    if (!mounted) return;
    setState(() => _rows = rows);
  }

  Future<void> _add() async {
    final r = await contactDialog(context, 'زبون جديد');
    if (r == null) return;
    await Db.saveCustomer(r.name, r.phone);
    _load();
  }

  Future<void> _edit(Map<String, Object?> c) async {
    final r = await contactDialog(context, 'تعديل الزبون',
        name: c['name'] as String, phone: '${c['phone'] ?? ''}');
    if (r == null) return;
    await Db.saveCustomer(r.name, r.phone, id: c['id'] as int);
    _load();
  }

  Future<void> _delete(Map<String, Object?> c) async {
    if ((c['balance'] as num).abs() > 0.0001) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('لا يمكن حذف زبون عليه رصيد')));
      return;
    }
    if (await confirmDialog(context, 'حذف الزبون؟', c['name'] as String)) {
      await Db.deleteCustomer(c['id'] as int);
      _load();
    }
  }

  Future<void> _statement(Map<String, Object?> c) async {
    await showDialog<void>(context: context, builder: (_) => _StatementDialog(customer: c));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final err = Theme.of(context).colorScheme.error;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _q,
                  decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      labelText: 'بحث بالاسم أو الهاتف',
                      border: OutlineInputBorder()),
                  onChanged: (_) => _load(),
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                  onPressed: _add, icon: const Icon(Icons.person_add), label: const Text('زبون جديد')),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Card(
              child: _rows.isEmpty
                  ? const Center(child: Text('لا يوجد زبائن'))
                  : ListView.separated(
                      itemCount: _rows.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, i) {
                        final c = _rows[i];
                        final bal = (c['balance'] as num).toDouble();
                        return ListTile(
                          leading: const CircleAvatar(child: Icon(Icons.person)),
                          title: Text(c['name'] as String),
                          subtitle: Text('${c['phone'] ?? ''}'),
                          onTap: () => _statement(c),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                bal > 0 ? 'عليه ${money(bal)}' : 'لا دين',
                                style: TextStyle(
                                    color: bal > 0 ? err : null, fontWeight: FontWeight.w600),
                              ),
                              IconButton(icon: const Icon(Icons.edit), onPressed: () => _edit(c)),
                              IconButton(
                                  icon: const Icon(Icons.delete_outline), onPressed: () => _delete(c)),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatementDialog extends StatefulWidget {
  final Map<String, Object?> customer;
  const _StatementDialog({required this.customer});

  @override
  State<_StatementDialog> createState() => _StatementDialogState();
}

class _StatementDialogState extends State<_StatementDialog> {
  List<Map<String, Object?>> _entries = [];
  double _balance = 0;

  int get _id => widget.customer['id'] as int;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final entries = await Db.customerStatement(_id);
    final all = await Db.customers();
    final me = all.firstWhere((c) => c['id'] == _id, orElse: () => widget.customer);
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _balance = (me['balance'] as num).toDouble();
    });
  }

  Future<void> _pay() async {
    final r = await amountDialog(context, 'تسجيل دفعة');
    if (r == null) return;
    await Db.addCustomerPayment(_id, r.amount, r.note);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final err = Theme.of(context).colorScheme.error;
    return AlertDialog(
      title: Text('كشف حساب: ${widget.customer['name']}'),
      content: SizedBox(
        width: 480,
        height: 420,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('الرصيد المستحق: ${money(_balance)}',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(color: _balance > 0 ? err : null)),
            const Divider(),
            Expanded(
              child: _entries.isEmpty
                  ? const Center(child: Text('لا توجد حركات'))
                  : ListView(
                      children: [
                        for (final e in _entries)
                          ListTile(
                            dense: true,
                            leading: Icon(e['kind'] == 'sale' ? Icons.shopping_cart : Icons.payments,
                                color: e['kind'] == 'sale' ? err : Colors.green),
                            title: Text(e['kind'] == 'sale' ? 'فاتورة آجلة #${e['ref']}' : 'دفعة'),
                            subtitle: Text(shortDate(e['d'])),
                            trailing: Text(
                                '${e['kind'] == 'sale' ? '+' : '-'}${money(e['amount'] as num)}'),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('إغلاق')),
        FilledButton.icon(onPressed: _pay, icon: const Icon(Icons.add), label: const Text('تسجيل دفعة')),
      ],
    );
  }
}
