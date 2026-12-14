import 'package:flutter/material.dart';

import '../db.dart';
import '../fmt.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  DayStats? _stats;
  double _custDebt = 0;
  double _suppDebt = 0;
  List<Map<String, Object?>> _low = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final stats = await Db.todayStats();
    final low = await Db.lowStock();
    final cd = await Db.totalCustomerDebt();
    final sd = await Db.totalSupplierDebt();
    if (!mounted) return;
    setState(() {
      _stats = stats;
      _low = low;
      _custDebt = cd;
      _suppDebt = sd;
    });
  }

  Widget _tile(String title, String value, IconData icon) => Expanded(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Icon(icon, size: 36, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title),
                    Text(value, style: Theme.of(context).textTheme.titleLarge),
                  ],
                ),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = _stats;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: s == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('تقرير اليوم', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _tile('عدد الفواتير', '${s.count}', Icons.receipt_long),
                    _tile('إجمالي المبيعات', money(s.total), Icons.payments),
                    _tile('الربح التقديري', money(s.profit), Icons.trending_up),
                  ],
                ),
                Row(
                  children: [
                    _tile('ديون الزبائن', money(_custDebt), Icons.account_balance_wallet),
                    _tile('مستحقات الموردين', money(_suppDebt), Icons.request_quote),
                    const Expanded(child: SizedBox()),
                  ],
                ),
                const SizedBox(height: 16),
                Text('أصناف وصلت حد التنبيه', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Expanded(
                  child: Card(
                    child: _low.isEmpty
                        ? const Center(child: Text('لا توجد أصناف ناقصة'))
                        : ListView(
                            children: [
                              for (final p in _low)
                                ListTile(
                                  leading: Icon(Icons.warning_amber, color: Theme.of(context).colorScheme.error),
                                  title: Text(p['name'] as String),
                                  trailing: Text('${qtyText(p['stock'] as num)} ${p['unit']}'),
                                ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
    );
  }
}
