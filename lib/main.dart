import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';
import 'package:jud_e15/add_receipt_screen.dart';
import 'package:jud_e15/database_helper.dart';
import 'package:jud_e15/models/court_model.dart';
import 'package:jud_e15/models/receipt_with_court_model.dart';
import 'package:jud_e15/models/report_67_model.dart';
import 'package:jud_e15/models/report_67_detail_model.dart';
import 'package:jud_e15/models/report_67_fee_detail_model.dart';
import 'package:jud_e15/settings_screen.dart';
import 'package:jud_e15/edit_receipt_screen.dart';
import 'package:jud_e15/printer_test_screen.dart';
import 'package:jud_e15/utils/font_utils.dart';
import 'package:jud_e15/utils/amount_formatter.dart';
import 'package:jud_e15/widgets/custom_text.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ReceiptReportApp());
}

class ReceiptReportApp extends StatelessWidget {
  const ReceiptReportApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'تقرير الإيصالات',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF8B4513), // Brown/Orange color from logo
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        fontFamily: FontUtils.cairoBold,
        appBarTheme: AppBarTheme(
          centerTitle: true,
          elevation: 0,
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          titleTextStyle: FontUtils.getCustomStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
        cardTheme: CardThemeData(
          elevation: 4,
          shadowColor: Colors.black.withOpacity(0.1),
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.0),
          ),
          color: Colors.white,
        ),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12.0),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12.0),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12.0),
            borderSide: const BorderSide(color: Color(0xFF8B4513), width: 2),
          ),
          filled: true,
          fillColor: Colors.grey.shade50,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF8B4513), // Brown/Orange from logo
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 32),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12.0),
            ),
            elevation: 3,
            shadowColor: const Color(0xFF8B4513).withOpacity(0.3),
            textStyle: FontUtils.getCustomStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: Color(0xFF8B4513), // Brown/Orange from logo
          foregroundColor: Colors.white,
          elevation: 6,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(16)),
          ),
        ),
        listTileTheme: const ListTileThemeData(
          contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
        ),
      ),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('ar', 'SA'),
      ],
      locale: const Locale('ar', 'SA'),
      home: const ReceiptListScreen(),
    );
  }
}

class ReceiptListScreen extends StatefulWidget {
  const ReceiptListScreen({super.key});

  @override
  State<ReceiptListScreen> createState() => _ReceiptListScreenState();
}

class _ReceiptListScreenState extends State<ReceiptListScreen> {
  int _refreshCounter = 0; // متغير لتتبع التحديثات
  late StreamController<List<ReceiptWithCourt>> _receiptsController;

  @override
  void initState() {
    super.initState();
    _receiptsController = StreamController<List<ReceiptWithCourt>>.broadcast();
    _loadReceipts();
  }

  @override
  void dispose() {
    _receiptsController.close();
    super.dispose();
  }

  void _loadReceipts() async {
    try {
      // إضافة timeout أقصر لتجنب التعليق
      final receipts = await DatabaseHelper.instance.readAllReceiptsWithCourt()
          .timeout(const Duration(seconds: 5));
      
      if (!_receiptsController.isClosed) {
        // إضافة البيانات إلى الـ stream بشكل تدريجي
        _receiptsController.add(receipts);
      }
    } catch (e) {
      if (!_receiptsController.isClosed) {
        if (e.toString().contains('TimeoutException')) {
          _receiptsController.addError('انتهت مهلة التحميل. يرجى المحاولة مرة أخرى.');
        } else {
          _receiptsController.addError('خطأ في تحميل البيانات: $e');
        }
      }
    }
  }

  void _refreshReceipts() {
    setState(() {
      _refreshCounter++; // زيادة العداد لإجبار إعادة البناء
    });
    _loadReceipts();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFF8B4513), // Brown/Orange from logo
              const Color(0xFF8B4513).withOpacity(0.8),
              Colors.grey.shade50,
            ],
            stops: const [0.0, 0.3, 0.3],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Custom App Bar
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CustomText.bodyMedium(
                          'مرحباً بك',
                          color: Colors.white,
                        ),
                        CustomText.heading1(
                          'قائمة الإيصالات',
                          color: Colors.white,
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: IconButton(
                            icon: const Icon(Icons.assessment, color: Colors.white),
                            onPressed: () => _generateReport(context),
                            tooltip: 'استخراج تقرير',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: IconButton(
                            icon: const Icon(Icons.settings, color: Colors.white),
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (context) => SettingsScreen(
                                    onDataChanged: () {
                                      _refreshReceipts(); // تحديث الشاشة الرئيسية
                                    },
                                  ),
                                ),
                              );
                            },
                            tooltip: 'الإعدادات',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // Content
              Expanded(
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(30),
                      topRight: Radius.circular(30),
                    ),
                  ),
                  child: _buildContent(),
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          FloatingActionButton.extended(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (context) => const PrinterTestScreen()),
              );
            },
            icon: const Icon(Icons.print),
            label: const Text('اختبار الطابعة'),
            backgroundColor: Colors.blue[600],
            foregroundColor: Colors.white,
          ),
          const SizedBox(height: 12),
          FloatingActionButton.extended(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (context) => const AddReceiptScreen()),
              ).then((_) => _refreshReceipts());
            },
            icon: const Icon(Icons.add),
            label: const Text('إضافة إيصال'),
            backgroundColor: const Color(0xFF8B4513),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    return StreamBuilder<List<ReceiptWithCourt>>(
        key: ValueKey(_refreshCounter), // استخدام العداد كمفتاح لإجبار إعادة البناء
        stream: _receiptsController.stream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF8B4513)),
                ),
                const SizedBox(height: 16),
                const Text(
                  'جاري التحميل...',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.grey,
                    fontFamily: 'Cairo',
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: () {
                    _refreshReceipts();
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('تحديث'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF8B4513),
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          );
          } else if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 64,
                  color: Colors.red.shade300,
                ),
                const SizedBox(height: 16),
                Text(
                  'حدث خطأ: ${snapshot.error}',
                  style: const TextStyle(
                    fontSize: 16,
                    color: Colors.red,
                    fontFamily: 'Cairo',
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: () {
                    _refreshReceipts();
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('إعادة المحاولة'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF8B4513),
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          );
          } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Icon(
                    Icons.receipt_long,
                    size: 64,
                    color: Colors.grey.shade400,
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'لا توجد إيصالات بعد',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey,
                    fontFamily: 'Cairo',
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'اضغط على زر + لإضافة إيصال جديد',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.grey,
                    fontFamily: 'Cairo',
                  ),
                textAlign: TextAlign.center,
                ),
              ],
              ),
            );
          } else {
            final receipts = snapshot.data!;
            return ListView.builder(
            padding: const EdgeInsets.all(20),
              itemCount: receipts.length,
              itemBuilder: (context, index) {
                final item = receipts[index];
                final formattedDate = DateFormat('EEEE, d MMMM yyyy', 'ar_SA').format(item.receipt.createdAt);
              return Container(
                margin: const EdgeInsets.only(bottom: 16),
                child: Card(
                  elevation: 6,
                  shadowColor: Colors.black.withOpacity(0.1),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Colors.white,
                          Colors.grey.shade50,
                        ],
                      ),
                    ),
                  child: Padding(
                      padding: const EdgeInsets.all(20.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                          'إيصال رقم: ${item.receipt.receiptNumber}',
                                  style: const TextStyle(
                                    fontSize: 18,
                            fontWeight: FontWeight.bold,
                                    color: Color(0xFF8B4513),
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                              ),
                              Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                                  color: const Color(0xFF8B4513).withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                                  AmountFormatter.formatAmountWithCurrency(item.totalAmount),
                                  style: const TextStyle(
                                    fontSize: 14,
                                fontWeight: FontWeight.bold,
                                    color: Color(0xFF8B4513),
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          // أزرار الإجراءات - منفصلة عن المحتوى الرئيسي
                          if (!item.receipt.isCancelled) ...[
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Container(
                                  decoration: BoxDecoration(
                                    color: Colors.blue.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: Colors.blue.withOpacity(0.3)),
                                  ),
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () => _editReceipt(item),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(Icons.edit, color: Colors.blue, size: 18),
                                            const SizedBox(width: 6),
                                            const Text(
                                              'تعديل',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.blue,
                                                fontFamily: 'Cairo',
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Container(
                                  decoration: BoxDecoration(
                                    color: Colors.red.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: Colors.red.withOpacity(0.3)),
                                  ),
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () => _cancelReceipt(item),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(Icons.cancel, color: Colors.red, size: 18),
                                            const SizedBox(width: 6),
                                            const Text(
                                              'إلغاء',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.red,
                                                fontFamily: 'Cairo',
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ] else ...[
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Container(
                                  decoration: BoxDecoration(
                                    color: Colors.green.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: Colors.green.withOpacity(0.3)),
                                  ),
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () => _undoCancelReceipt(item),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(Icons.undo, color: Colors.green, size: 18),
                                            const SizedBox(width: 6),
                                            const Text(
                                              'تراجع عن الإلغاء',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.green,
                                                fontFamily: 'Cairo',
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 16),
                          InfoRow(
                            icon: Icons.person,
                            text: item.receipt.receivedFrom,
                            iconColor: Colors.blue,
                          ),
                          const SizedBox(height: 12),
                          InfoRow(
                            icon: Icons.account_balance,
                            text: item.courtName,
                            iconColor: Colors.green,
                          ),
                          const SizedBox(height: 12),
                          InfoRow(
                            icon: Icons.calendar_today,
                            text: formattedDate,
                            iconColor: Colors.orange,
                          ),
                        ],
                      ),
                    ),
                    ),
                  ),
                );
              },
            );
          }
        },
    );
  }

  void _editReceipt(ReceiptWithCourt item) async {
    final result = await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => EditReceiptScreen(receiptWithCourt: item),
      ),
    );
    
    if (result == true) {
      _refreshReceipts();
    }
  }

  void _cancelReceipt(ReceiptWithCourt item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تأكيد الإلغاء'),
        content: Text('هل أنت متأكد من إلغاء الإيصال رقم ${item.receipt.receiptNumber}؟\n\nسيتم جعل جميع المبالغ صفر وتغيير حقل "وصل من" إلى "لاغي".'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            child: const Text('تأكيد الإلغاء'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await DatabaseHelper.instance.cancelReceipt(item.receipt.id!);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم إلغاء الإيصال بنجاح'),
            backgroundColor: Color(0xFF8B4513),
          ),
        );
        _refreshReceipts();
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('خطأ في إلغاء الإيصال: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _undoCancelReceipt(ReceiptWithCourt item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تراجع عن الإلغاء'),
        content: Text('هل أنت متأكد من تراجع إلغاء الإيصال رقم ${item.receipt.receiptNumber}؟\n\nسيتم إعادة الإيصال إلى حالته الطبيعية.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
            ),
            child: const Text('تأكيد التراجع'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await DatabaseHelper.instance.undoCancelReceipt(item.receipt.id!);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم تراجع إلغاء الإيصال بنجاح'),
            backgroundColor: Color(0xFF8B4513),
          ),
        );
        _refreshReceipts();
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('خطأ في تراجع إلغاء الإيصال: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _generateReport(BuildContext context) async {
    try {
      // الحصول على قائمة المحاكم
      final courts = await DatabaseHelper.instance.readAllCourts();
      
      if (courts.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('لا توجد محاكم لعرض التقرير'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      // عرض خيار اختيار المحكمة
      final selectedCourt = await showDialog<Court>(
        context: context,
        builder: (context) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.account_balance, color: Color(0xFF8B4513)),
              const SizedBox(width: 8),
              const Text(
                'اختيار المحكمة',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: courts.map((court) => ListTile(
              title: Text(
                court.name,
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontWeight: FontWeight.w500,
                ),
              ),
              leading: const Icon(Icons.account_balance, color: Color(0xFF8B4513)),
              onTap: () => Navigator.of(context).pop(court),
            )).toList(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('إلغاء'),
            ),
          ],
        ),
      );

      if (selectedCourt == null) return;

      // الحصول على الإيصالات للمحكمة المحددة
      final receipts = await DatabaseHelper.instance.readReceiptsWithCourtByCourtId(selectedCourt.id!);
      
      if (receipts.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('لا توجد إيصالات في محكمة ${selectedCourt.name}'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      // حساب الإحصائيات
      int totalReceipts = receipts.length;
      int activeReceipts = receipts.where((r) => !r.receipt.isCancelled).length;
      int cancelledReceipts = receipts.where((r) => r.receipt.isCancelled).length;
      
      double totalAmount = 0;
      
      for (var receipt in receipts) {
        totalAmount += receipt.totalAmount;
      }

      // الحصول على إحصائيات بنود الرسوم للمحكمة المحددة
      // الحصول على إحصائيات بنود الرسوم للإيصالات المحددة فقط
      final feeItemsStats = await DatabaseHelper.instance.getFeeItemsStatisticsForReceiptsWithOriginalAmounts(receipts);

      // عرض التقرير
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.assessment, color: Color(0xFF8B4513)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'تقرير محكمة ${selectedCourt.name}',
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // تاريخ التقرير
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF8B4513).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'تاريخ التقرير: ${DateFormat('yyyy/MM/dd - HH:mm').format(DateTime.now())}',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF8B4513),
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 16),
                
                // إحصائيات عامة
                _buildReportSection(
                  'إحصائيات عامة',
                  [
                    _buildReportItem('إجمالي الإيصالات', '$totalReceipts إيصال'),
                    _buildReportItem('الإيصالات النشطة', '$activeReceipts إيصال'),
                    _buildReportItem('الإيصالات الملغية', '$cancelledReceipts إيصال'),
                  ],
                ),
                
                const SizedBox(height: 16),
                
                // المبالغ المالية
                _buildReportSection(
                  'المبالغ المالية',
                  [
                    // عرض كل بند رسوم مع مبلغه
                    ...feeItemsStats.map((stat) => _buildFeeItemInFinancialSection(stat)).toList(),
                    // إجمالي المبالغ
                    _buildReportItem('إجمالي المبالغ', AmountFormatter.formatAmountWithCurrency(totalAmount)),
                  ],
                ),
                
                const SizedBox(height: 16),
                
                // تفاصيل الإيصالات
                _buildReportSection(
                  'تفاصيل الإيصالات',
                  receipts.map((receipt) => _buildReceiptDetail(receipt)).toList(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('إغلاق'),
            ),
            ElevatedButton(
              onPressed: () async {
                await _approveReceiptsAsReport67(context, selectedCourt, receipts);
                Navigator.of(context).pop();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF8B4513),
              ),
              child: const Text('اعتماد 67'),
            ),
            ElevatedButton(
        onPressed: () {
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('تم عرض التقرير بنجاح'),
                    backgroundColor: Color(0xFF8B4513),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
              ),
              child: const Text('موافق'),
            ),
          ],
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('خطأ في إنشاء التقرير: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _approveReceiptsAsReport67(BuildContext context, Court court, List<ReceiptWithCourt> receipts) async {
    try {
      // تأكيد الاعتماد
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.check_circle, color: Color(0xFF8B4513)),
              SizedBox(width: 8),
              Text(
                'اعتماد تقرير 67',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          content: Text(
            'هل أنت متأكد من اعتماد ${receipts.length} إيصال وتحويلها إلى تقرير 67؟\n\nسيتم إخفاء هذه الإيصالات من الشاشة الرئيسية.',
            style: const TextStyle(
              fontFamily: 'Cairo',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF8B4513),
              ),
              child: const Text('اعتماد'),
            ),
          ],
        ),
      );

      if (confirmed == true) {
        // إنشاء تقرير 67
        final reportNumber = await DatabaseHelper.instance.getNextReport67Number() + 1;
        // حساب المبالغ الإجمالية
        double totalAmount = 0.0;
        for (var receipt in receipts) {
          if (receipt.receipt.isCancelled) {
            // للإيصالات الملغية، نحسب المبلغ من المبالغ الأصلية المحفوظة
            final originalAmounts = await DatabaseHelper.instance.getOriginalAmounts(receipt.receipt.id!);
            final receiptTotal = originalAmounts.fold(0.0, (sum, amount) => sum + (amount['original_amount'] as double));
            totalAmount += receiptTotal;
          } else {
            // للإيصالات العادية، نستخدم المبلغ الحالي
            totalAmount += receipt.totalAmount;
          }
        }
        
        final report67 = Report67(
          reportNumber: reportNumber,
          courtId: court.id!,
          createdAt: DateTime.now(),
          totalAmount: totalAmount,
          receiptCount: receipts.length,
        );

        final report67Id = await DatabaseHelper.instance.createReport67(report67);

        // حفظ تفاصيل الإيصالات
        for (var receipt in receipts) {
          final reportDetail = Report67Detail(
            report67Id: report67Id,
            receiptId: receipt.receipt.id!,
            receiptNumber: receipt.receipt.receiptNumber,
            receivedFrom: receipt.receipt.receivedFrom,
            notes: receipt.receipt.notes,
            createdAt: receipt.receipt.createdAt,
            isCancelled: receipt.receipt.isCancelled,
            totalAmount: receipt.totalAmount,
          );
          
          await DatabaseHelper.instance.createReport67Detail(reportDetail);
          
          // حفظ تفاصيل بنود الرسوم
          if (receipt.receipt.isCancelled) {
            // للإيصالات الملغية، نستخدم المبالغ الأصلية المحفوظة
            final originalAmounts = await DatabaseHelper.instance.getOriginalAmounts(receipt.receipt.id!);
            for (var originalAmount in originalAmounts) {
              final feeDetail = Report67FeeDetail(
                report67Id: report67Id,
                receiptId: receipt.receipt.id!,
                feeItemName: originalAmount['fee_item_name'] as String,
                amount: originalAmount['original_amount'] as double,
              );
              
              await DatabaseHelper.instance.createReport67FeeDetail(feeDetail);
            }
          } else {
            // للإيصالات العادية، نستخدم المبالغ الحقيقية
            final receiptDetails = await DatabaseHelper.instance.readReceiptDetailsByReceiptId(receipt.receipt.id!);
            for (var detail in receiptDetails) {
              final feeDetail = Report67FeeDetail(
                report67Id: report67Id,
                receiptId: receipt.receipt.id!,
                feeItemName: detail.feeItemName,
                amount: detail.amount,
              );
              
              await DatabaseHelper.instance.createReport67FeeDetail(feeDetail);
            }
          }
        }

        // اعتماد الإيصالات
        final receiptIds = receipts.map((r) => r.receipt.id!).toList();
        await DatabaseHelper.instance.approveReceipts(receiptIds);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('تم اعتماد ${receipts.length} إيصال في تقرير 67 رقم $reportNumber'),
              backgroundColor: const Color(0xFF8B4513),
            ),
          );
          
          // تحديث الشاشة الرئيسية
          _refreshReceipts();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('خطأ في اعتماد التقرير: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Widget _buildReportSection(String title, List<Widget> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontFamily: 'Cairo',
            fontWeight: FontWeight.bold,
            fontSize: 16,
            color: Color(0xFF8B4513),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade300),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            children: items,
          ),
        ),
      ],
    );
  }

  Widget _buildReportItem(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontWeight: FontWeight.bold,
              color: Color(0xFF8B4513),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReceiptDetail(ReceiptWithCourt receipt) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              'رقم ${receipt.receipt.receiptNumber} - ${receipt.receipt.receivedFrom}',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontWeight: FontWeight.w500,
                color: receipt.receipt.isCancelled ? Colors.red : Colors.black87,
              ),
            ),
          ),
          Text(
            AmountFormatter.formatAmountWithCurrency(receipt.totalAmount),
            style: TextStyle(
              fontFamily: 'Cairo',
              fontWeight: FontWeight.bold,
              color: receipt.receipt.isCancelled ? Colors.red : const Color(0xFF8B4513),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeeItemInFinancialSection(Map<String, dynamic> stat) {
    final feeItemName = stat['fee_item_name'] as String;
    final totalAmount = (stat['total_amount'] as num?)?.toDouble() ?? 0.0;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '$feeItemName:',
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            AmountFormatter.formatAmountWithCurrency(totalAmount),
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontWeight: FontWeight.bold,
              color: Color(0xFF8B4513),
            ),
          ),
        ],
      ),
    );
  }
}

class InfoRow extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color? iconColor;

  const InfoRow({
    super.key, 
    required this.icon, 
    required this.text,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: (iconColor ?? Colors.grey).withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
      children: [
          Icon(
            icon, 
            size: 20, 
            color: iconColor ?? Colors.grey.shade600,
          ),
          const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Colors.grey.shade800,
                fontFamily: 'Cairo',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
