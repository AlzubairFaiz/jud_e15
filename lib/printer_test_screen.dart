import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class PrinterTestScreen extends StatefulWidget {
  const PrinterTestScreen({Key? key}) : super(key: key);

  @override
  State<PrinterTestScreen> createState() => _PrinterTestScreenState();
}

class _PrinterTestScreenState extends State<PrinterTestScreen> {
  static const _ch = MethodChannel('usb_p2035');
  
  List<Map<String, dynamic>> devices = [];
  bool isLoading = false;
  String status = 'جاهز للاختبار';
  String? selectedDeviceId;

  @override
  void initState() {
    super.initState();
    _loadDevices();
  }

  String _getDisplayName(Map<String, dynamic> device) {
    final productName = device['productName'] ?? device['deviceName'] ?? 'جهاز غير معروف';
    final vendorId = device['vendorId'] ?? 0;
    final productId = device['productId'] ?? 0;
    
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

  Future<void> _loadDevices() async {
    setState(() {
      isLoading = true;
      status = 'جاري تحميل الأجهزة...';
    });

    try {
      final deviceList = await _ch.invokeMethod('listDevices');
      setState(() {
        devices = (deviceList as List).cast<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        status = 'تم العثور على ${devices.length} جهاز';
      });
    } catch (e) {
      setState(() {
        status = 'خطأ في تحميل الأجهزة: $e';
        devices = []; // تأكد من أن القائمة فارغة في حالة الخطأ
      });
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> testPrinter() async {
    if (devices.isEmpty) {
      setState(() {
        status = '🚫 لا توجد طابعة USB متصلة';
      });
      return;
    }

    final dev = devices.first;
    setState(() {
      isLoading = true;
      status = '🔍 اختبار الطابعة: ${dev['productName'] ?? 'غير معروف'}';
    });

    try {
      // طلب إذن USB
      setState(() {
        status = '📋 طلب إذن USB...';
      });
      
      final granted = await _ch.invokeMethod('requestPermission', {
        'vendorId': dev['vendorId'],
        'productId': dev['productId'],
      });
      
      if (granted != true) {
        setState(() {
          status = '⚠️ لم يتم منح إذن USB';
        });
        return;
      }

      // الاتصال بالجهاز
      setState(() {
        status = '🔌 الاتصال بالطابعة...';
      });
      
      final connected = await _ch.invokeMethod('connect', {
        'vendorId': dev['vendorId'],
        'productId': dev['productId'],
      });
      
      if (connected != true) {
        setState(() {
          status = '❌ فشل الاتصال بالطابعة';
        });
        return;
      }

      // اختبار اتصال PJL/PCL
      setState(() {
        status = '🧩 اختبار PJL/PCL...';
      });
      
      final probe = await _ch.invokeMethod('probePjl');
      
      if (probe != true) {
        setState(() {
          status = '⚠️ اختبار PJL/PCL فشل — تحقق من الكابل أو الواجهة';
        });
        return;
      }

      // طباعة صفحة اختبار بسيطة
      setState(() {
        status = '🖨️ طباعة صفحة اختبار...';
      });
      
      final ok = await _ch.invokeMethod('printTestPage');
      
      if (ok == true) {
        setState(() {
          status = '✅ تمت الطباعة بنجاح!';
        });
      } else {
        setState(() {
          status = '❌ فشلت الطباعة';
        });
      }
      
    } catch (e) {
      setState(() {
        status = '🔥 خطأ أثناء الطباعة: $e';
      });
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }

  // اختبار طابعة PDF (محاكاة)
  Future<void> testPdfPrinter() async {
    setState(() {
      isLoading = true;
      status = '🔍 اختبار طابعة PDF المحاكاة...';
    });

    try {
      // محاكاة إنشاء صفحة اختبار PDF
      setState(() {
        status = '📄 إنشاء صفحة اختبار PDF...';
      });
      
      // انتظار قصير لمحاكاة المعالجة
      await Future.delayed(const Duration(seconds: 1));
      
      setState(() {
        status = '🖨️ محاكاة طباعة PDF...';
      });
      
      // انتظار قصير لمحاكاة الطباعة
      await Future.delayed(const Duration(seconds: 2));
      
      setState(() {
        status = '✅ تمت محاكاة طباعة PDF بنجاح!\n\n📋 ملاحظة: هذا اختبار محاكاة لطابعة PDF\n🔄 النظام جاهز للطباعة الحقيقية';
      });
      
    } catch (e) {
      setState(() {
        status = '🔥 خطأ أثناء محاكاة الطباعة: $e';
      });
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('اختبار الطابعة USB'),
        backgroundColor: Colors.blue[700],
        foregroundColor: Colors.white,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.blue[50]!,
              Colors.white,
            ],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // بطاقة حالة الطابعة
              Card(
                elevation: 4,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.print,
                            color: Colors.blue[700],
                            size: 28,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'حالة الطابعة',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.blue[700],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        status,
                        style: const TextStyle(
                          fontSize: 16,
                          height: 1.4,
                        ),
                      ),
                      if (isLoading) ...[
                        const SizedBox(height: 12),
                        const LinearProgressIndicator(),
                      ],
                    ],
                  ),
                ),
              ),
              
              const SizedBox(height: 20),
              
              // قائمة الأجهزة المتصلة
              if (devices.isNotEmpty) ...[
                Text(
                  'الأجهزة المتصلة:',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[700],
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView.builder(
                    itemCount: devices.length,
                    itemBuilder: (context, index) {
                      final device = devices[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: Icon(
                            Icons.usb,
                            color: Colors.green[600],
                          ),
                          title: Text(
                            _getDisplayName(device),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            'VID: ${device['vendorId']} | PID: ${device['productId']}',
                            style: TextStyle(color: Colors.grey[600]),
                          ),
                          trailing: Radio<String>(
                            value: device['deviceName'],
                            groupValue: selectedDeviceId,
                            onChanged: (value) {
                              setState(() {
                                selectedDeviceId = value;
                              });
                            },
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
              
              const SizedBox(height: 20),
              
              // أزرار التحكم
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: isLoading ? null : _loadDevices,
                      icon: const Icon(Icons.refresh),
                      label: const Text('تحديث الأجهزة'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green[600],
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: isLoading ? null : testPrinter,
                      icon: const Icon(Icons.print),
                      label: const Text('اختبار الطباعة'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue[600],
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ],
              ),
              
              const SizedBox(height: 12),
              
              // زر اختبار PDF
              ElevatedButton.icon(
                onPressed: isLoading ? null : testPdfPrinter,
                icon: const Icon(Icons.picture_as_pdf),
                label: const Text('اختبار طابعة PDF'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.purple[600],
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
              
              const SizedBox(height: 12),
              
              // زر العودة
              ElevatedButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back),
                label: const Text('العودة'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.grey[600],
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
