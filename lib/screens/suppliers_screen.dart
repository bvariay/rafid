import 'package:flutter/material.dart';

import '../db.dart';
import '../fmt.dart';
import '../widgets.dart';
import 'purchase_screen.dart';

class SuppliersScreen extends StatefulWidget {
  const SuppliersScreen({super.key});

  @override
  State<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends State<SuppliersScreen> {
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
    final rows = await Db.suppliers(query: _q.text);
    if (!mounted) return;
    setState(() => _rows = rows);
  }

  Future<void> _add() async {
    final r = await contactDialog(context, 'مورد جديد');
    if (r == null) return;
    await Db.saveSupplier(r.name, r.phone);
    _load();
  }

  Future<void> _edit(Map<String, Object?> s) async {
    final r = await contactDialog(context, 'تعديل المورد',
        name: s['name'] as String, phone: '${s['phone'] ?? ''}');
    if (r == null) return;
    await Db.saveSupplier(r.name, r.phone, id: s['id'] as int);
    _load();
  }

  Future<void> _delete(Map<String, Object?> s) async {
    if ((s['balance'] as num).abs() > 0.0001) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('لا يمكن حذف مورد له رصيد')));
      return;
    }
    if (await confirmDialog(context, 'حذف المورد؟', s['name'] as String)) {
      await Db.deleteSupplier(s['id'] as int);
      _load();
    }
  }

  Future<void> _statement(Map<String, Object?> s) async {
    await showDialog<void>(context: context, builder: (_) => _SupplierStatement(supplier: s));
    _load();
  }

  Future<void> _newPurchase([Map<String, Object?>? supplier]) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => PurchaseScreen(supplier: supplier)));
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
              OutlinedButton.icon(
                  onPressed: _add, icon: const Icon(Icons.add_business), label: const Text('مورد جديد')),
              const SizedBox(width: 8),
              FilledButton.icon(
                  onPressed: () => _newPurchase(),
                  icon: const Icon(Icons.local_shipping),
                  label: const Text('فاتورة شراء')),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Card(
              child: _rows.isEmpty
                  ? const Center(child: Text('لا يوجد موردون'))
                  : ListView.separated(
                      itemCount: _rows.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, i) {
                        final s = _rows[i];
                        final bal = (s['balance'] as num).toDouble();
                        return ListTile(
                          leading: const CircleAvatar(child: Icon(Icons.local_shipping)),
                          title: Text(s['name'] as String),
                          subtitle: Text('${s['phone'] ?? ''}'),
                          onTap: () => _statement(s),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(bal > 0 ? 'له ${money(bal)}' : 'لا مستحقات',
                                  style: TextStyle(
                                      color: bal > 0 ? err : null, fontWeight: FontWeight.w600)),
                              IconButton(
                                  icon: const Icon(Icons.add_shopping_cart),
                                  tooltip: 'فاتورة شراء',
                                  onPressed: () => _newPurchase(s)),
                              IconButton(icon: const Icon(Icons.edit), onPressed: () => _edit(s)),
                              IconButton(
                                  icon: const Icon(Icons.delete_outline), onPressed: () => _delete(s)),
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

class _SupplierStatement extends StatefulWidget {
  final Map<String, Object?> supplier;
  const _SupplierStatement({required this.supplier});

  @override
  State<_SupplierStatement> createState() => _SupplierStatementState();
}

class _SupplierStatementState extends State<_SupplierStatement> {
  List<Map<String, Object?>> _entries = [];
  double _balance = 0;

  int get _id => widget.supplier['id'] as int;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final entries = await Db.supplierStatement(_id);
    final all = await Db.suppliers();
    final me = all.firstWhere((s) => s['id'] == _id, orElse: () => widget.supplier);
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _balance = (me['balance'] as num).toDouble();
    });
  }

  Future<void> _pay() async {
    final r = await amountDialog(context, 'تسجيل دفعة للمورد');
    if (r == null) return;
    await Db.addSupplierPayment(_id, r.amount, r.note);
    _load();
  }

  String _label(Map<String, Object?> e) {
    switch (e['kind']) {
      case 'purchase':
        return 'فاتورة شراء #${e['ref']}';
      case 'paid_now':
        return 'مدفوع عند الشراء #${e['ref']}';
      default:
        return 'دفعة';
    }
  }

  @override
  Widget build(BuildContext context) {
    final err = Theme.of(context).colorScheme.error;
    return AlertDialog(
      title: Text('كشف حساب: ${widget.supplier['name']}'),
      content: SizedBox(
        width: 480,
        height: 420,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('المستحق للمورد: ${money(_balance)}',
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
                            leading: Icon(e['kind'] == 'purchase' ? Icons.shopping_bag : Icons.payments,
                                color: e['kind'] == 'purchase' ? err : Colors.green),
                            title: Text(_label(e)),
                            subtitle: Text(shortDate(e['d'])),
                            trailing: Text(
                                '${e['kind'] == 'purchase' ? '+' : '-'}${money(e['amount'] as num)}'),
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
