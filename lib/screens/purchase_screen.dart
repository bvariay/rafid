import 'package:flutter/material.dart';

import '../db.dart';
import '../fmt.dart';

/// Purchase invoice: adds stock and updates each product's cost price.
class PurchaseScreen extends StatefulWidget {
  final Map<String, Object?>? supplier;
  const PurchaseScreen({super.key, this.supplier});

  @override
  State<PurchaseScreen> createState() => _PurchaseScreenState();
}

class _PurchaseScreenState extends State<PurchaseScreen> {
  final _search = TextEditingController();
  final _paid = TextEditingController();
  final List<PurchaseLine> _lines = [];
  List<Map<String, Object?>> _suggestions = [];
  List<Map<String, Object?>> _suppliers = [];
  int? _supplierId;
  bool _paidTouched = false;

  @override
  void initState() {
    super.initState();
    _supplierId = widget.supplier?['id'] as int?;
    _loadSuppliers();
  }

  @override
  void dispose() {
    _search.dispose();
    _paid.dispose();
    super.dispose();
  }

  Future<void> _loadSuppliers() async {
    final rows = await Db.suppliers();
    if (!mounted) return;
    setState(() => _suppliers = rows);
  }

  double get _total => _lines.fold(0, (s, l) => s + l.total);

  void _syncPaid() {
    if (!_paidTouched) _paid.text = _total == 0 ? '' : '${_total}';
  }

  Future<void> _onChanged(String text) async {
    if (text.trim().isEmpty) {
      setState(() => _suggestions = []);
      return;
    }
    final rows = await Db.products(query: text, limit: 6);
    if (!mounted) return;
    setState(() => _suggestions = rows);
  }

  Future<void> _addProduct(Map<String, Object?> p) async {
    final idx = _lines.indexWhere((l) => l.productId == p['id']);
    setState(() {
      if (idx >= 0) {
        _lines[idx].qty += 1;
      } else {
        _lines.add(PurchaseLine(p, 1, (p['cost'] as num).toDouble()));
      }
      _suggestions = [];
      _syncPaid();
    });
    _search.clear();
  }

  Future<void> _editLine(int i) async {
    final l = _lines[i];
    final qty = TextEditingController(text: '${l.qty}');
    final cost = TextEditingController(text: '${l.cost}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.name),
        content: SizedBox(
          width: 340,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: qty,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'الكمية', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: cost,
                keyboardType: TextInputType.number,
                decoration:
                    const InputDecoration(labelText: 'سعر الشراء للوحدة', border: OutlineInputBorder()),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (ok == true) {
      final q = double.tryParse(qty.text.trim());
      final c = double.tryParse(cost.text.trim());
      if (q != null && q > 0 && c != null && c >= 0) {
        setState(() {
          l.qty = q;
          l.cost = c;
          _syncPaid();
        });
      }
    }
  }

  Future<void> _save() async {
    if (_lines.isEmpty) return;
    final paid = double.tryParse(_paid.text.trim()) ?? 0;
    if (paid < _total && _supplierId == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('اختر المورد عند الشراء بالآجل')));
      return;
    }
    final id = await Db.savePurchase(_supplierId, List.of(_lines), paid.clamp(0, _total).toDouble());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم حفظ فاتورة الشراء رقم $id')));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('فاتورة شراء')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: Column(
                children: [
                  TextField(
                    controller: _search,
                    autofocus: true,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      labelText: 'ابحث عن صنف لإضافته',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: _onChanged,
                  ),
                  if (_suggestions.isNotEmpty)
                    Card(
                      child: Column(
                        children: [
                          for (final p in _suggestions)
                            ListTile(
                              dense: true,
                              title: Text(p['name'] as String),
                              subtitle: Text('المخزون: ${qtyText(p['stock'] as num)}'),
                              trailing: Text(money(p['cost'] as num)),
                              onTap: () => _addProduct(p),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: Card(
                      child: _lines.isEmpty
                          ? const Center(child: Text('أضف أصنافاً للفاتورة'))
                          : ListView.separated(
                              itemCount: _lines.length,
                              separatorBuilder: (_, __) => const Divider(height: 1),
                              itemBuilder: (context, i) {
                                final l = _lines[i];
                                return ListTile(
                                  title: Text(l.name),
                                  subtitle: Text('${qtyText(l.qty)} × ${money(l.cost)}'),
                                  onTap: () => _editLine(i),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(money(l.total)),
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline),
                                        onPressed: () => setState(() {
                                          _lines.removeAt(i);
                                          _syncPaid();
                                        }),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            SizedBox(
              width: 320,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<int?>(
                        value: _supplierId,
                        decoration: const InputDecoration(labelText: 'المورد', border: OutlineInputBorder()),
                        items: [
                          const DropdownMenuItem<int?>(value: null, child: Text('بدون مورد (نقدي)')),
                          for (final s in _suppliers)
                            DropdownMenuItem<int?>(value: s['id'] as int, child: Text(s['name'] as String)),
                        ],
                        onChanged: (v) => setState(() => _supplierId = v),
                      ),
                      const SizedBox(height: 12),
                      Text('الإجمالي', style: Theme.of(context).textTheme.labelLarge),
                      Text(money(_total),
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary)),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _paid,
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: 'المدفوع الآن', border: OutlineInputBorder()),
                        onChanged: (_) => _paidTouched = true,
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _lines.isEmpty ? null : _save,
                        icon: const Icon(Icons.check),
                        label: const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12), child: Text('حفظ الفاتورة')),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
