import 'dart:io';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../widgets.dart';
import 'customers_screen.dart';
import 'suppliers_screen.dart';
import 'products_screen.dart';
import 'reports_screen.dart';
import 'sales_screen.dart';
import 'settings_screen.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      const SalesScreen(),
      const ProductsScreen(),
      const CustomersScreen(),
      const SuppliersScreen(),
      ReportsScreen(key: ValueKey('reports$_index')),
      const SettingsScreen(),
    ];
    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            labelType: NavigationRailLabelType.all,
            leading: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: _Brand(),
            ),
            destinations: const [
              NavigationRailDestination(icon: Icon(Icons.point_of_sale), label: Text('البيع')),
              NavigationRailDestination(icon: Icon(Icons.inventory_2), label: Text('الأصناف')),
              NavigationRailDestination(icon: Icon(Icons.people), label: Text('الزبائن')),
              NavigationRailDestination(icon: Icon(Icons.local_shipping), label: Text('الموردون')),
              NavigationRailDestination(icon: Icon(Icons.bar_chart), label: Text('التقارير')),
              NavigationRailDestination(icon: Icon(Icons.settings), label: Text('الإعدادات')),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: pages[_index]),
        ],
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: AppState.logoPath,
      builder: (context, logo, _) => ValueListenableBuilder<String>(
        valueListenable: AppState.storeName,
        builder: (context, name, _) {
          final hasLogo = logo.isNotEmpty && File(logo).existsSync();
          return SizedBox(
            width: 96,
            child: Column(
              children: [
                if (hasLogo)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(File(logo), width: 56, height: 56, fit: BoxFit.cover),
                  )
                else
                  const RafidMark(size: 56),
                const SizedBox(height: 6),
                Text(name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium),
              ],
            ),
          );
        },
      ),
    );
  }
}
