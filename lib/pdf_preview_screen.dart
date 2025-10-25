import 'package:flutter/material.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:typed_data';
import 'dart:io';
import 'usb_p2035.dart';
import 'dart:async';

class PdfPreviewScreen extends StatefulWidget {
  final Uint8List pdfBytes;
  final String reportTitle;
  final int reportNumber;

  const PdfPreviewScreen({
    super.key,
    required this.pdfBytes,
    required this.reportTitle,
    required this.reportNumber,
  });

  @override
  State<PdfPreviewScreen> createState() => _PdfPreviewScreenState();
}

class _PdfPreviewScreenState extends State<PdfPreviewScreen> {
  File? _tempFile;
  bool _isLoading = true;
  String? _errorMessage;
  int _currentPage = 0;
  int _totalPages = 0;
  bool _isReady = false;

  @override
  void initState() {
    super.initState();
    _createTempFile();
  }

  Future<void> _createTempFile() async {
    try {
      final tempDir = await getTemporaryDirectory();
      final tempFile = File('${tempDir.path}/report_67_${widget.reportNumber}.pdf');
      await tempFile.writeAsBytes(widget.pdfBytes);
      
      if (mounted) {
        setState(() {
          _tempFile = tempFile;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'خطأ في إنشاء ملف PDF: $e';
          _isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    // حذف الملف المؤقت عند إغلاق الصفحة
    if (_tempFile != null && _tempFile!.existsSync()) {
      _tempFile!.deleteSync();
    }
    super.dispose();
  }

  Future<void> _printPdfDirect() async {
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
              Text('جاري الطباعة المباشرة...'),
            ],
          ),
        ),
      );
    }

    try {
      // الحصول على الطابعات المتاحة
      final availablePrinters = await UsbP2035.getAvailablePrinters();
      
      if (availablePrinters.isEmpty) {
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

      // استخدام أول طابعة متاحة للطباعة المباشرة
      final printer = availablePrinters.first;
      final vendorId = printer['vendorId'] as int;
      final productId = printer['productId'] as int;
      final deviceName = printer['deviceName'] as String;
      
      // طلب الإذن والاتصال بالطابعة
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

      // طباعة PDF مباشرة
      final printed = await UsbP2035.printPdf(widget.pdfBytes).timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw TimeoutException('انتهت مهلة الطباعة', const Duration(seconds: 30));
        },
      );
      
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
              content: Text('فشل في الطباعة على الطابعة: $deviceName'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('خطأ في الطباعة المباشرة: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        Navigator.of(context).pop();
      }
    }
  }

  Future<void> _printPdfWithPrinterSelection() async {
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
              Text('جاري اختيار الطابعة...'),
            ],
          ),
        ),
      );
    }

    try {
      // الحصول على الطابعات المتاحة
      final availablePrinters = await UsbP2035.getAvailablePrinters();
      
      if (availablePrinters.isEmpty) {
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

      // إغلاق مؤشر التحميل
      if (mounted) {
        Navigator.of(context).pop();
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
                itemCount: availablePrinters.length,
                itemBuilder: (context, index) {
                  final printer = availablePrinters[index];
                  final deviceName = printer['deviceName'] ?? 'جهاز غير معروف';
                  final vendorId = printer['vendorId'] ?? 0;
                  final productId = printer['productId'] ?? 0;
                  
                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    child: ListTile(
                      leading: const Icon(Icons.print, color: Color(0xFF8B4513)),
                      title: Text(deviceName),
                      subtitle: Text('VID: $vendorId, PID: $productId'),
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

        // طباعة PDF على الطابعة المختارة
        final printed = await UsbP2035.printPdf(widget.pdfBytes).timeout(
          const Duration(seconds: 30),
          onTimeout: () {
            throw TimeoutException('انتهت مهلة الطباعة', const Duration(seconds: 30));
          },
        );
        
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
                content: Text('فشل في الطباعة على الطابعة: $deviceName'),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('خطأ في الطباعة: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        Navigator.of(context).pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.picture_as_pdf, color: Colors.white),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'معاينة ${widget.reportTitle} - رقم ${widget.reportNumber}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF8B4513),
        elevation: 0,
        actions: [
          // معلومات الصفحة
          if (_isReady)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                'صفحة $_currentPage من $_totalPages',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          // شريط التحكم العلوي
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black12,
                  blurRadius: 4,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ElevatedButton.icon(
                  onPressed: _isReady ? _printPdfDirect : null,
                  icon: const Icon(Icons.print),
                  label: const Text('طباعة مباشرة'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF8B4513),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _isReady ? _printPdfWithPrinterSelection : null,
                  icon: const Icon(Icons.print_outlined),
                  label: const Text('اختيار طابعة'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2E7D32),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                  label: const Text('إغلاق'),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.grey[600],
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                ),
              ],
            ),
          ),
          // محتوى PDF
          Expanded(
            child: _buildPdfContent(),
          ),
        ],
      ),
    );
  }

  Widget _buildPdfContent() {
    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF8B4513)),
            ),
            SizedBox(height: 16),
            Text(
              'جاري تحميل التقرير...',
              style: TextStyle(
                fontSize: 16,
                color: Color(0xFF8B4513),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline,
              size: 64,
              color: Colors.red,
            ),
            const SizedBox(height: 16),
            Text(
              'خطأ في تحميل التقرير',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.red,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () {
                setState(() {
                  _isLoading = true;
                  _errorMessage = null;
                });
                _createTempFile();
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
    }

    if (_tempFile == null) {
      return const Center(
        child: Text(
          'لم يتم العثور على ملف PDF',
          style: TextStyle(
            fontSize: 16,
            color: Colors.grey,
          ),
        ),
      );
    }

    return PDFView(
      filePath: _tempFile!.path,
      enableSwipe: true,
      swipeHorizontal: false,
      autoSpacing: false,
      pageFling: true,
      pageSnap: true,
      onRender: (pages) {
        if (mounted) {
          setState(() {
            _totalPages = pages ?? 0;
            _isReady = true;
          });
        }
      },
      onViewCreated: (PDFViewController pdfViewController) {
        // يمكن إضافة تحكم إضافي هنا
      },
      onPageChanged: (int? page, int? total) {
        if (mounted) {
          setState(() {
            _currentPage = (page ?? 0) + 1;
            _totalPages = total ?? 0;
          });
        }
      },
      onError: (error) {
        if (mounted) {
          setState(() {
            _errorMessage = 'خطأ في عرض PDF: $error';
          });
        }
      },
      onPageError: (page, error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('خطأ في الصفحة $page: $error'),
              backgroundColor: Colors.red,
            ),
          );
        }
      },
    );
  }
}
