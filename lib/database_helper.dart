import 'package:jud_e15/models/receipt_with_court_model.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

import 'models/court_model.dart';
import 'models/fee_item_model.dart';
import 'models/receipt_model.dart';
import 'models/receipt_detail_model.dart';
import 'models/report_67_model.dart';
import 'models/report_67_detail_model.dart';
import 'models/report_67_fee_detail_model.dart';
import 'models/court_summary_model.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('receipts.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(path, version: 12, onCreate: _createDB, onUpgrade: _upgradeDB);
  }

  Future _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // إضافة عمود default_value لجدول fee_items
      await db.execute('ALTER TABLE fee_items ADD COLUMN default_value REAL');
    }
    if (oldVersion < 3) {
      // إضافة عمود is_cancelled لجدول receipts
      await db.execute('ALTER TABLE receipts ADD COLUMN is_cancelled INTEGER DEFAULT 0');
    }
    if (oldVersion < 4) {
      // إضافة عمود order لجدول fee_items
      await db.execute('ALTER TABLE fee_items ADD COLUMN item_order INTEGER DEFAULT 0');
    }
    if (oldVersion < 5) {
      // إضافة عمود is_approved لجدول receipts
      await db.execute('ALTER TABLE receipts ADD COLUMN is_approved INTEGER DEFAULT 0');
    }
    if (oldVersion < 6) {
      // إضافة جدول تقارير 67
      await db.execute('''
        CREATE TABLE reports_67(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          report_number INTEGER NOT NULL UNIQUE,
          court_id INTEGER NOT NULL,
          created_at TEXT NOT NULL,
          total_amount REAL NOT NULL,
          receipt_count INTEGER NOT NULL,
          FOREIGN KEY (court_id) REFERENCES courts (id) ON DELETE RESTRICT
        )
      ''');
    }
           if (oldVersion < 7) {
             // إضافة جدول تفاصيل تقارير 67
             await db.execute('''
               CREATE TABLE report_67_details(
                 id INTEGER PRIMARY KEY AUTOINCREMENT,
                 report_67_id INTEGER NOT NULL,
                 receipt_id INTEGER NOT NULL,
                 receipt_number INTEGER NOT NULL,
                 received_from TEXT NOT NULL,
                 notes TEXT,
                 created_at TEXT NOT NULL,
                 is_cancelled INTEGER DEFAULT 0,
                 total_amount REAL NOT NULL,
                 FOREIGN KEY (report_67_id) REFERENCES reports_67 (id) ON DELETE CASCADE,
                 FOREIGN KEY (receipt_id) REFERENCES receipts (id) ON DELETE CASCADE
               )
             ''');
             
             // إضافة جدول تفاصيل بنود الرسوم لتقارير 67
             await db.execute('''
               CREATE TABLE report_67_fee_details(
                 id INTEGER PRIMARY KEY AUTOINCREMENT,
                 report_67_id INTEGER NOT NULL,
                 receipt_id INTEGER NOT NULL,
                 fee_item_name TEXT NOT NULL,
                 amount REAL NOT NULL,
                 FOREIGN KEY (report_67_id) REFERENCES reports_67 (id) ON DELETE CASCADE,
                 FOREIGN KEY (receipt_id) REFERENCES receipts (id) ON DELETE CASCADE
               )
             ''');
           }
           if (oldVersion < 8) {
             // إضافة جدول لحفظ المبالغ الأصلية للإيصالات الملغية
             await db.execute('''
               CREATE TABLE receipt_original_amounts(
                 id INTEGER PRIMARY KEY AUTOINCREMENT,
                 receipt_id INTEGER NOT NULL,
                 fee_item_name TEXT NOT NULL,
                 original_amount REAL NOT NULL,
                 FOREIGN KEY (receipt_id) REFERENCES receipts (id) ON DELETE CASCADE
               )
             ''');
           }
          if (oldVersion < 9) {
            // إضافة فهارس لتحسين الأداء
            await db.execute('CREATE INDEX IF NOT EXISTS idx_receipts_court_id ON receipts(court_id)');
            await db.execute('CREATE INDEX IF NOT EXISTS idx_receipts_is_approved ON receipts(is_approved)');
            await db.execute('CREATE INDEX IF NOT EXISTS idx_receipts_is_cancelled ON receipts(is_cancelled)');
            await db.execute('CREATE INDEX IF NOT EXISTS idx_receipts_receipt_number ON receipts(receipt_number)');
            await db.execute('CREATE INDEX IF NOT EXISTS idx_receipt_details_receipt_id ON receipt_details(receipt_id)');
            await db.execute('CREATE INDEX IF NOT EXISTS idx_fee_items_court_id ON fee_items(court_id)');
            await db.execute('CREATE INDEX IF NOT EXISTS idx_receipt_original_amounts_receipt_id ON receipt_original_amounts(receipt_id)');
          }
          if (oldVersion < 10) {
            // إضافة جدول التقرير الكلي
            await db.execute('''
              CREATE TABLE court_summary (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                court_id INTEGER NOT NULL,
                court_name TEXT NOT NULL,
                revenue_name TEXT NOT NULL,
                revenue_type TEXT NOT NULL,
                single_fee_item_id INTEGER,
                multiple_fee_item_ids TEXT,
                multiple_fee_item_names TEXT,
                created_at TEXT NOT NULL,
                FOREIGN KEY (court_id) REFERENCES courts (id) ON DELETE CASCADE
              )
            ''');
            await db.execute('CREATE INDEX IF NOT EXISTS idx_court_summary_court_id ON court_summary(court_id)');
          }
          if (oldVersion < 11) {
            // إضافة عمود الترتيب للتقرير الكلي
            await db.execute('ALTER TABLE court_summary ADD COLUMN display_order INTEGER DEFAULT 0');
            await db.execute('CREATE INDEX IF NOT EXISTS idx_court_summary_order ON court_summary(court_id, display_order)');
          }
          if (oldVersion < 12) {
            // إضافة جدول إعدادات الاعتماد
            await db.execute('''
              CREATE TABLE approval_settings (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                approver_name TEXT NOT NULL,
                collector_name TEXT NOT NULL,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL
              )
            ''');
            
            // إدراج إعدادات افتراضية
            await db.execute('''
              INSERT INTO approval_settings (approver_name, collector_name, created_at, updated_at)
              VALUES ('', '', ?, ?)
            ''', [DateTime.now().toIso8601String(), DateTime.now().toIso8601String()]);
          }
  }

  Future _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE courts(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE fee_items(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        court_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        is_fixed INTEGER NOT NULL,
        value REAL,
        default_value REAL,
        item_order INTEGER DEFAULT 0,
        FOREIGN KEY (court_id) REFERENCES courts (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE receipts(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        receipt_number INTEGER NOT NULL UNIQUE,
        court_id INTEGER NOT NULL,
        received_from TEXT NOT NULL,
        notes TEXT,
        created_at TEXT NOT NULL,
        is_cancelled INTEGER DEFAULT 0,
        is_approved INTEGER DEFAULT 0,
        FOREIGN KEY (court_id) REFERENCES courts (id) ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE TABLE receipt_details(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        receipt_id INTEGER NOT NULL,
        fee_item_name TEXT NOT NULL,
        amount REAL NOT NULL,
        FOREIGN KEY (receipt_id) REFERENCES receipts (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE reports_67(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        report_number INTEGER NOT NULL UNIQUE,
        court_id INTEGER NOT NULL,
        created_at TEXT NOT NULL,
        total_amount REAL NOT NULL,
        receipt_count INTEGER NOT NULL,
        FOREIGN KEY (court_id) REFERENCES courts (id) ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE TABLE report_67_details(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        report_67_id INTEGER NOT NULL,
        receipt_id INTEGER NOT NULL,
        receipt_number INTEGER NOT NULL,
        received_from TEXT NOT NULL,
        notes TEXT,
        created_at TEXT NOT NULL,
        is_cancelled INTEGER DEFAULT 0,
        total_amount REAL NOT NULL,
        FOREIGN KEY (report_67_id) REFERENCES reports_67 (id) ON DELETE CASCADE,
        FOREIGN KEY (receipt_id) REFERENCES receipts (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE report_67_fee_details(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        report_67_id INTEGER NOT NULL,
        receipt_id INTEGER NOT NULL,
        fee_item_name TEXT NOT NULL,
        amount REAL NOT NULL,
        FOREIGN KEY (report_67_id) REFERENCES reports_67 (id) ON DELETE CASCADE,
        FOREIGN KEY (receipt_id) REFERENCES receipts (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE receipt_original_amounts(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        receipt_id INTEGER NOT NULL,
        fee_item_name TEXT NOT NULL,
        original_amount REAL NOT NULL,
        FOREIGN KEY (receipt_id) REFERENCES receipts (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE court_summary (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        court_id INTEGER NOT NULL,
        court_name TEXT NOT NULL,
        revenue_name TEXT NOT NULL,
        revenue_type TEXT NOT NULL,
        single_fee_item_id INTEGER,
        multiple_fee_item_ids TEXT,
        multiple_fee_item_names TEXT,
        created_at TEXT NOT NULL,
        display_order INTEGER DEFAULT 0,
        FOREIGN KEY (court_id) REFERENCES courts (id) ON DELETE CASCADE
      )
    ''');

    // إضافة فهارس لتحسين الأداء
    await db.execute('CREATE INDEX IF NOT EXISTS idx_receipts_court_id ON receipts(court_id)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_receipts_is_approved ON receipts(is_approved)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_receipts_is_cancelled ON receipts(is_cancelled)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_receipts_receipt_number ON receipts(receipt_number)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_receipt_details_receipt_id ON receipt_details(receipt_id)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_fee_items_court_id ON fee_items(court_id)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_receipt_original_amounts_receipt_id ON receipt_original_amounts(receipt_id)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_court_summary_court_id ON court_summary(court_id)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_court_summary_order ON court_summary(court_id, display_order)');
    
    await db.execute('''
      CREATE TABLE approval_settings (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        approver_name TEXT NOT NULL,
        collector_name TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    
    // إدراج إعدادات افتراضية
    await db.execute('''
      INSERT INTO approval_settings (approver_name, collector_name, created_at, updated_at)
      VALUES ('', '', ?, ?)
    ''', [DateTime.now().toIso8601String(), DateTime.now().toIso8601String()]);
  }

  // Court CRUD methods
  Future<List<Court>> readCourts() async {
    final db = await instance.database;
    final result = await db.query('courts', orderBy: 'name ASC');
    return result.map((json) => Court.fromMap(json)).toList();
  }

  Future<int> createCourt(Court court) async {
    final db = await instance.database;
    return await db.insert('courts', court.toMap());
  }

  Future<List<Court>> readAllCourts() async {
    final db = await instance.database;
    final result = await db.query('courts', orderBy: 'name ASC');
    return result.map((json) => Court.fromMap(json)).toList();
  }

  Future<int> updateCourt(Court court) async {
    final db = await instance.database;
    return db.update('courts', court.toMap(), where: 'id = ?', whereArgs: [court.id]);
  }

  Future<int> deleteCourt(int id) async {
    final db = await instance.database;
    return await db.delete('courts', where: 'id = ?', whereArgs: [id]);
  }

  // FeeItem CRUD methods
  Future<int> createFeeItem(FeeItem feeItem) async {
    final db = await instance.database;
    return await db.insert('fee_items', feeItem.toMap());
  }

  Future<List<FeeItem>> readFeeItemsByCourt(int courtId) async {
    final db = await instance.database;
    final result = await db.query('fee_items', where: 'court_id = ?', whereArgs: [courtId], orderBy: 'item_order ASC, name ASC');
    return result.map((json) => FeeItem.fromMap(json)).toList();
  }

  Future<List<FeeItem>> readFeeItems() async {
    final db = await instance.database;
    final result = await db.query('fee_items', orderBy: 'court_id ASC, item_order ASC, name ASC');
    return result.map((json) => FeeItem.fromMap(json)).toList();
  }

  Future<int> updateFeeItem(FeeItem feeItem) async {
    final db = await instance.database;
    return db.update('fee_items', feeItem.toMap(), where: 'id = ?', whereArgs: [feeItem.id]);
  }

  Future<int> deleteFeeItem(int id) async {
    final db = await instance.database;
    return await db.delete('fee_items', where: 'id = ?', whereArgs: [id]);
  }

  // Receipt CRUD methods
  Future<void> createReceipt(Receipt receipt, List<ReceiptDetail> details) async {
    final db = await instance.database;
    await db.transaction((txn) async {
      final receiptId = await txn.insert('receipts', receipt.toMap(), conflictAlgorithm: ConflictAlgorithm.fail);
      for (final detail in details) {
        final detailMap = detail.toMap();
        detailMap['receipt_id'] = receiptId;
        await txn.insert('receipt_details', detailMap);
      }
    });
  }


  Future<int> getLastReceiptNumber() async {
    final db = await instance.database;
    final result = await db.rawQuery('SELECT MAX(receipt_number) as last_num FROM receipts');
    final lastNum = result.first['last_num'];
    return (lastNum as int?) ?? 0;
  }

  Future<void> cancelReceipt(int receiptId) async {
    final db = await instance.database;
    
    // حفظ المبالغ الأصلية قبل الإلغاء
    final originalDetails = await db.query('receipt_details', where: 'receipt_id = ?', whereArgs: [receiptId]);
    for (var detail in originalDetails) {
      await db.insert('receipt_original_amounts', {
        'receipt_id': receiptId,
        'fee_item_name': detail['fee_item_name'],
        'original_amount': detail['amount'],
      });
    }
    
    // تحديث حالة الإيصال وتغيير حقل "وصل من" إلى "لاغي"
    await db.update(
      'receipts',
      {
        'is_cancelled': 1,
        'received_from': 'لاغي',
      },
      where: 'id = ?',
      whereArgs: [receiptId],
    );
    
    // جعل جميع تفاصيل الإيصال بقيمة صفر
    await db.update(
      'receipt_details',
      {'amount': 0},
      where: 'receipt_id = ?',
      whereArgs: [receiptId],
    );
  }

  Future<void> undoCancelReceipt(int receiptId) async {
    final db = await instance.database;
    
    // إعادة حالة الإيصال إلى طبيعته
    await db.update(
      'receipts',
      {
        'is_cancelled': 0,
        'received_from': 'غير محدد', // يمكن تغيير هذا حسب الحاجة
      },
      where: 'id = ?',
      whereArgs: [receiptId],
    );
    
    // ملاحظة: لا نعيد المبالغ لأنها قد تكون قد تم تعديلها يدوياً
  }

  // دالة للحصول على المبالغ الأصلية للإيصال الملغي
  Future<List<Map<String, dynamic>>> getOriginalAmounts(int receiptId) async {
    final db = await instance.database;
    return await db.query('receipt_original_amounts', where: 'receipt_id = ?', whereArgs: [receiptId]);
  }

  Future<List<ReceiptWithCourt>> readAllReceiptsWithCourt() async {
    final db = await instance.database;
    final result = await db.rawQuery('''
      SELECT 
        r.id, r.receipt_number, r.received_from, r.notes, r.created_at, r.court_id, r.is_cancelled, r.is_approved,
        c.name as court_name,
        COALESCE(SUM(rd.amount), 0) as total_amount
      FROM receipts r
      INNER JOIN courts c ON r.court_id = c.id
      LEFT JOIN receipt_details rd ON r.id = rd.receipt_id
      WHERE r.is_approved = 0
      GROUP BY r.id, r.receipt_number, r.received_from, r.notes, r.created_at, r.court_id, r.is_cancelled, r.is_approved, c.name
      ORDER BY r.receipt_number DESC
    ''');

    return result.map((json) {
      final receipt = Receipt.fromMap(json);
      final courtName = json['court_name'] as String;
      final totalAmount = (json['total_amount'] as num?)?.toDouble() ?? 0.0;
      return ReceiptWithCourt(
        receipt: receipt,
        courtName: courtName,
        totalAmount: totalAmount,
      );
    }).toList();
  }

  Future<int> updateReceipt(Receipt receipt) async {
    final db = await instance.database;
    return await db.update(
      'receipts',
      receipt.toMap(),
      where: 'id = ?',
      whereArgs: [receipt.id],
    );
  }

  Future<void> deleteReceiptDetailsByReceiptId(int receiptId) async {
    final db = await instance.database;
    await db.delete(
      'receipt_details',
      where: 'receipt_id = ?',
      whereArgs: [receiptId],
    );
  }

  Future<List<ReceiptDetail>> readReceiptDetailsByReceiptId(int receiptId) async {
    final db = await instance.database;
    final result = await db.query(
      'receipt_details',
      where: 'receipt_id = ?',
      whereArgs: [receiptId],
    );
    return result.map((json) => ReceiptDetail.fromMap(json)).toList();
  }

  Future<int> createReceiptDetail(ReceiptDetail detail) async {
    final db = await instance.database;
    return await db.insert('receipt_details', detail.toMap());
  }

  Future<void> updateFeeItemOrder(int feeItemId, int newOrder) async {
    final db = await instance.database;
    await db.update(
      'fee_items',
      {'item_order': newOrder},
      where: 'id = ?',
      whereArgs: [feeItemId],
    );
  }

  Future<void> reorderFeeItems(List<int> feeItemIds) async {
    final db = await instance.database;
    for (int i = 0; i < feeItemIds.length; i++) {
      await db.update(
        'fee_items',
        {'item_order': i + 1},
        where: 'id = ?',
        whereArgs: [feeItemIds[i]],
      );
    }
  }

  Future<int> getNextOrderForCourt(int courtId) async {
    final db = await instance.database;
    final result = await db.rawQuery('SELECT MAX(item_order) as max_order FROM fee_items WHERE court_id = ?', [courtId]);
    final maxOrder = result.first['max_order'];
    return (maxOrder as int?) ?? 0;
  }

  // دالة للحصول على إحصائيات بنود الرسوم للإيصالات المحددة فقط
  Future<List<Map<String, dynamic>>> getFeeItemsStatisticsForReceipts(List<int> receiptIds) async {
    final db = await instance.database;
    if (receiptIds.isEmpty) return [];
    
    final placeholders = receiptIds.map((_) => '?').join(',');
    final result = await db.rawQuery('''
      SELECT 
        rd.fee_item_name,
        SUM(rd.amount) as total_amount,
        COUNT(rd.id) as receipt_count
      FROM receipt_details rd
      WHERE rd.receipt_id IN ($placeholders)
      GROUP BY rd.fee_item_name
      ORDER BY rd.fee_item_name ASC
    ''', receiptIds);
    return result;
  }

  // دالة للحصول على إحصائيات بنود الرسوم للإيصالات المحددة مع المبالغ الأصلية للملغية
  Future<List<Map<String, dynamic>>> getFeeItemsStatisticsForReceiptsWithOriginalAmounts(List<ReceiptWithCourt> receipts) async {
    if (receipts.isEmpty) return [];
    
    Map<String, double> feeItemTotals = {};
    Map<String, int> feeItemCounts = {};
    
    for (var receipt in receipts) {
      if (receipt.receipt.isCancelled) {
        // للإيصالات الملغية، نستخدم المبالغ الأصلية
        final originalAmounts = await getOriginalAmounts(receipt.receipt.id!);
        for (var amount in originalAmounts) {
          final feeItemName = amount['fee_item_name'] as String;
          final originalAmount = amount['original_amount'] as double;
          
          feeItemTotals[feeItemName] = (feeItemTotals[feeItemName] ?? 0.0) + originalAmount;
          feeItemCounts[feeItemName] = (feeItemCounts[feeItemName] ?? 0) + 1;
        }
      } else {
        // للإيصالات العادية، نستخدم المبالغ الحالية
        final receiptDetails = await readReceiptDetailsByReceiptId(receipt.receipt.id!);
        for (var detail in receiptDetails) {
          feeItemTotals[detail.feeItemName] = (feeItemTotals[detail.feeItemName] ?? 0.0) + detail.amount;
          feeItemCounts[detail.feeItemName] = (feeItemCounts[detail.feeItemName] ?? 0) + 1;
        }
      }
    }
    
    // تحويل النتائج إلى قائمة
    List<Map<String, dynamic>> result = [];
    feeItemTotals.forEach((feeItemName, totalAmount) {
      result.add({
        'fee_item_name': feeItemName,
        'total_amount': totalAmount,
        'receipt_count': feeItemCounts[feeItemName] ?? 0,
      });
    });
    
    // ترتيب النتائج حسب اسم بند الرسوم
    result.sort((a, b) => (a['fee_item_name'] as String).compareTo(b['fee_item_name'] as String));
    
    return result;
  }

  // دالة للحصول على الإيصالات لمحكمة محددة
  Future<List<ReceiptWithCourt>> readReceiptsWithCourtByCourtId(int courtId) async {
    final db = await instance.database;
    final result = await db.rawQuery('''
      SELECT 
        r.id,
        r.receipt_number,
        r.court_id,
        r.received_from,
        r.notes,
        r.created_at,
        r.is_cancelled,
        r.is_approved,
        c.name as court_name,
        COALESCE(SUM(rd.amount), 0) as total_amount
      FROM receipts r
      JOIN courts c ON r.court_id = c.id
      LEFT JOIN receipt_details rd ON r.id = rd.receipt_id
      WHERE r.court_id = ? AND r.is_approved = 0
      GROUP BY r.id, r.receipt_number, r.court_id, r.received_from, r.notes, r.created_at, r.is_cancelled, r.is_approved, c.name
      ORDER BY r.receipt_number DESC
    ''', [courtId]);
    
    return result.map((json) => ReceiptWithCourt(
      receipt: Receipt.fromMap(json),
      courtName: json['court_name'] as String,
      totalAmount: (json['total_amount'] as num).toDouble(),
    )).toList();
  }

  // دالة لاعتماد الإيصالات (تحويلها إلى تقرير 67)
  Future<void> approveReceipts(List<int> receiptIds) async {
    final db = await instance.database;
    for (int receiptId in receiptIds) {
      await db.update(
        'receipts',
        {'is_approved': 1},
        where: 'id = ?',
        whereArgs: [receiptId],
      );
    }
  }

  // دالة للحصول على الإيصالات المعتمدة
  Future<List<ReceiptWithCourt>> readApprovedReceiptsWithCourt() async {
    final db = await instance.database;
    final result = await db.rawQuery('''
      SELECT 
        r.id,
        r.receipt_number,
        r.court_id,
        r.received_from,
        r.notes,
        r.created_at,
        r.is_cancelled,
        r.is_approved,
        c.name as court_name,
        COALESCE(SUM(rd.amount), 0) as total_amount
      FROM receipts r
      JOIN courts c ON r.court_id = c.id
      LEFT JOIN receipt_details rd ON r.id = rd.receipt_id
      WHERE r.is_approved = 1
      GROUP BY r.id, r.receipt_number, r.court_id, r.received_from, r.notes, r.created_at, r.is_cancelled, r.is_approved, c.name
      ORDER BY r.receipt_number DESC
    ''');
    
    return result.map((json) => ReceiptWithCourt(
      receipt: Receipt.fromMap(json),
      courtName: json['court_name'] as String,
      totalAmount: (json['total_amount'] as num).toDouble(),
    )).toList();
  }

  // دالة لإنشاء تقرير 67 جديد
  Future<int> createReport67(Report67 report) async {
    final db = await instance.database;
    return await db.insert('reports_67', report.toMap());
  }

  // دالة للحصول على جميع تقارير 67
  Future<List<Map<String, dynamic>>> readAllReports67() async {
    final db = await instance.database;
    final result = await db.rawQuery('''
      SELECT 
        r.id,
        r.report_number,
        r.court_id,
        r.created_at,
        r.total_amount,
        r.receipt_count,
        c.name as court_name
      FROM reports_67 r
      JOIN courts c ON r.court_id = c.id
      ORDER BY r.report_number DESC
    ''');
    
    return result;
  }

  // دالة للحصول على الإيصالات المعتمدة لتقرير 67 محدد
  Future<List<ReceiptWithCourt>> readApprovedReceiptsByReport67(int reportId) async {
    final db = await instance.database;
    final result = await db.rawQuery('''
      SELECT 
        r.id,
        r.receipt_number,
        r.court_id,
        r.received_from,
        r.notes,
        r.created_at,
        r.is_cancelled,
        r.is_approved,
        c.name as court_name,
        COALESCE(SUM(rd.amount), 0) as total_amount
      FROM receipts r
      JOIN courts c ON r.court_id = c.id
      LEFT JOIN receipt_details rd ON r.id = rd.receipt_id
      WHERE r.is_approved = 1 AND r.id IN (
        SELECT receipt_id FROM receipt_details WHERE receipt_id IN (
          SELECT id FROM receipts WHERE is_approved = 1
        )
      )
      GROUP BY r.id, r.receipt_number, r.court_id, r.received_from, r.notes, r.created_at, r.is_cancelled, r.is_approved, c.name
      ORDER BY r.receipt_number DESC
    ''');
    
    return result.map((json) => ReceiptWithCourt(
      receipt: Receipt.fromMap(json),
      courtName: json['court_name'] as String,
      totalAmount: (json['total_amount'] as num).toDouble(),
    )).toList();
  }

  // دالة للحصول على رقم التقرير التالي
  Future<int> getNextReport67Number() async {
    final db = await instance.database;
    final result = await db.rawQuery('SELECT MAX(report_number) as max_number FROM reports_67');
    final maxNumber = result.first['max_number'];
    return (maxNumber as int?) ?? 0;
  }

  // دالة لحفظ تفاصيل الإيصال في تقرير 67
  Future<int> createReport67Detail(Report67Detail detail) async {
    final db = await instance.database;
    return await db.insert('report_67_details', detail.toMap());
  }

  // دالة لحفظ تفاصيل بند الرسوم في تقرير 67
  Future<int> createReport67FeeDetail(Report67FeeDetail feeDetail) async {
    final db = await instance.database;
    return await db.insert('report_67_fee_details', feeDetail.toMap());
  }

  // دالة للحصول على تفاصيل تقرير 67
  Future<List<Report67Detail>> readReport67Details(int report67Id) async {
    final db = await instance.database;
    final result = await db.query(
      'report_67_details',
      where: 'report_67_id = ?',
      whereArgs: [report67Id],
      orderBy: 'receipt_number ASC',
    );
    return result.map((json) => Report67Detail.fromMap(json)).toList();
  }

  // دالة للحصول على تفاصيل بنود الرسوم لتقرير 67
  Future<List<Report67FeeDetail>> readReport67FeeDetails(int report67Id) async {
    final db = await instance.database;
    final result = await db.query(
      'report_67_fee_details',
      where: 'report_67_id = ?',
      whereArgs: [report67Id],
      orderBy: 'receipt_id ASC, fee_item_name ASC',
    );
    return result.map((json) => Report67FeeDetail.fromMap(json)).toList();
  }

  // دالة لإلغاء اعتماد تقرير 67
  Future<void> undoApproveReport67(int report67Id) async {
    final db = await instance.database;
    
    // الحصول على الإيصالات في التقرير
    final reportDetails = await readReport67Details(report67Id);
    final receiptIds = reportDetails.map((detail) => detail.receiptId).toList();
    
    // إلغاء اعتماد الإيصالات
    for (int receiptId in receiptIds) {
      await db.update(
        'receipts',
        {'is_approved': 0},
        where: 'id = ?',
        whereArgs: [receiptId],
      );
    }
    
    // حذف التقرير وتفاصيله
    await db.delete('report_67_fee_details', where: 'report_67_id = ?', whereArgs: [report67Id]);
    await db.delete('report_67_details', where: 'report_67_id = ?', whereArgs: [report67Id]);
    await db.delete('reports_67', where: 'id = ?', whereArgs: [report67Id]);
  }

  // دوال التقرير الكلي
  Future<int> createCourtSummary(CourtSummary summary) async {
    final db = await instance.database;
    return await db.insert('court_summary', summary.toMap());
  }

  Future<List<CourtSummary>> readCourtSummaries() async {
    final db = await instance.database;
    final List<Map<String, dynamic>> maps = await db.query('court_summary', orderBy: 'court_name, display_order, revenue_name');
    return List.generate(maps.length, (i) => CourtSummary.fromMap(maps[i]));
  }

  Future<List<CourtSummary>> readCourtSummariesByCourtId(int courtId) async {
    final db = await instance.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'court_summary',
      where: 'court_id = ?',
      whereArgs: [courtId],
      orderBy: 'display_order, revenue_name',
    );
    return List.generate(maps.length, (i) => CourtSummary.fromMap(maps[i]));
  }

  Future<void> updateCourtSummaryOrder(int courtId, List<int> summaryIds) async {
    final db = await instance.database;
    final batch = db.batch();
    
    for (int i = 0; i < summaryIds.length; i++) {
      batch.update(
        'court_summary',
        {'display_order': i},
        where: 'id = ? AND court_id = ?',
        whereArgs: [summaryIds[i], courtId],
      );
    }
    
    await batch.commit();
  }

  Future<void> updateCourtSummary(CourtSummary summary) async {
    final db = await instance.database;
    await db.update(
      'court_summary',
      summary.toMap(),
      where: 'id = ?',
      whereArgs: [summary.id],
    );
  }

  Future<void> deleteCourtSummary(int id) async {
    final db = await instance.database;
    await db.delete('court_summary', where: 'id = ?', whereArgs: [id]);
  }

  Future<CourtSummary?> readCourtSummary(int id) async {
    final db = await instance.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'court_summary',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (maps.isNotEmpty) {
      return CourtSummary.fromMap(maps.first);
    }
    return null;
  }

  // Approval Settings CRUD methods
  Future<Map<String, dynamic>> getApprovalSettings() async {
    final db = await instance.database;
    final List<Map<String, dynamic>> maps = await db.query('approval_settings');
    if (maps.isNotEmpty) {
      return maps.first;
    }
    return {
      'approver_name': '',
      'collector_name': '',
    };
  }

  Future<void> updateApprovalSettings(String approverName, String collectorName) async {
    final db = await instance.database;
    await db.update(
      'approval_settings',
      {
        'approver_name': approverName,
        'collector_name': collectorName,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [1],
    );
  }
}
