import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class CartLine {
  final Map<String, Object?> product;
  double qty;
  CartLine(this.product, this.qty);

  int get productId => product['id'] as int;
  String get name => product['name'] as String;
  double get price => (product['price'] as num).toDouble();
  double get cost => (product['cost'] as num).toDouble();
  double get total => price * qty;
}

class DayStats {
  final int count;
  final double total;
  final double profit;
  const DayStats(this.count, this.total, this.profit);
}

class Db {
  static Database? _db;

  static Future<Database> get instance async {
    final existing = _db;
    if (existing != null) return existing;
    sqfliteFfiInit();
    final dir = await getApplicationSupportDirectory();
    final path = p.join(dir.path, 'saed_pos.db');
    final db = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(version: 1, onCreate: _create),
    );
    _db = db;
    return db;
  }

  static Future<void> _create(Database db, int version) async {
    await db.execute('CREATE TABLE settings(key TEXT PRIMARY KEY, value TEXT)');
    await db.execute("""
      CREATE TABLE products(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        barcode TEXT,
        name TEXT NOT NULL,
        price REAL NOT NULL,
        cost REAL NOT NULL DEFAULT 0,
        stock REAL NOT NULL DEFAULT 0,
        unit TEXT NOT NULL DEFAULT 'قطعة',
        min_stock REAL NOT NULL DEFAULT 0
      )""");
    await db.execute("""
      CREATE TABLE sales(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        created_at TEXT NOT NULL,
        total REAL NOT NULL,
        discount REAL NOT NULL DEFAULT 0,
        method TEXT NOT NULL DEFAULT 'cash'
      )""");
    await db.execute("""
      CREATE TABLE sale_items(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sale_id INTEGER NOT NULL,
        product_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        qty REAL NOT NULL,
        price REAL NOT NULL,
        cost REAL NOT NULL
      )""");
  }

  // ---- settings ---------------------------------------------------------------
  static Future<String> getSetting(String key, String fallback) async {
    final db = await instance;
    final rows = await db.query('settings', where: 'key = ?', whereArgs: [key]);
    if (rows.isEmpty) return fallback;
    return (rows.first['value'] as String?) ?? fallback;
  }

  static Future<void> setSetting(String key, String value) async {
    final db = await instance;
    await db.insert('settings', {'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ---- products ---------------------------------------------------------------
  static Future<List<Map<String, Object?>>> products({String query = '', int? limit}) async {
    final db = await instance;
    if (query.trim().isEmpty) {
      return db.query('products', orderBy: 'name', limit: limit);
    }
    final q = '%${query.trim()}%';
    return db.query('products',
        where: 'name LIKE ? OR barcode LIKE ?',
        whereArgs: [q, q],
        orderBy: 'name',
        limit: limit);
  }

  static Future<Map<String, Object?>?> byBarcode(String barcode) async {
    final db = await instance;
    final rows = await db.query('products', where: 'barcode = ?', whereArgs: [barcode.trim()], limit: 1);
    return rows.isEmpty ? null : rows.first;
  }

  static Future<void> saveProduct(Map<String, Object?> values, {int? id}) async {
    final db = await instance;
    if (id == null) {
      await db.insert('products', values);
    } else {
      await db.update('products', values, where: 'id = ?', whereArgs: [id]);
    }
  }

  static Future<void> deleteProduct(int id) async {
    final db = await instance;
    await db.delete('products', where: 'id = ?', whereArgs: [id]);
  }

  static Future<List<Map<String, Object?>>> lowStock() async {
    final db = await instance;
    return db.rawQuery('SELECT * FROM products WHERE stock <= min_stock ORDER BY stock');
  }

  // ---- sales ------------------------------------------------------------------
  static Future<int> saveSale(List<CartLine> lines, double discount, String method) async {
    final db = await instance;
    final subtotal = lines.fold<double>(0, (s, l) => s + l.total);
    final total = (subtotal - discount).clamp(0, double.infinity).toDouble();
    return db.transaction<int>((txn) async {
      final saleId = await txn.insert('sales', {
        'created_at': DateTime.now().toIso8601String(),
        'total': total,
        'discount': discount,
        'method': method,
      });
      for (final l in lines) {
        await txn.insert('sale_items', {
          'sale_id': saleId,
          'product_id': l.productId,
          'name': l.name,
          'qty': l.qty,
          'price': l.price,
          'cost': l.cost,
        });
        await txn.rawUpdate(
            'UPDATE products SET stock = stock - ? WHERE id = ?', [l.qty, l.productId]);
      }
      return saleId;
    });
  }

  static Future<DayStats> todayStats() async {
    final db = await instance;
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day).toIso8601String();
    final sales = await db.rawQuery(
        'SELECT COUNT(*) AS c, COALESCE(SUM(total),0) AS t FROM sales WHERE created_at >= ?', [start]);
    final profit = await db.rawQuery(
        """SELECT COALESCE(SUM((i.price - i.cost) * i.qty),0) AS p
           FROM sale_items i JOIN sales s ON s.id = i.sale_id
           WHERE s.created_at >= ?""",
        [start]);
    final discounts = await db.rawQuery(
        'SELECT COALESCE(SUM(discount),0) AS d FROM sales WHERE created_at >= ?', [start]);
    final c = (sales.first['c'] as num).toInt();
    final t = (sales.first['t'] as num).toDouble();
    final pr = (profit.first['p'] as num).toDouble() - (discounts.first['d'] as num).toDouble();
    return DayStats(c, t, pr);
  }
}
