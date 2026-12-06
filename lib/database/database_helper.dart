
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import '../models/customer_model.dart';

class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();

  Future<Database>? _databaseFuture;

  Future<Database> get database async {
    if (_databaseFuture != null) {
      return _databaseFuture!;
    }

    final future = _initDatabase();
    _databaseFuture = future;

    try {
      return await future;
    } catch (_) {
      _databaseFuture = null;
      rethrow;
    }
  }

  Future<Database> _initDatabase() async {
    // Web
    if (kIsWeb) {
      databaseFactory = databaseFactoryFfiWeb;
    }
    // Windows and Linux
    else if (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final String dbPath;

    if (kIsWeb) {
      dbPath = 'sera_database.db';
    } else {
      final directory = await getDatabasesPath();
      dbPath = join(directory, 'sera_database.db');
    }

    return openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE customers (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            chassisNumber TEXT NOT NULL UNIQUE,
            engineNumber TEXT NOT NULL,
            name TEXT NOT NULL,
            phone TEXT NOT NULL,
            address TEXT NOT NULL,
            isDelivered INTEGER NOT NULL DEFAULT 0,
            deliveryDate TEXT,
            createdAt TEXT NOT NULL
          )
        ''');
      },
    );
  }

  // إضافة عميل
  Future<int> insertCustomer(Customer customer) async {
    final db = await database;

    return db.insert(
      'customers',
      customer.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  // جلب كل العملاء
  Future<List<Customer>> getCustomers() async {
    final db = await database;

    final result = await db.query(
      'customers',
      orderBy: 'id DESC',
    );

    return result.map((e) => Customer.fromMap(e)).toList();
  }

  // تغيير حالة التسليم
  Future<void> updateDeliveryStatus(
    int id,
    bool delivered,
  ) async {
    final db = await database;

    await db.update(
      'customers',
      {
        'isDelivered': delivered ? 1 : 0,
        'deliveryDate': delivered
            ? DateTime.now().toIso8601String()
            : null,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // حذف سجل
  Future<void> deleteCustomer(int id) async {
    final db = await database;

    await db.delete(
      'customers',
      where: 'id = ?',
      whereArgs: [id],
    );
  }


Future<Map<String, Object?>> getDashboardStats() async {
  final db = await database;

  final total = Sqflite.firstIntValue(
    await db.rawQuery('SELECT COUNT(*) FROM customers'),
  ) ?? 0;

  final delivered = Sqflite.firstIntValue(
    await db.rawQuery(
      'SELECT COUNT(*) FROM customers WHERE isDelivered = 1',
    ),
  ) ?? 0;

  final pending = total - delivered;

  return {
    'bikeCount': total,
    'sheetCount': delivered,
    'pendingCount': pending,
    'lastTrader': 'لا يوجد',
  };
}


// استيراد مجموعة عملاء من Excel إلى قاعدة البيانات
Future<Map<String, int>> importCustomers(
  List<Customer> customers,
) async {
  final db = await database;

  int imported = 0;
  int skipped = 0;

  await db.transaction((txn) async {
    for (final customer in customers) {
      final result = await txn.insert(
        'customers',
        customer.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );

      if (result > 0) {
        imported++;
      } else {
        skipped++;
      }
    }
  });

  return {
    'imported': imported,
    'skipped': skipped,
  };
}


Future<List<Customer>> getCustomersPaginated({
  required int limit,
  required int offset,
  String search = '',
  String filter = 'all',
}) async {
  final db = await database;

  final conditions = <String>[];
  final args = <dynamic>[];

  final trimmedSearch = search.trim();

  if (trimmedSearch.isNotEmpty) {
    conditions.add('''
      (
        name LIKE ?
        OR chassisNumber LIKE ?
        OR engineNumber LIKE ?
        OR phone LIKE ?
      )
    ''');

    final query = '%$trimmedSearch%';

    args.addAll([
      query,
      query,
      query,
      query,
    ]);
  }

  if (filter == 'delivered') {
    conditions.add('isDelivered = ?');
    args.add(1);
  } else if (filter == 'pending') {
    conditions.add('isDelivered = ?');
    args.add(0);
  }

  final result = await db.query(
    'customers',
    columns: [
      'id',
      'chassisNumber',
      'engineNumber',
      'name',
      'phone',
      'address',
      'createdAt',
      'isDelivered',
      'deliveryDate',
    ],
    where: conditions.isEmpty
        ? null
        : conditions.join(' AND '),
    whereArgs: args,
    orderBy: 'id DESC',
    limit: limit,
    offset: offset,
  );

  return result.map(Customer.fromMap).toList();
}

// تعديل بيانات عميل موجود
Future<int> updateCustomer(Customer customer) async {
  final db = await database;

  if (customer.id == null) {
    throw ArgumentError('Customer ID is required for update');
  }

  return await db.update(
    'customers',
    {
      'chassisNumber': customer.chassisNumber,
      'engineNumber': customer.engineNumber,
      'name': customer.name,
      'phone': customer.phone,
      'address': customer.address,
    },
    where: 'id = ?',
    whereArgs: [customer.id],
    conflictAlgorithm: ConflictAlgorithm.abort,
  );
}

// حذف جميع العملاء
Future<int> deleteAllCustomers() async {
  final db = await database;

  return await db.delete('customers');
}

// جلب جميع العملاء بدون Pagination
Future<List<Customer>> getAllCustomersForExport() async {
  final db = await database;

  final result = await db.query(
    'customers',
    orderBy: 'id DESC',
  );

  return result.map((e) => Customer.fromMap(e)).toList();
}
  // إغلاق قاعدة البيانات عند الحاجة
  Future<void> close() async {
    final future = _databaseFuture;
    if (future == null) return;

    final db = await future;
    await db.close();

    _databaseFuture = null;
  }
}
