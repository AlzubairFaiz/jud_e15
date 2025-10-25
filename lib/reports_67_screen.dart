import 'package:flutter/material.dart';
import 'package:jud_e15/database_helper.dart';
import 'package:jud_e15/utils/amount_formatter.dart';
import 'package:jud_e15/usb_p2035.dart';
import 'package:jud_e15/report67_pdf.dart';
import 'package:jud_e15/pdf_preview_screen.dart';
import 'package:intl/intl.dart';
import 'dart:typed_data';
import 'dart:async';

class Reports67Screen extends StatefulWidget {
  final VoidCallback? onDataChanged; // callback لتحديث الشاشة الرئيسية
  
  const Reports67Screen({super.key, this.onDataChanged});

  @override
  State<Reports67Screen> createState() => _Reports67ScreenState();
}

class _Reports67ScreenState extends State<Reports67Screen> {
  late Future<List<Map<String, dynamic>>> _reportsFuture;

  @override
  void initState() {
    super.initState();
    _refreshReports();
  }

  void _refreshReports() {
    setState(() {
      _reportsFuture = DatabaseHelper.instance.readAllReports67();
    });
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
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: IconButton(
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                    const SizedBox(width: 16),
                    const Expanded(
                      child: Text(
                        'تقارير 67 المعتمدة',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo',
                        ),
                      ),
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
    );
  }

  Widget _buildContent() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _reportsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(
              color: Color(0xFF8B4513),
            ),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Text('خطأ في تحميل البيانات: ${snapshot.error}'),
          );
        }

        final reports = snapshot.data ?? [];

        if (reports.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.description,
                  size: 64,
                  color: Colors.grey,
                ),
                SizedBox(height: 16),
                Text(
                  'لا توجد تقارير 67 معتمدة',
                  style: TextStyle(
                    fontSize: 18,
                    color: Colors.grey,
                    fontFamily: 'Cairo',
                  ),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: reports.length,
          itemBuilder: (context, index) {
            final report = reports[index];
            
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _showReportDetails(report),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFF8B4513).withOpacity(0.1),
                        const Color(0xFF8B4513).withOpacity(0.05),
                      ],
                    ),
                    border: Border.all(color: const Color(0xFF8B4513).withOpacity(0.3)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFF8B4513),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.description,
                                color: Colors.white,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'تقرير 67 رقم ${report['report_number']}',
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF8B4513),
                                      fontFamily: 'Cairo',
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    report['court_name'] as String,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey,
                                      fontFamily: 'Cairo',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              AmountFormatter.formatAmountWithCurrency(report['total_amount']),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF8B4513),
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Icon(Icons.receipt_long, size: 16, color: Colors.grey),
                            const SizedBox(width: 8),
                            Text(
                              '${report['receipt_count']} إيصال',
                              style: const TextStyle(
                                fontSize: 14,
                                color: Colors.grey,
                                fontFamily: 'Cairo',
                              ),
                            ),
                            const Spacer(),
                            const Icon(Icons.calendar_today, size: 16, color: Colors.grey),
                            const SizedBox(width: 8),
                            Text(
                              DateFormat('yyyy/MM/dd').format(DateTime.parse(report['created_at'])),
                              style: const TextStyle(
                                fontSize: 14,
                                color: Colors.grey,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showReportDetails(Map<String, dynamic> report) async {
    try {
      // الحصول على تفاصيل التقرير
      final reportDetails = await DatabaseHelper.instance.readReport67Details(report['id']);
      final feeDetails = await DatabaseHelper.instance.readReport67FeeDetails(report['id']);
      
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Row(
              children: [
                const Icon(Icons.description, color: Color(0xFF8B4513)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'تقرير 67 رقم ${report['report_number']}',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              height: 500,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'محكمة: ${report['court_name']}',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'تاريخ التقرير: ${DateFormat('yyyy/MM/dd - HH:mm').format(DateTime.parse(report['created_at']))}',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'إجمالي المبلغ: ${AmountFormatter.formatAmountWithCurrency(report['total_amount'])}',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF8B4513),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'الإيصالات المعتمدة:',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      itemCount: reportDetails.length,
                      itemBuilder: (context, index) {
                        final detail = reportDetails[index];
                        final receiptFeeDetails = feeDetails.where((f) => f.receiptId == detail.receiptId).toList();
                        
                        return Card(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          child: ExpansionTile(
                            title: Text(
                              'رقم ${detail.receiptNumber} - ${detail.receivedFrom}',
                              style: const TextStyle(
                                fontFamily: 'Cairo',
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            subtitle: Text(
                              'المبلغ: ${AmountFormatter.formatAmountWithCurrency(detail.totalAmount)}',
                              style: const TextStyle(
                                fontFamily: 'Cairo',
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF8B4513),
                              ),
                            ),
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (detail.notes != null && detail.notes!.isNotEmpty) ...[
                                      Text(
                                        'ملاحظات: ${detail.notes}',
                                        style: const TextStyle(
                                          fontFamily: 'Cairo',
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                    ],
                                    const Text(
                                      'تفاصيل بنود الرسوم:',
                                      style: TextStyle(
                                        fontFamily: 'Cairo',
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    ...receiptFeeDetails.map((feeDetail) => Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 2),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            feeDetail.feeItemName,
                                            style: const TextStyle(
                                              fontFamily: 'Cairo',
                                            ),
                                          ),
                                          Text(
                                            AmountFormatter.formatAmountWithCurrency(feeDetail.amount),
                                            style: const TextStyle(
                                              fontFamily: 'Cairo',
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF8B4513),
                                            ),
                                          ),
                                        ],
                                      ),
                                    )).toList(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('إغلاق'),
              ),
              ElevatedButton.icon(
                onPressed: () async {
                  Navigator.of(context).pop();
                  await _showPdfPreview(report, reportDetails, feeDetails);
                },
                icon: const Icon(Icons.preview),
                label: const Text('معاينة PDF'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF8B4513),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () async {
                  Navigator.of(context).pop();
                  await _printReportPdf(report, reportDetails, feeDetails);
                },
                icon: const Icon(Icons.picture_as_pdf),
                label: const Text('طباعة PDF'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2E7D32),
                ),
              ),
              ElevatedButton(
                onPressed: () async {
                  Navigator.of(context).pop();
                  await _undoApproveReport(report['id'], report['report_number']);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                ),
                child: const Text('إلغاء الاعتماد'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('خطأ في عرض تفاصيل التقرير: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }


  Future<void> _printReportPdf(Map<String, dynamic> report, dynamic reportDetails, dynamic feeDetails) async {
    // إظهار مؤشر التحميل
    if (mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const AlertDialog(
          content: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(width: 16),
              Text('جاري إنشاء التقرير...'),
            ],
          ),
        ),
      );
    }

    try {
      // الحصول على الطابعات المتاحة
      final availablePrinters = await UsbP2035.getAvailablePrinters();
      
      // فلترة الطابعات المعروفة (HP P2035 وغيرها)
      final filteredPrinters = availablePrinters.where((printer) {
        final vendorId = printer['vendorId'] ?? 0;
        final productId = printer['productId'] ?? 0;
        
        // HP LaserJet P2035
        if (vendorId == 0x03F0 && productId == 0x5D17) return true;
        
        // طابعات أخرى معروفة
        if (vendorId == 0x03F0) return true; // HP
        if (vendorId == 0x04E8) return true; // Samsung
        if (vendorId == 0x04F9) return true; // Brother
        
        // عرض جميع الأجهزة إذا لم توجد طابعات معروفة
        return availablePrinters.length <= 3;
      }).toList();
      
      // إضافة طابعة PDF محاكاة في بداية القائمة
      final pdfPrinter = {
        'deviceName': 'PDF_PRINTER_SIMULATED',
        'vendorId': 0x9999,
        'productId': 0x9999,
        'productName': 'طابعة PDF (محاكاة)',
      };
      filteredPrinters.insert(0, pdfPrinter);
      
      if (filteredPrinters.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('لا توجد طابعات متصلة. يرجى توصيل الطابعة أولاً'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      // تحديث مؤشر التحميل
      if (mounted) {
        Navigator.of(context).pop();
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => const AlertDialog(
            content: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(width: 16),
                Text('جاري اختيار الطابعة...'),
              ],
            ),
          ),
        );
      }

      // عرض قائمة الطابعات للاختيار
      if (mounted) {
        final selectedPrinter = await showDialog<Map<String, dynamic>>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.print, color: Color(0xFF8B4513)),
                SizedBox(width: 8),
                Text('اختيار الطابعة'),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: filteredPrinters.length,
                itemBuilder: (context, index) {
                  final printer = filteredPrinters[index];
                  final vendorId = printer['vendorId'] ?? 0;
                  final productId = printer['productId'] ?? 0;
                  
                  // استخدام نفس منطق صفحة الاختبار
                  final displayName = _getDisplayName(printer);
                  
                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    child: ListTile(
                      leading: const Icon(Icons.print, color: Color(0xFF8B4513)),
                      title: Text(
                        displayName,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        'VID: $vendorId | PID: $productId',
                        style: TextStyle(color: Colors.grey[600]),
                      ),
                      onTap: () => Navigator.of(context).pop(printer),
                    ),
                  );
                },
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('إلغاء'),
              ),
            ],
          ),
        );

        if (selectedPrinter == null) return;

        // تحديث مؤشر التحميل
        if (mounted) {
          Navigator.of(context).pop();
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (context) => const AlertDialog(
              content: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(width: 16),
                  Text('جاري الطباعة...'),
                ],
              ),
            ),
          );
        }

        // طلب الإذن والاتصال بالطابعة
        final vendorId = selectedPrinter['vendorId'] as int;
        final productId = selectedPrinter['productId'] as int;
        final deviceName = _getDisplayName(selectedPrinter); // استخدام الاسم الصحيح بدلاً من مسار الجهاز
        
        // معالجة خاصة لطابعة PDF المحاكاة
        if (vendorId == 0x9999 && productId == 0x9999) {
          // إنشاء PDF للتقرير
          Uint8List pdfBytes;
          try {
            final reportData = await buildReport67Data(
              report67Id: report['id'],
              collectorName: 'اسم المتحصل',
              dateText: DateFormat('dd/MM/yyyy م').format(DateTime.parse(report['created_at'])),
            );

            pdfBytes = await buildReport67Pdf(reportData);
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('خطأ في إنشاء التقرير: $e'),
                  backgroundColor: Colors.red,
                ),
              );
            }
            return;
          }

          // محاكاة الطباعة
          await Future.delayed(const Duration(seconds: 2));
          
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('✅ تمت محاكاة طباعة PDF بنجاح!\n📄 حجم الملف: ${(pdfBytes.length / 1024).toStringAsFixed(1)} KB'),
                backgroundColor: const Color(0xFF8B4513),
                duration: const Duration(seconds: 4),
              ),
            );
          }
          return;
        }
        
        // طلب الإذن
        final hasPermission = await UsbP2035.requestPermission(vendorId, productId);
        if (!hasPermission) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('تم رفض إذن الوصول للطابعة'),
                backgroundColor: Colors.red,
              ),
            );
          }
          return;
        }

        // الاتصال بالطابعة
        final connected = await UsbP2035.connect(vendorId, productId);
        if (!connected) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('فشل في الاتصال بالطابعة'),
                backgroundColor: Colors.red,
              ),
            );
          }
          return;
        }

        // إنشاء PDF للتقرير مع معالجة الأخطاء
        Uint8List pdfBytes;
        try {
          final reportData = await buildReport67Data(
            report67Id: report['id'],
            collectorName: 'اسم المتحصل', // يمكن جعله قابل للتخصيص
            dateText: DateFormat('dd/MM/yyyy م').format(DateTime.parse(report['created_at'])),
          );

          pdfBytes = await buildReport67Pdf(reportData);
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('خطأ في إنشاء التقرير: $e'),
                backgroundColor: Colors.red,
              ),
            );
          }
          return;
        }

        // طباعة PDF على الطابعة المختارة بدون مهلة قاسية للتقارير الكبيرة
        final printed = await UsbP2035.printPdf(pdfBytes);
        
        if (mounted) {
          if (printed) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('تم إرسال التقرير للطابعة: $deviceName'),
                backgroundColor: const Color(0xFF8B4513),
              ),
            );
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('فشل في الطباعة على الطابعة: $deviceName\n\nتحقق من:\n• اتصال USB\n• إعدادات الطابعة\n• لوجات النظام'),
                backgroundColor: Colors.red,
                duration: const Duration(seconds: 8),
              ),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('خطأ في الطباعة: $e\n\nتحقق من:\n• اتصال USB OTG\n• إعدادات الطابعة\n• لوجات النظام (UsbP2035)'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 10),
          ),
        );
      }
    } finally {
      // إغلاق مؤشر التحميل
      if (mounted) {
        Navigator.of(context).pop();
      }
    }
  }

  Future<void> _showPdfPreview(Map<String, dynamic> report, dynamic reportDetails, dynamic feeDetails) async {
    // إظهار مؤشر التحميل
    if (mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const AlertDialog(
          content: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(width: 16),
              Text('جاري إنشاء التقرير...'),
            ],
          ),
        ),
      );
    }

    try {
      // إنشاء PDF للتقرير
      final reportData = await buildReport67Data(
        report67Id: report['id'],
        collectorName: 'اسم المتحصل', // يمكن جعله قابل للتخصيص
        dateText: DateFormat('dd/MM/yyyy م').format(DateTime.parse(report['created_at'])),
      );

      final pdfBytes = await buildReport67Pdf(reportData);

      // إغلاق مؤشر التحميل
      if (mounted) {
        Navigator.of(context).pop();
      }

      // الانتقال إلى صفحة المعاينة
      if (mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => PdfPreviewScreen(
              pdfBytes: pdfBytes,
              reportTitle: 'تقرير 67',
              reportNumber: report['report_number'],
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop(); // إغلاق مؤشر التحميل
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('خطأ في إنشاء التقرير: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  String _getDisplayName(Map<String, dynamic> device) {
    // استخدام displayName من Android إذا كان متوفراً
    if (device['displayName'] != null) {
      return device['displayName'] as String;
    }
    
    final productName = device['productName'] ?? device['deviceName'] ?? 'جهاز غير معروف';
    final vendorId = device['vendorId'] ?? 0;
    final productId = device['productId'] ?? 0;
    
    // طابعة PDF محاكاة
    if (vendorId == 0x9999 && productId == 0x9999) {
      return 'طابعة PDF (محاكاة)';
    }
    
    // تحسين اسم الطابعة
    if (vendorId == 0x03F0 && productId == 0x5D17) {
      return 'HP LaserJet P2035';
    } else if (vendorId == 0x03F0) {
      return 'HP $productName';
    } else if (vendorId == 0x04E8) {
      return 'Samsung $productName';
    } else if (vendorId == 0x04F9) {
      return 'Brother $productName';
    }
    
    return productName;
  }

  Future<void> _printReportSimple(Map<String, dynamic> report, dynamic reportDetails, dynamic feeDetails) async {
    // إظهار مؤشر التحميل
    if (mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const AlertDialog(
          content: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(width: 16),
              Text('جاري الطباعة البسيطة...'),
            ],
          ),
        ),
      );
    }

    try {
      // الحصول على الطابعات المتاحة
      final availablePrinters = await UsbP2035.getAvailablePrinters();
      
      // فلترة الطابعات المعروفة (HP P2035 وغيرها)
      final filteredPrinters = availablePrinters.where((printer) {
        final vendorId = printer['vendorId'] ?? 0;
        final productId = printer['productId'] ?? 0;
        
        // HP LaserJet P2035
        if (vendorId == 0x03F0 && productId == 0x5D17) return true;
        
        // طابعات أخرى معروفة
        if (vendorId == 0x03F0) return true; // HP
        if (vendorId == 0x04E8) return true; // Samsung
        if (vendorId == 0x04F9) return true; // Brother
        
        // عرض جميع الأجهزة إذا لم توجد طابعات معروفة
        return availablePrinters.length <= 3;
      }).toList();
      
      // إضافة طابعة PDF محاكاة في بداية القائمة
      final pdfPrinter = {
        'deviceName': 'PDF_PRINTER_SIMULATED',
        'vendorId': 0x9999,
        'productId': 0x9999,
        'productName': 'طابعة PDF (محاكاة)',
      };
      filteredPrinters.insert(0, pdfPrinter);
      
      if (filteredPrinters.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('لا توجد طابعات متصلة. يرجى توصيل الطابعة أولاً'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      // عرض قائمة الطابعات للاختيار
      if (mounted) {
        final selectedPrinter = await showDialog<Map<String, dynamic>>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.print, color: Color(0xFF8B4513)),
                SizedBox(width: 8),
                Text('اختيار الطابعة'),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: filteredPrinters.length,
                itemBuilder: (context, index) {
                  final printer = filteredPrinters[index];
                  final vendorId = printer['vendorId'] ?? 0;
                  final productId = printer['productId'] ?? 0;
                  
                  // استخدام نفس منطق صفحة الاختبار
                  final displayName = _getDisplayName(printer);
                  
                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    child: ListTile(
                      leading: const Icon(Icons.print, color: Color(0xFF8B4513)),
                      title: Text(
                        displayName,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        'VID: $vendorId | PID: $productId',
                        style: TextStyle(color: Colors.grey[600]),
                      ),
                      onTap: () => Navigator.of(context).pop(printer),
                    ),
                  );
                },
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('إلغاء'),
              ),
            ],
          ),
        );

        if (selectedPrinter == null) return;

        // طلب الإذن والاتصال بالطابعة
        final vendorId = selectedPrinter['vendorId'] as int;
        final productId = selectedPrinter['productId'] as int;
        final deviceName = selectedPrinter['deviceName'] as String;
        
        // طلب الإذن
        final hasPermission = await UsbP2035.requestPermission(vendorId, productId);
        if (!hasPermission) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('تم رفض إذن الوصول للطابعة'),
                backgroundColor: Colors.red,
              ),
            );
          }
          return;
        }

        // الاتصال بالطابعة
        final connected = await UsbP2035.connect(vendorId, productId);
        if (!connected) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('فشل في الاتصال بالطابعة'),
                backgroundColor: Colors.red,
              ),
            );
          }
          return;
        }

        // إنشاء PDF للتقرير مع معالجة الأخطاء
        Uint8List pdfBytes;
        try {
          final reportData = await buildReport67Data(
            report67Id: report['id'],
            collectorName: 'اسم المتحصل', // يمكن جعله قابل للتخصيص
            dateText: DateFormat('dd/MM/yyyy م').format(DateTime.parse(report['created_at'])),
          );

          pdfBytes = await buildReport67Pdf(reportData);
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('خطأ في إنشاء التقرير: $e'),
                backgroundColor: Colors.red,
              ),
            );
          }
          return;
        }

        // طباعة التقرير على الطابعة المختارة (النظام الجديد - PDF Raster)
        print('🖨️ بدء طباعة التقرير PDF: VID=$vendorId, PID=$productId');
        print('📊 حجم PDF: ${pdfBytes.length} بايت');
        
        bool printed = false;
        try {
          // المحاولة الأولى: النظام الجديد (PDF Raster)
          printed = await UsbP2035.printReport67OnPrinter(
            vendorId, 
            productId, 
            pdfBytes,  // تمرير PDF bytes بدلاً من البيانات النصية
          );
          
          if (!printed) {
            print('⚠️ فشل النظام الجديد، جاري المحاولة بالنظام القديم...');
            
            // المحاولة الثانية: النظام القديم (PCL Text)
            printed = await UsbP2035.printPdf(pdfBytes);
          }
        } catch (e) {
          print('❌ خطأ في الطباعة: $e');
          printed = false;
        }
        
        if (mounted) {
          if (printed) {
            print('✅ تمت الطباعة بنجاح!');
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('تم إرسال التقرير للطابعة: $deviceName'),
                backgroundColor: const Color(0xFF8B4513),
              ),
            );
          } else {
            print('❌ فشلت الطباعة');
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('فشل في الطباعة على الطابعة: $deviceName - تحقق من اللوج للحصول على التفاصيل'),
                backgroundColor: Colors.red,
                duration: Duration(seconds: 5),
              ),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('خطأ في الطباعة: $e\n\nتحقق من:\n• اتصال USB OTG\n• إعدادات الطابعة\n• لوجات النظام (UsbP2035)'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 10),
          ),
        );
      }
    } finally {
      // إغلاق مؤشر التحميل
      if (mounted) {
        Navigator.of(context).pop();
      }
    }
  }

  Future<void> _undoApproveReport(int reportId, int reportNumber) async {
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.warning, color: Colors.red),
              SizedBox(width: 8),
              Text(
                'إلغاء اعتماد التقرير',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          content: Text(
            'هل أنت متأكد من إلغاء اعتماد تقرير 67 رقم $reportNumber؟\n\nسيتم إرجاع جميع الإيصالات إلى الشاشة الرئيسية.',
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
                backgroundColor: Colors.red,
              ),
              child: const Text('إلغاء الاعتماد'),
            ),
          ],
        ),
      );

      if (confirmed == true) {
        await DatabaseHelper.instance.undoApproveReport67(reportId);
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('تم إلغاء اعتماد تقرير 67 رقم $reportNumber'),
              backgroundColor: const Color(0xFF8B4513),
            ),
          );
          
          _refreshReports();
          
          // تحديث الشاشة الرئيسية
          if (widget.onDataChanged != null) {
            widget.onDataChanged!();
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('خطأ في إلغاء الاعتماد: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}
