import 'package:flutter/material.dart';

import '../db.dart';
import '../fmt.dart';
import 'customers_screen.dart';

class SalesScreen extends StatefulWidget {
  const SalesScreen({super.key});

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  final _search = TextEditingController();
  final _focus = FocusNode();
  final _discount = TextEditingController(text: '0');
  final List<CartLine> _cart = [];
  List<Map<String, Object?>> _suggestions = [];
  String _method = 'cash';
  Map<String, Object?>? _customer;

  @override
  void dispose() {
    _search.dispose();
    _focus.dispose();
    _discount.dispose();
    super.dispose();
  }

  double get _subtotal => _cart.fold(0, (s, l) => s + l.total);
  double get _discountValue => double.tryParse(_discount.text.trim()) ?? 0;
  double get _total => (_subtotal - _discountValue).clamp(0, double.infinity).toDouble();

  void _add(Map<String, Object?> product) {
    final id = product['id'] as int;
    final idx = _cart.indexWhere((l) => l.productId == id);
    setState(() {
      if (idx >= 0) {
        _cart[idx].qty += 1;
      } else {
        _cart.add(CartLine(product, 1));
      }
      _suggestions = [];
    });
    _search.clear();
    _focus.requestFocus();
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

  Future<void> _onSubmit(String text) async {
    final code = text.trim();
    if (code.isEmpty) return;
    final exact = await Db.byBarcode(code);
    if (exact != null) {
      _add(exact);
      return;
    }
    final rows = await Db.products(query: code, limit: 1);
    if (rows.isNotEmpty) {
      _add(rows.first);
    } else {
      _snack('الصنف غير موجود');
      _focus.requestFocus();
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _checkout() async {
    if (_cart.isEmpty) return;
    if (_method == 'credit' && _customer == null) {
      final c = await pickCustomer(context);
      if (c == null) {
        _snack('اختر الزبون للبيع الآجل');
        return;
      }
      setState(() => _customer = c);
    }
    final id = await Db.saveSale(List.of(_cart), _discountValue, _method,
        customerId: _method == 'credit' ? _customer!['id'] as int : null);
    if (!mounted) return;
    setState(() {
      _cart.clear();
      _discount.text = '0';
      _method = 'cash';
      _customer = null;
    });
    _snack('تم حفظ الفاتورة رقم $id');
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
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
                  focusNode: _focus,
                  autofocus: true,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.qr_code_scanner),
                    labelText: 'امسح الباركود أو اكتب اسم الصنف ثم Enter',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: _onChanged,
                  onSubmitted: _onSubmit,
                ),
                if (_suggestions.isNotEmpty)
                  Card(
                    child: Column(
                      children: [
                        for (final p in _suggestions)
                          ListTile(
                            dense: true,
                            title: Text(p['name'] as String),
                            subtitle: Text('المخزون: ${qtyText(p['stock'] as num)} ${p['unit']}'),
                            trailing: Text(money(p['price'] as num)),
                            onTap: () => _add(p),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                Expanded(
                  child: Card(
                    child: _cart.isEmpty
                        ? const Center(child: Text('الفاتورة فارغة'))
                        : ListView.separated(
                            itemCount: _cart.length,
                            separatorBuilder: (_, __) => const Divider(height: 1),
                            itemBuilder: (context, i) {
                              final l = _cart[i];
                              return ListTile(
                                title: Text(l.name),
                                subtitle: Text(money(l.price)),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.remove_circle_outline),
                                      onPressed: () => setState(() {
                                        if (l.qty > 1) {
                                          l.qty -= 1;
                                        } else {
                                          _cart.removeAt(i);
                                        }
                                      }),
                                    ),
                                    SizedBox(width: 40, child: Center(child: Text(qtyText(l.qty)))),
                                    IconButton(
                                      icon: const Icon(Icons.add_circle_outline),
                                      onPressed: () => setState(() => l.qty += 1),
                                    ),
                                    SizedBox(width: 110, child: Text(money(l.total), textAlign: TextAlign.end)),
                                    IconButton(
                                      icon: Icon(Icons.delete_outline, color: scheme.error),
                                      onPressed: () => setState(() => _cart.removeAt(i)),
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
                    _row('المجموع', money(_subtotal)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _discount,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'خصم', border: OutlineInputBorder()),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'cash', label: Text('نقدي')),
                        ButtonSegment(value: 'credit', label: Text('آجل')),
                      ],
                      selected: {_method},
                      onSelectionChanged: (s) => setState(() => _method = s.first),
                    ),
                    if (_method == 'credit') ...[
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final c = await pickCustomer(context);
                          if (c != null) setState(() => _customer = c);
                        },
                        icon: const Icon(Icons.person),
                        label: Text(_customer == null ? 'اختر الزبون' : _customer!['name'] as String),
                      ),
                    ],
                    const Divider(height: 28),
                    Text('الإجمالي', style: Theme.of(context).textTheme.labelLarge),
                    Text(money(_total),
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(fontWeight: FontWeight.bold, color: scheme.primary)),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _cart.isEmpty ? null : _checkout,
                      icon: const Icon(Icons.check),
                      label: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text('إتمام البيع'),
                      ),
                    ),
                    TextButton(
                      onPressed: _cart.isEmpty ? null : () => setState(() => _cart.clear()),
                      child: const Text('إلغاء الفاتورة'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [Text(label), Text(value)],
      );
}
