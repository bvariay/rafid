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

class PurchaseLine {
  final Map<String, Object?> product;
  double qty;
  double cost;
  PurchaseLine(this.product, this.qty, this.cost);

  int get productId => product['id'] as int;
  String get name => product['name'] as String;
  double get total => qty * cost;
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
      options: OpenDatabaseOptions(version: 2, onCreate: _create, onUpgrade: _upgrade),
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
        method TEXT NOT NULL DEFAULT 'cash',
        customer_id INTEGER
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
    await _createPhase2(db);
  }

  static Future<void> _upgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE sales ADD COLUMN customer_id INTEGER');
      await _createPhase2(db);
    }
  }

  static Future<void> _createPhase2(Database db) async {
    await db.execute("""
      CREATE TABLE customers(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT,
        created_at TEXT NOT NULL
      )""");
    await db.execute("""
      CREATE TABLE customer_payments(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id INTEGER NOT NULL,
        amount REAL NOT NULL,
        note TEXT,
        created_at TEXT NOT NULL
      )""");
    await db.execute("""
      CREATE TABLE suppliers(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT,
        created_at TEXT NOT NULL
      )""");
    await db.execute("""
      CREATE TABLE purchases(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        supplier_id INTEGER,
        created_at TEXT NOT NULL,
        total REAL NOT NULL,
        paid REAL NOT NULL
      )""");
    await db.execute("""
      CREATE TABLE purchase_items(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        purchase_id INTEGER NOT NULL,
        product_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        qty REAL NOT NULL,
        cost REAL NOT NULL
      )""");
    await db.execute("""
      CREATE TABLE supplier_payments(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        supplier_id INTEGER NOT NULL,
        amount REAL NOT NULL,
        note TEXT,
        created_at TEXT NOT NULL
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
  static Future<int> saveSale(List<CartLine> lines, double discount, String method,
      {int? customerId}) async {
    final db = await instance;
    final subtotal = lines.fold<double>(0, (s, l) => s + l.total);
    final total = (subtotal - discount).clamp(0, double.infinity).toDouble();
    return db.transaction<int>((txn) async {
      final saleId = await txn.insert('sales', {
        'created_at': DateTime.now().toIso8601String(),
        'total': total,
        'discount': discount,
        'method': method,
        'customer_id': customerId,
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
  // ---- customers --------------------------------------------------------------
  static Future<List<Map<String, Object?>>> customers({String query = ''}) async {
    final db = await instance;
    final q = '%${query.trim()}%';
    return db.rawQuery("""
      SELECT c.*,
        COALESCE((SELECT SUM(total) FROM sales WHERE customer_id = c.id AND method = 'credit'), 0)
        - COALESCE((SELECT SUM(amount) FROM customer_payments WHERE customer_id = c.id), 0) AS balance
      FROM customers c
      WHERE c.name LIKE ? OR COALESCE(c.phone, '') LIKE ?
      ORDER BY c.name""", [q, q]);
  }

  static Future<void> saveCustomer(String name, String phone, {int? id}) async {
    final db = await instance;
    final values = {'name': name, 'phone': phone.isEmpty ? null : phone};
    if (id == null) {
      await db.insert('customers', {...values, 'created_at': DateTime.now().toIso8601String()});
    } else {
      await db.update('customers', values, where: 'id = ?', whereArgs: [id]);
    }
  }

  static Future<void> deleteCustomer(int id) async {
    final db = await instance;
    await db.delete('customers', where: 'id = ?', whereArgs: [id]);
  }

  static Future<void> addCustomerPayment(int customerId, double amount, String note) async {
    final db = await instance;
    await db.insert('customer_payments', {
      'customer_id': customerId,
      'amount': amount,
      'note': note.isEmpty ? null : note,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  static Future<List<Map<String, Object?>>> customerStatement(int customerId) async {
    final db = await instance;
    return db.rawQuery("""
      SELECT created_at AS d, 'sale' AS kind, total AS amount, id AS ref
        FROM sales WHERE customer_id = ? AND method = 'credit'
      UNION ALL
      SELECT created_at AS d, 'payment' AS kind, amount AS amount, id AS ref
        FROM customer_payments WHERE customer_id = ?
      ORDER BY d DESC""", [customerId, customerId]);
  }

  // ---- suppliers & purchases --------------------------------------------------
  static Future<List<Map<String, Object?>>> suppliers({String query = ''}) async {
    final db = await instance;
    final q = '%${query.trim()}%';
    return db.rawQuery("""
      SELECT s.*,
        COALESCE((SELECT SUM(total - paid) FROM purchases WHERE supplier_id = s.id), 0)
        - COALESCE((SELECT SUM(amount) FROM supplier_payments WHERE supplier_id = s.id), 0) AS balance
      FROM suppliers s
      WHERE s.name LIKE ? OR COALESCE(s.phone, '') LIKE ?
      ORDER BY s.name""", [q, q]);
  }

  static Future<void> saveSupplier(String name, String phone, {int? id}) async {
    final db = await instance;
    final values = {'name': name, 'phone': phone.isEmpty ? null : phone};
    if (id == null) {
      await db.insert('suppliers', {...values, 'created_at': DateTime.now().toIso8601String()});
    } else {
      await db.update('suppliers', values, where: 'id = ?', whereArgs: [id]);
    }
  }

  static Future<void> deleteSupplier(int id) async {
    final db = await instance;
    await db.delete('suppliers', where: 'id = ?', whereArgs: [id]);
  }

  static Future<void> addSupplierPayment(int supplierId, double amount, String note) async {
    final db = await instance;
    await db.insert('supplier_payments', {
      'supplier_id': supplierId,
      'amount': amount,
      'note': note.isEmpty ? null : note,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  static Future<List<Map<String, Object?>>> supplierStatement(int supplierId) async {
    final db = await instance;
    return db.rawQuery("""
      SELECT created_at AS d, 'purchase' AS kind, total AS amount, id AS ref
        FROM purchases WHERE supplier_id = ?
      UNION ALL
      SELECT created_at AS d, 'paid_now' AS kind, paid AS amount, id AS ref
        FROM purchases WHERE supplier_id = ? AND paid > 0
      UNION ALL
      SELECT created_at AS d, 'payment' AS kind, amount AS amount, id AS ref
        FROM supplier_payments WHERE supplier_id = ?
      ORDER BY d DESC""", [supplierId, supplierId, supplierId]);
  }

  static Future<int> savePurchase(int? supplierId, List<PurchaseLine> lines, double paid) async {
    final db = await instance;
    final total = lines.fold<double>(0, (s, l) => s + l.total);
    return db.transaction<int>((txn) async {
      final id = await txn.insert('purchases', {
        'supplier_id': supplierId,
        'created_at': DateTime.now().toIso8601String(),
        'total': total,
        'paid': paid,
      });
      for (final l in lines) {
        await txn.insert('purchase_items', {
          'purchase_id': id,
          'product_id': l.productId,
          'name': l.name,
          'qty': l.qty,
          'cost': l.cost,
        });
        await txn.rawUpdate(
            'UPDATE products SET stock = stock + ?, cost = ? WHERE id = ?', [l.qty, l.cost, l.productId]);
      }
      return id;
    });
  }

  // ---- totals for the dashboard ----------------------------------------------
  static Future<double> totalCustomerDebt() async {
    final db = await instance;
    final r = await db.rawQuery("""
      SELECT COALESCE((SELECT SUM(total) FROM sales WHERE method = 'credit' AND customer_id IS NOT NULL), 0)
           - COALESCE((SELECT SUM(amount) FROM customer_payments), 0) AS v""");
    return (r.first['v'] as num).toDouble();
  }

  static Future<double> totalSupplierDebt() async {
    final db = await instance;
    final r = await db.rawQuery("""
      SELECT COALESCE((SELECT SUM(total - paid) FROM purchases WHERE supplier_id IS NOT NULL), 0)
           - COALESCE((SELECT SUM(amount) FROM supplier_payments), 0) AS v""");
    return (r.first['v'] as num).toDouble();
  }
}
