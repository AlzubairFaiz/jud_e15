import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:intl/intl.dart';

import 'database_helper.dart';
import 'models/court_summary_model.dart';
import 'models/fee_item_model.dart';
import 'utils/amount_formatter.dart';

class Report67Row {
  final int index;                // الرقم (تسلسل/رقم الإيصال)
  final String receivedFrom;      // وصل من
  final Map<String, double> cols; // {'بند 1':..., 'بند 2':..., 'بند 3':...}
  final double total;
  final String? notes;
  
  Report67Row({
    required this.index, 
    required this.receivedFrom, 
    required this.cols, 
    required this.total, 
    this.notes
  });
}

class Report67TableData {
  final int courtId;
  final String courtName;
  final String collectorName; // اسم المتحصل (مرره من واجهتك)
  final String dateText;      // التاريخ بصيغة جاهزة للعرض
  final List<String> feeCols; // أسماء الأعمدة (3 بنود)
  final List<Report67Row> rows;
  final Map<String,double> colTotals; // مجاميع الأعمدة
  final double grandTotal;
  
  Report67TableData({
    required this.courtId,
    required this.courtName,
    required this.collectorName,
    required this.dateText,
    required this.feeCols,
    required this.rows,
    required this.colTotals,
    required this.grandTotal,
  });
}

// دالة التفقيط
String _formatAmount(double amount) {
  final formatter = NumberFormat('#,##0', 'en_US');
  return formatter.format(amount);
}

// دالة تحويل الأرقام إلى كلمات عربية

/// يبني البيانات من القاعدة لتقرير 67 محدد
Future<Report67TableData> buildReport67Data({
  required int report67Id,
  required String collectorName,
  required String dateText,
}) async {
  final db = DatabaseHelper.instance;

  // تفاصيل التقرير (تعطينا إيصالات وترتيبها)
  final details = await db.readReport67Details(report67Id); // List<Report67Detail>

  if (details.isEmpty) {
    throw Exception('لا توجد تفاصيل للتقرير');
  }

  // نجمع معرفات الإيصالات
  // final receiptIds = details.map((d) => d.receiptId).toList();

  // استخراج اسم المحكمة من أول إيصال
  final courtName = (await _getCourtNameByReceiptId(details.first.receiptId)) ?? 'غير محدد';

  // نقرأ بنود الرسوم لكل إيصال
  // سنحسب Top-3 بنود على مستوى التقرير كله ليكونوا أعمدة "بند 1/2/3"
  final feeTotalsOverall = <String,double>{};
  final perReceiptFees = <int, Map<String,double>>{}; // receiptId -> {feeName: amount}

  for (final d in details) {
    final items = await DatabaseHelper.instance.readReceiptDetailsByReceiptId(d.receiptId);
    final map = <String,double>{};
    for (final it in items) {
      map[it.feeItemName] = (map[it.feeItemName] ?? 0) + it.amount;
      feeTotalsOverall[it.feeItemName] = (feeTotalsOverall[it.feeItemName] ?? 0) + it.amount;
    }
    perReceiptFees[d.receiptId] = map;
  }

  // اختر أعلى 3 بنود مجموعًا
  final top3 = feeTotalsOverall.entries.toList()
    ..sort((a,b) => b.value.compareTo(a.value));
  final feeCols = top3.take(3).map((e) => e.key).toList();
  while (feeCols.length < 3) feeCols.add('بند ${feeCols.length+1}'); // لو أقل من 3

  // ابنِ صفوف الجدول
  final rows = <Report67Row>[];
  double grandTotal = 0;
  final colTotals = { for (final c in feeCols) c: 0.0 };

  for (final d in details) {
    final fees = perReceiptFees[d.receiptId] ?? {};
    final rowCols = <String,double>{ for (final c in feeCols) c: 0.0 };
    double rowTotal = 0;

    // فرّغ كل مبالغ الإيصال
    fees.forEach((name, amount) {
      if (rowCols.containsKey(name)) {
        rowCols[name] = rowCols[name]! + amount;
      }
      rowTotal += amount;
    });

    // مجاميع الأعمدة
    for (final c in feeCols) {
      colTotals[c] = (colTotals[c] ?? 0) + (rowCols[c] ?? 0);
    }
    grandTotal += rowTotal;

    rows.add(Report67Row(
      index: d.receiptNumber, // رقم الإيصال في الصورة يظهر في العمود "الرقم"
      receivedFrom: d.receivedFrom,
      cols: rowCols,
      total: rowTotal,
      notes: d.notes,
    ));
  }

  return Report67TableData(
    courtId: await _getCourtIdByReceiptId(details.first.receiptId) ?? 0,
    courtName: courtName,
    collectorName: collectorName,
    dateText: dateText,
    feeCols: feeCols,
    rows: rows,
    colTotals: colTotals,
    grandTotal: grandTotal,
  );
}

// استعلام سريع لاسم المحكمة من receipt_id
Future<String?> _getCourtNameByReceiptId(int receiptId) async {
  final db = await DatabaseHelper.instance.database;
  final res = await db.rawQuery('''
    SELECT c.name AS court_name
    FROM receipts r
    JOIN courts c ON r.court_id = c.id
    WHERE r.id = ?
    LIMIT 1
  ''', [receiptId]);
  if (res.isEmpty) return null;
  return res.first['court_name'] as String?;
}

// استعلام سريع لمعرف المحكمة من receipt_id
Future<int?> _getCourtIdByReceiptId(int receiptId) async {
  final db = await DatabaseHelper.instance.database;
  final res = await db.rawQuery('''
    SELECT r.court_id
    FROM receipts r
    WHERE r.id = ?
    LIMIT 1
  ''', [receiptId]);
  if (res.isEmpty) return null;
  return res.first['court_id'] as int?;
}

/// ينشئ PDF A4 بالاتجاه العمودي الافتراضي لتقرير 67 مع دعم الصفحات المتعددة
Future<Uint8List> buildReport67Pdf(Report67TableData data) async {
  final pdf = pw.Document();
  final fontData = await rootBundle.load('assets/fonts/Cairo-Bold.ttf');
  final ttf = pw.Font.ttf(fontData);
  
  // التحقق من أن الخط تم تحميله بشكل صحيح
  // تم تحميل الخط بنجاح

  // تقسيم البيانات إلى صفحات (زيادة عدد الصفوف لاستغلال المساحة المتاحة)
  const rowsPerPage = 25; // العدد الأمثل للصفوف بعد نجاح الإصلاحات
  final totalPages = (data.rows.length / rowsPerPage).ceil();
  
  // جلب التقرير الكلي
  final courtSummaries = await getCourtSummariesForReport(data.courtId);
  
  // جلب إعدادات الاعتماد
  final approvalSettings = await DatabaseHelper.instance.getApprovalSettings();
  
  // حساب المجاميع لكل صفحة مسبقاً
  final pageTotals = <double>[];
  final pageColTotalsList = <Map<String, double>>[];
  
  for (int pageIndex = 0; pageIndex < totalPages; pageIndex++) {
    final startIndex = pageIndex * rowsPerPage;
    final endIndex = (startIndex + rowsPerPage).clamp(0, data.rows.length);
    final pageRows = data.rows.sublist(startIndex, endIndex);
    
    // حساب جملة هذه الصفحة
    final pageTotal = pageRows.fold(0.0, (sum, row) => sum + row.total);
    pageTotals.add(pageTotal);
    
    // حساب مجاميع الأعمدة لهذه الصفحة
    final pageColTotals = <String, double>{};
    for (final colName in data.feeCols) {
      pageColTotals[colName] = pageRows.fold(0.0, (sum, row) => sum + (row.cols[colName] ?? 0));
    }
    pageColTotalsList.add(pageColTotals);
  }

  // حساب قيم التقرير الكلي مسبقاً
  final courtSummaryValues = <CourtSummary, double>{};
  if (courtSummaries.isNotEmpty) {
    for (final summary in courtSummaries) {
      final value = await calculateCourtSummaryValue(summary, data.rows);
      courtSummaryValues[summary] = value;
    }
  }

  // إنشاء الصفحات
  for (int pageIndex = 0; pageIndex < totalPages; pageIndex++) {
    final startIndex = pageIndex * rowsPerPage;
    final endIndex = (startIndex + rowsPerPage).clamp(0, data.rows.length);
    final pageRows = data.rows.sublist(startIndex, endIndex);
    
    // حساب جملة الصفحات السابقة (فقط الصفحات السابقة، بدون الحالية)
    double previousPageTotal = 0.0;
    Map<String, double> previousColTotals = {};
    
    for (int i = 0; i < pageIndex; i++) {
      previousPageTotal += pageTotals[i];
      for (final colName in data.feeCols) {
        previousColTotals[colName] = (previousColTotals[colName] ?? 0) + (pageColTotalsList[i][colName] ?? 0);
      }
    }

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4.landscape, // الاتجاه الأفقي - يحل مشاكل الطباعة مع طابعات HP P2035
        margin: const pw.EdgeInsets.all(12),
        build: (ctx) {
          return _buildPageContentSync(
            ttf, 
            data, 
            pageRows, 
            pageColTotalsList[pageIndex], 
            pageTotals[pageIndex], 
            previousPageTotal, 
            pageIndex + 1, 
            totalPages, 
            previousColTotals,
            courtSummaries,
            courtSummaryValues,
            pageIndex == totalPages - 1, // إظهار التقرير الكلي في آخر ورقة فقط
            approvalSettings,
          );
        },
      ),
    );
  }

  return pdf.save();
}

pw.Widget _buildPageContentSync(
  pw.Font ttf, 
  Report67TableData data, 
  List<Report67Row> pageRows, 
  Map<String, double> pageColTotals, 
  double pageTotal, 
  double previousPageTotal, 
  int currentPage, 
  int totalPages,
  Map<String, double> previousColTotals,
  List<CourtSummary> courtSummaries,
  Map<CourtSummary, double> courtSummaryValues,
  bool showCourtSummary,
  Map<String, dynamic> approvalSettings,
) {
  return pw.Directionality(
    textDirection: pw.TextDirection.rtl,
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        // رأس الصفحة (فقط في الصفحة الأولى)
        if (currentPage == 1) ...[
          // رقم الصفحة على اليسار ورقم التقرير 67 مع التاريخ على اليمين
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('صفحة $currentPage من $totalPages', style: pw.TextStyle(font: ttf, fontSize: 10)),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('تقرير 67', style: pw.TextStyle(font: ttf, fontSize: 12, fontWeight: pw.FontWeight.bold)),
                  pw.Text('تاريخ الإنشاء: ${_formatDateArabic(data.dateText)}', style: pw.TextStyle(font: ttf, fontSize: 9)),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 8),
          
          pw.Center(
            child: pw.Column(
              children: [
                pw.Text('بسم الله الرحمن الرحيم', style: pw.TextStyle(font: ttf, fontSize: 12)),
                pw.Text('الجهاز القضائي لولاية الشمالية', style: pw.TextStyle(font: ttf, fontSize: 12)),
                pw.Text(data.courtName, style: pw.TextStyle(font: ttf, fontSize: 12)),
                pw.Text('تقرير 67', style: pw.TextStyle(font: ttf, fontSize: 12, fontWeight: pw.FontWeight.bold)),
              ],
            ),
          ),
          pw.SizedBox(height: 8),
          
          // السطر العلوي: يمين "اسم المتحصل"، يسار "التاريخ"
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('الاسم: ${approvalSettings['collector_name'] ?? data.collectorName}', style: pw.TextStyle(font: ttf, fontSize: 10)),
              pw.Text('التاريخ: ${_formatDateArabic(data.dateText)}', style: pw.TextStyle(font: ttf, fontSize: 10)),
            ],
          ),
          pw.SizedBox(height: 8),
        ],

        // الجدول مع جملة ما قبل لكل عمود
        _reportTableForPageWithPreviousTotals(ttf, data, pageRows, pageColTotals, pageTotal, previousColTotals, previousPageTotal, currentPage),
        
        // التقرير الكلي (فقط في آخر ورقة)
        if (showCourtSummary && courtSummaries.isNotEmpty) ...[
          pw.SizedBox(height: 20),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.black, width: 1),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'التقرير الكلي',
                  style: pw.TextStyle(font: ttf, fontSize: 12, fontWeight: pw.FontWeight.bold),
                ),
                pw.SizedBox(height: 8),
                 ...courtSummaries.map((summary) {
                   final value = courtSummaryValues[summary] ?? 0.0;
                   final formattedValue = _formatAmount(value);
                   return pw.Padding(
                     padding: const pw.EdgeInsets.only(bottom: 4),
                     child: pw.Text(
                       '${summary.revenueName}: ${formattedValue} جنيه سوداني',
                       style: pw.TextStyle(font: ttf, fontSize: 10),
                     ),
                   );
                 }).toList(),
              ],
            ),
          ),
        ],
        
        // الاعتماد (فقط في آخر ورقة)
        if (currentPage == totalPages) ...[
          pw.SizedBox(height: 30),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              // توقيع المعتمد
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Text(
                    'المعتمد',
                    style: pw.TextStyle(font: ttf, fontSize: 10, fontWeight: pw.FontWeight.bold),
                  ),
                  pw.SizedBox(height: 20),
                  pw.Container(
                    width: 100,
                    height: 1,
                    decoration: const pw.BoxDecoration(color: PdfColors.black),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    approvalSettings['approver_name'] ?? '',
                    style: pw.TextStyle(font: ttf, fontSize: 9),
                  ),
                ],
              ),
              // توقيع المتحصل
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Text(
                    'المتحصل',
                    style: pw.TextStyle(font: ttf, fontSize: 10, fontWeight: pw.FontWeight.bold),
                  ),
                  pw.SizedBox(height: 20),
                  pw.Container(
                    width: 100,
                    height: 1,
                    decoration: const pw.BoxDecoration(color: PdfColors.black),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    approvalSettings['collector_name'] ?? '',
                    style: pw.TextStyle(font: ttf, fontSize: 9),
                  ),
                ],
              ),
            ],
          ),
        ],
        
      ],
    ),
  );
}

pw.Widget _reportTableForPageWithPreviousTotals(
  pw.Font ttf, 
  Report67TableData data, 
  List<Report67Row> pageRows, 
  Map<String, double> pageColTotals, 
  double pageTotal,
  Map<String, double> previousColTotals,
  double previousPageTotal,
  int currentPage
) {
  // رؤوس الأعمدة حسب الصورة (من اليمين إلى اليسار)
  final headers = <String>[
    'ملاحظات',
    'الجملة',
    data.feeCols.isNotEmpty ? data.feeCols[0] : 'بند 1',
    data.feeCols.length > 1 ? data.feeCols[1] : 'بند 2',
    data.feeCols.length > 2 ? data.feeCols[2] : 'بند 3',
    'وصل من',
    'رقم الإيصال',
    'م', // الرقم المتسلسل
  ];

  // صف جملة ما قبل لكل عمود (فقط من الصفحة الثانية)
  final previousTotalsRow = [
    '', // ملاحظات (empty for merge)
    _fmt(previousPageTotal), // الجملة
    _fmt(previousColTotals[data.feeCols.elementAtOrNull(0) ?? ''] ?? 0), // بند 1
    _fmt(previousColTotals[data.feeCols.elementAtOrNull(1) ?? ''] ?? 0), // بند 2
    _fmt(previousColTotals[data.feeCols.elementAtOrNull(2) ?? ''] ?? 0), // بند 3
    'جملة ما قبل', // وصل من (text for merge)
    '', // رقم الإيصال (empty for merge)
    '', // م (empty for merge)
  ];

  // صفوف البيانات لهذه الصفحة فقط مع الرقم المتسلسل
  final rows = pageRows.asMap().entries.map((entry) {
    final index = entry.key;
    final r = entry.value;
    final serialNumber = ((currentPage - 1) * 10) + index + 1; // حساب الرقم المتسلسل
    return [
      r.notes ?? '', // ملاحظات
      _fmt(r.total), // الجملة
      _fmt(r.cols[data.feeCols.elementAtOrNull(0) ?? ''] ?? 0), // بند 1
      _fmt(r.cols[data.feeCols.elementAtOrNull(1) ?? ''] ?? 0), // بند 2
      _fmt(r.cols[data.feeCols.elementAtOrNull(2) ?? ''] ?? 0), // بند 3
      r.receivedFrom, // وصل من
      AmountFormatter.formatAmount(r.index.toDouble()), // رقم الإيصال
      AmountFormatter.formatAmount(serialNumber.toDouble()), // الرقم المتسلسل
    ];
  }).toList();

  // صف الجملة في آخر صف من البيانات (المجموع التراكمي)
  final cumulativeTotal = pageTotal + previousPageTotal;
  final cumulativeColTotals = <String, double>{};
  for (final col in data.feeCols) {
    cumulativeColTotals[col] = (pageColTotals[col] ?? 0.0) + (previousColTotals[col] ?? 0.0);
  }
  
  final pageTotalRow = [
    '', // ملاحظات (empty for merge)
    _fmt(cumulativeTotal), // الجملة التراكمية
    _fmt(cumulativeColTotals[data.feeCols.elementAtOrNull(0) ?? ''] ?? 0), // بند 1
    _fmt(cumulativeColTotals[data.feeCols.elementAtOrNull(1) ?? ''] ?? 0), // بند 2
    _fmt(cumulativeColTotals[data.feeCols.elementAtOrNull(2) ?? ''] ?? 0), // بند 3
    'الجملة', // وصل من (text for merge)
    '', // رقم الإيصال (empty for merge)
    '', // م (empty for merge)
  ];

  // بناء البيانات حسب الصفحة
  List<List<String>> tableData;
  if (currentPage == 1) {
    // الصفحة الأولى: البيانات + الجملة
    tableData = [...rows, pageTotalRow];
  } else {
    // الصفحات التالية: جملة ما قبل + البيانات + الجملة
    tableData = [previousTotalsRow, ...rows, pageTotalRow];
  }

  return pw.Table(
    border: pw.TableBorder.all(width: 0.5),
    columnWidths: {
      0: const pw.FlexColumnWidth(1.5), // ملاحظات (أصغر في العمودي)
      1: const pw.FlexColumnWidth(1.0), // الجملة
      2: const pw.FlexColumnWidth(1.0), // بند1
      3: const pw.FlexColumnWidth(1.0), // بند2
      4: const pw.FlexColumnWidth(1.0), // بند3
      5: const pw.FlexColumnWidth(2.5), // وصل من (أصغر في العمودي)
      6: const pw.FlexColumnWidth(1.2), // رقم الإيصال
      7: const pw.FlexColumnWidth(0.8), // الرقم المتسلسل
    },
    children: [
      // رؤوس الأعمدة
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: PdfColors.grey200),
        children: headers.map((header) => pw.Container(
          padding: const pw.EdgeInsets.symmetric(vertical: 2, horizontal: 2),
          alignment: pw.Alignment.center,
          child: pw.Text(
            header,
            style: pw.TextStyle(font: ttf, fontSize: 7, fontWeight: pw.FontWeight.bold),
          ),
        )).toList(),
      ),
      // صفوف البيانات
      ...tableData.asMap().entries.map((rowEntry) {
        final row = rowEntry.value;
        
        // تحديد ما إذا كان هذا الصف يحتوي على "جملة ما قبل" أو "الجملة"
        final isTotalRow = row.any((cell) => cell == 'جملة ما قبل' || cell == 'الجملة');
        
        return pw.TableRow(
          decoration: isTotalRow ? const pw.BoxDecoration(color: PdfColors.grey200) : null,
          children: row.asMap().entries.map((entry) {
            final col = entry.key;
            final cellText = entry.value;
            
            // عمود "وصل من" (العمود رقم 5) - محاذاة إلى اليمين
            if (col == 5) {
              return pw.Container(
                padding: const pw.EdgeInsets.symmetric(vertical: 2, horizontal: 2),
                alignment: pw.Alignment.centerRight,
                child: pw.Text(
                  cellText,
                  style: pw.TextStyle(
                    font: ttf, 
                    fontSize: 7,
                    fontWeight: isTotalRow ? pw.FontWeight.bold : pw.FontWeight.normal,
                  ),
                ),
              );
            }
            
            // باقي الأعمدة - محاذاة في الوسط
            return pw.Container(
              padding: const pw.EdgeInsets.symmetric(vertical: 2, horizontal: 2),
              alignment: pw.Alignment.center,
              child: pw.Text(
                cellText,
                style: pw.TextStyle(
                  font: ttf, 
                  fontSize: 7,
                  fontWeight: isTotalRow ? pw.FontWeight.bold : pw.FontWeight.normal,
                ),
              ),
            );
          }).toList(),
        );
      }).toList(),
    ],
  );
}


String _fmt(double v) {
  final i = v.round(); // بدون كسور
  final formatter = NumberFormat('#,##0', 'en_US');
  return formatter.format(i);
}

String _formatDateArabic(String dateText) {
  try {
    // تحويل التاريخ من النص إلى DateTime
    final date = DateTime.parse(dateText);
    
    // أسماء الأشهر بالعربية
    final months = [
      'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
      'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'
    ];
    
    // تنسيق التاريخ: اليوم الشهر السنة
    final day = date.day;
    final month = months[date.month - 1];
    final year = date.year;
    
    return '$day $month $year';
  } catch (e) {
    // في حالة فشل التحويل، إرجاع النص الأصلي
    return dateText;
  }
}

extension _SafeAt<E> on List<E> {
  E? elementAtOrNull(int i) => (i < 0 || i >= length) ? null : this[i];
}

// دالة لجلب التقرير الكلي
Future<List<CourtSummary>> getCourtSummariesForReport(int courtId) async {
  final dbHelper = DatabaseHelper.instance;
  return await dbHelper.readCourtSummariesByCourtId(courtId);
}

// دالة لحساب قيمة التقرير الكلي
Future<double> calculateCourtSummaryValue(CourtSummary summary, List<Report67Row> reportRows) async {
  if (summary.revenueType == 'single') {
    // بند واحد
    final feeItemName = await _getFeeItemName(summary.singleFeeItemId!);
    return reportRows.fold(0.0, (sum, row) {
      final value = row.cols[feeItemName] ?? 0.0;
      return (sum as double) + value;
    });
  } else {
    // بنود متعددة
    final feeItemIds = summary.multipleFeeItemIds!.split(',').map(int.parse).toList();
    double total = 0.0;
    for (final feeItemId in feeItemIds) {
      final feeItemName = await _getFeeItemName(feeItemId);
      total += reportRows.fold(0.0, (sum, row) {
        final value = row.cols[feeItemName] ?? 0.0;
        return (sum as double) + value;
      });
    }
    return total;
  }
}

// دالة مساعدة للحصول على اسم البند
Future<String> _getFeeItemName(int feeItemId) async {
  final dbHelper = DatabaseHelper.instance;
  final feeItems = await dbHelper.readFeeItems();
  final feeItem = feeItems.firstWhere(
    (item) => item.id == feeItemId,
    orElse: () => FeeItem(id: 0, name: 'غير موجود', courtId: 0, isFixed: false),
  );
  return feeItem.name;
}
