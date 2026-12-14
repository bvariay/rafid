import 'package:flutter/material.dart';

import '../db.dart';
import '../fmt.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  final _query = TextEditingController();
  List<Map<String, Object?>> _rows = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final rows = await Db.products(query: _query.text);
    if (!mounted) return;
    setState(() => _rows = rows);
  }

  Future<void> _edit([Map<String, Object?>? product]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ProductDialog(product: product),
    );
    if (saved == true) _load();
  }

  Future<void> _delete(Map<String, Object?> product) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الصنف؟'),
        content: Text(product['name'] as String),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف')),
        ],
      ),
    );
    if (ok == true) {
      await Db.deleteProduct(product['id'] as int);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _query,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    labelText: 'بحث بالاسم أو الباركود',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (_) => _load(),
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                onPressed: () => _edit(),
                icon: const Icon(Icons.add),
                label: const Text('صنف جديد'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Card(
              child: _rows.isEmpty
                  ? const Center(child: Text('لا توجد أصناف'))
                  : ListView.separated(
                      itemCount: _rows.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, i) {
                        final p = _rows[i];
                        final low = (p['stock'] as num) <= (p['min_stock'] as num);
                        return ListTile(
                          title: Text(p['name'] as String),
                          subtitle: Text(
                              'باركود: ${p['barcode'] ?? '-'}   |   المخزون: ${qtyText(p['stock'] as num)} ${p['unit']}'),
                          leading: low
                              ? Icon(Icons.warning_amber, color: Theme.of(context).colorScheme.error)
                              : const Icon(Icons.inventory_2_outlined),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(money(p['price'] as num)),
                              IconButton(icon: const Icon(Icons.edit), onPressed: () => _edit(p)),
                              IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(p)),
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

class _ProductDialog extends StatefulWidget {
  final Map<String, Object?>? product;
  const _ProductDialog({this.product});

  @override
  State<_ProductDialog> createState() => _ProductDialogState();
}

class _ProductDialogState extends State<_ProductDialog> {
  late final TextEditingController _name;
  late final TextEditingController _barcode;
  late final TextEditingController _price;
  late final TextEditingController _cost;
  late final TextEditingController _stock;
  late final TextEditingController _min;
  late final TextEditingController _unit;
  String? _error;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    String s(String k, String d) => p == null ? d : '${p[k] ?? d}';
    _name = TextEditingController(text: s('name', ''));
    _barcode = TextEditingController(text: s('barcode', ''));
    _price = TextEditingController(text: s('price', ''));
    _cost = TextEditingController(text: s('cost', '0'));
    _stock = TextEditingController(text: s('stock', '0'));
    _min = TextEditingController(text: s('min_stock', '0'));
    _unit = TextEditingController(text: s('unit', 'قطعة'));
  }

  @override
  void dispose() {
    for (final c in [_name, _barcode, _price, _cost, _stock, _min, _unit]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final price = double.tryParse(_price.text.trim());
    if (name.isEmpty || price == null) {
      setState(() => _error = 'الاسم والسعر مطلوبان');
      return;
    }
    final barcode = _barcode.text.trim();
    final id = widget.product?['id'] as int?;
    if (barcode.isNotEmpty) {
      final other = await Db.byBarcode(barcode);
      if (other != null && other['id'] != id) {
        setState(() => _error = 'هذا الباركود مستخدم لصنف آخر');
        return;
      }
    }
    await Db.saveProduct({
      'barcode': barcode.isEmpty ? null : barcode,
      'name': name,
      'price': price,
      'cost': double.tryParse(_cost.text.trim()) ?? 0,
      'stock': double.tryParse(_stock.text.trim()) ?? 0,
      'min_stock': double.tryParse(_min.text.trim()) ?? 0,
      'unit': _unit.text.trim().isEmpty ? 'قطعة' : _unit.text.trim(),
    }, id: id);
    if (mounted) Navigator.pop(context, true);
  }

  Widget _field(TextEditingController c, String label, {bool number = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          keyboardType: number ? TextInputType.number : TextInputType.text,
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.product == null ? 'صنف جديد' : 'تعديل الصنف'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _field(_name, 'اسم الصنف'),
              _field(_barcode, 'الباركود (اختياري)'),
              _field(_price, 'سعر البيع', number: true),
              _field(_cost, 'سعر التكلفة', number: true),
              _field(_stock, 'الكمية في المخزون', number: true),
              _field(_min, 'حد التنبيه', number: true),
              _field(_unit, 'الوحدة'),
              if (_error != null)
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
        FilledButton(onPressed: _save, child: const Text('حفظ')),
      ],
    );
  }
}
