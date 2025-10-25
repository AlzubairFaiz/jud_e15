import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:usb_serial/usb_serial.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:android_intent_plus/android_intent.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'usb_p2035.dart';
import 'package:flutter/services.dart';

class PrinterSetupScreen extends StatefulWidget {
  const PrinterSetupScreen({super.key});

  @override
  State<PrinterSetupScreen> createState() => _PrinterSetupScreenState();
}

class _PrinterSetupScreenState extends State<PrinterSetupScreen> {
  String? _selectedPrinter;
  final TextEditingController _printerNameController = TextEditingController();
  bool _isLoading = false;
  bool _isScanning = false;
  List<UsbDevice> _usbDevices = [];
  List<Map<String, dynamic>> _detectedPrinters = []; // تغيير إلى Map لاحتواء VID/PID

  @override
  void initState() {
    super.initState();
    _loadSavedPrinter();
  }

  @override
  void dispose() {
    _printerNameController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedPrinter() async {
    final prefs = await SharedPreferences.getInstance();
    final savedPrinter = prefs.getString('selected_printer');
    setState(() {
      _selectedPrinter = savedPrinter;
    });
    if (savedPrinter != null) {
      _printerNameController.text = savedPrinter;
    }
  }

  Future<void> _scanForPrintersNew() async {
    try {
      setState(() {
        _isScanning = true;
        _detectedPrinters.clear();
      });

      // استخدام UsbP2035 الجديد
      final devices = await UsbP2035.listDevices();
      
      print('تم العثور على ${devices.length} جهاز USB');
      
      List<Map<String, dynamic>> printers = [];
      for (var device in devices) {
        final vendorId = device['vendorId'] as int;
        final productId = device['productId'] as int;
        final productName = device['productName'] as String?;
        final deviceName = device['deviceName'] as String?;
        
        print('جهاز: VID=$vendorId, PID=$productId, Name=$deviceName, Product=$productName');
        
        // تحديد اسم العرض
        String displayName;
        if (vendorId == 0x03F0) {
          List<int> hpLaserJetP2035Ids = [0x5D17]; // PID الصحيح للطابعة HP LaserJet P2035
          if (hpLaserJetP2035Ids.contains(productId)) {
            displayName = productName ?? 'HP LaserJet P2035';
            print('تم اكتشاف HP LaserJet P2035: $displayName (VID=$vendorId, PID=$productId)');
          } else {
            displayName = productName ?? 'HP Printer';
          }
        } else {
          String manufacturer = _getManufacturerName(vendorId);
          displayName = productName ?? '$manufacturer Printer';
        }
        
        printers.add({
          'display': displayName,
          'vendorId': vendorId,
          'productId': productId,
          'deviceName': deviceName,
          'productName': productName,
        });
        
        print('تم اكتشاف طابعة: $displayName');
      }
      
      setState(() {
        _detectedPrinters = printers;
        _isScanning = false;
      });
      
      print('إجمالي الطابعات المكتشفة: ${printers.length}');
      
    } catch (e) {
      setState(() {
        _isScanning = false;
      });
      
      print('خطأ في المسح: $e');
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('خطأ في البحث عن الطابعات: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _connectAndTestPrinterById(int vendorId, int productId, String displayName) async {
    try {
      setState(() {
        _isLoading = true;
      });

      print('محاولة الاتصال بالطابعة: $displayName (VID=$vendorId, PID=$productId)');
      
      // طلب الإذن
      final granted = await UsbP2035.requestPermission(vendorId, productId);
      if (!granted) {
        throw Exception('تم رفض الإذن للوصول إلى الطابعة');
      }
      
      print('تم منح الإذن، محاولة الاتصال...');
      
      // الاتصال
      final connected = await UsbP2035.connect(vendorId, productId);
      if (!connected) {
        throw Exception('فشل في الاتصال بالطابعة. تأكد من أن الطابعة متصلة ومشغلة');
      }
      
      print('تم الاتصال بنجاح، محاولة الطباعة...');
      
      // طباعة صفحة اختبار
      final printed = await UsbP2035.printTestPage();
      if (!printed) {
        throw Exception('فشل في الطباعة. تحقق من حالة الطابعة');
      }
      
      print('تمت الطباعة بنجاح!');
      
      // حفظ الطابعة
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('selected_printer', displayName);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تم الاتصال بالطابعة "$displayName" وطباعة صفحة اختبار بنجاح! ✅'),
            backgroundColor: const Color(0xFF8B4513),
            duration: const Duration(seconds: 5),
          ),
        );
      }
      
    } catch (e) {
      print('خطأ في الاتصال: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('خطأ: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _connectAndTestPrinter(String printerName) async {
    try {
      setState(() {
        _isLoading = true;
      });

      // البحث عن الجهاز المناسب
      final devices = await UsbP2035.listDevices();
      Map<String, dynamic>? targetDevice;
      
      print('البحث عن الطابعة: $printerName');
      print('الأجهزة المتاحة: ${devices.length}');
      
      for (var device in devices) {
        final vendorId = device['vendorId'] as int;
        final productId = device['productId'] as int;
        final deviceName = device['deviceName'] as String?;
        final productName = device['productName'] as String?;
        
        print('فحص جهاز: VID=$vendorId, PID=$productId, Name=$deviceName, Product=$productName');
        
        if (printerName == 'HP LaserJet P2035' || printerName == 'LaserJet P2035') {
          List<int> hpLaserJetP2035Ids = [0x5D17]; // PID الصحيح للطابعة HP LaserJet P2035
          if (vendorId == 0x03F0 && hpLaserJetP2035Ids.contains(productId)) {
            targetDevice = device;
            print('تم العثور على HP LaserJet P2035 (VID=$vendorId, PID=$productId)');
            break;
          }
        } else {
          // للطابعات الأخرى، نبحث عن مطابقة الاسم
          String manufacturer = _getManufacturerName(vendorId);
          String expectedName = productName ?? '$manufacturer Printer';
          
          // مطابقة دقيقة أو مطابقة جزئية
          if (expectedName == printerName || 
              expectedName.toLowerCase().contains(printerName.toLowerCase()) ||
              printerName.toLowerCase().contains(expectedName.toLowerCase())) {
            targetDevice = device;
            print('تم العثور على طابعة مطابقة: $expectedName');
            break;
          }
        }
      }
      
      if (targetDevice == null) {
        print('لم يتم العثور على الطابعة المطلوبة');
        print('الطابعات المتاحة: ${devices.map((d) => d['productName'] ?? 'Unknown').join(', ')}');
        throw Exception('الطابعة "$printerName" غير موجودة في الأجهزة المتصلة');
      }
      
      final vendorId = targetDevice['vendorId'] as int;
      final productId = targetDevice['productId'] as int;
      
      print('محاولة الاتصال بـ: VID=$vendorId, PID=$productId');
      
      // طلب الإذن
      final granted = await UsbP2035.requestPermission(vendorId, productId);
      if (!granted) {
        throw Exception('تم رفض الإذن للوصول إلى الطابعة');
      }
      
      print('تم منح الإذن، محاولة الاتصال...');
      
      // الاتصال
      final connected = await UsbP2035.connect(vendorId, productId);
      if (!connected) {
        throw Exception('فشل في الاتصال بالطابعة. تأكد من أن الطابعة متصلة ومشغلة');
      }
      
      print('تم الاتصال بنجاح، محاولة الطباعة...');
      
      // طباعة صفحة اختبار
      final printed = await UsbP2035.printTestPage();
      if (!printed) {
        throw Exception('فشل في الطباعة. تحقق من حالة الطابعة');
      }
      
      print('تمت الطباعة بنجاح!');
      
      // حفظ الطابعة
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('selected_printer', printerName);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تم الاتصال بالطابعة "$printerName" وطباعة صفحة اختبار بنجاح!'),
            backgroundColor: const Color(0xFF8B4513),
            duration: const Duration(seconds: 5),
          ),
        );
      }
      
    } catch (e) {
      print('خطأ في الاتصال: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('خطأ: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  bool _isPrinterDevice(UsbDevice device) {
    // معرفات المنتج الشائعة للطابعات (محدثة وموسعة)
    Map<int, List<int>> printerVendorIds = {
      0x03F0: [ // HP
        0x201D, 0x201E, 0x201F, // LaserJet P2035
        0x201A, 0x201B, 0x201C, // LaserJet P2015
        0x2014, 0x2015, 0x2016, // LaserJet P1102
        0x2017, 0x2018, 0x2019, // LaserJet P1102w
        0x2011, 0x2012, 0x2013, // LaserJet P1005
        0x200E, 0x200F, 0x2010, // LaserJet P1006
        0x200B, 0x200C, 0x200D, // LaserJet P1007
        0x2008, 0x2009, 0x200A, // LaserJet P1008
        0x2005, 0x2006, 0x2007, // LaserJet P1505
        0x2002, 0x2003, 0x2004, // LaserJet P1505n
        0x1FFF, 0x2000, 0x2001, // LaserJet P2035n
      ],
      0x04A9: [ // Canon
        0x1900, 0x1901, 0x1902, // PIXMA series
        0x1903, 0x1904, 0x1905, // LBP series
        0x1906, 0x1907, 0x1908, // i-SENSYS series
      ],
      0x04E8: [ // Samsung
        0x3400, 0x3401, 0x3402, // ML series
        0x3403, 0x3404, 0x3405, // CLP series
        0x3406, 0x3407, 0x3408, // SCX series
      ],
      0x04F9: [ // Brother
        0x2000, 0x2001, 0x2002, // HL series
        0x2003, 0x2004, 0x2005, // MFC series
        0x2006, 0x2007, 0x2008, // DCP series
      ],
      0x03EB: [ // Atmel (بعض الطابعات)
        0x2000, 0x2001, 0x2002,
      ],
      0x04B8: [ // Epson
        0x0001, 0x0002, 0x0003, // Stylus series
        0x0004, 0x0005, 0x0006, // WorkForce series
      ],
      0x04B3: [ // Lexmark
        0x3000, 0x3001, 0x3002, // Laser series
        0x3003, 0x3004, 0x3005, // Inkjet series
      ],
    };
    
    if (device.vid != null && device.pid != null) {
      // التحقق من معرفات الطابعات المعروفة
      if (printerVendorIds.containsKey(device.vid)) {
        List<int> productIds = printerVendorIds[device.vid]!;
        if (productIds.contains(device.pid)) {
          return true;
        }
      }
      
      // التحقق من الطابعات العامة بناءً على معرفات المنتج الشائعة
      List<int> commonPrinterPids = [
        0x2000, 0x2001, 0x2002, 0x2003, 0x2004, 0x2005,
        0x3000, 0x3001, 0x3002, 0x3003, 0x3004, 0x3005,
        0x4000, 0x4001, 0x4002, 0x4003, 0x4004, 0x4005,
      ];
      
      if (commonPrinterPids.contains(device.pid)) {
        return true;
      }
    }
    
    return false;
  }

  String _getPrinterName(UsbDevice device) {
    // معرفات الطابعات المعروفة مع أسمائها
    Map<String, Map<int, List<int>>> knownPrinters = {
      'HP LaserJet P2035': {0x03F0: [0x201D, 0x201E, 0x201F]},
      'HP LaserJet P2015': {0x03F0: [0x201A, 0x201B, 0x201C]},
      'HP LaserJet P1102': {0x03F0: [0x2014, 0x2015, 0x2016]},
      'HP LaserJet P1102w': {0x03F0: [0x2017, 0x2018, 0x2019]},
      'HP LaserJet P1005': {0x03F0: [0x2011, 0x2012, 0x2013]},
      'HP LaserJet P1006': {0x03F0: [0x200E, 0x200F, 0x2010]},
      'HP LaserJet P1007': {0x03F0: [0x200B, 0x200C, 0x200D]},
      'HP LaserJet P1008': {0x03F0: [0x2008, 0x2009, 0x200A]},
      'HP LaserJet P1505': {0x03F0: [0x2005, 0x2006, 0x2007]},
      'HP LaserJet P1505n': {0x03F0: [0x2002, 0x2003, 0x2004]},
      'HP LaserJet P2035n': {0x03F0: [0x1FFF, 0x2000, 0x2001]},
      'Canon PIXMA': {0x04A9: [0x1900, 0x1901, 0x1902]},
      'Canon LBP': {0x04A9: [0x1903, 0x1904, 0x1905]},
      'Canon i-SENSYS': {0x04A9: [0x1906, 0x1907, 0x1908]},
      'Samsung ML': {0x04E8: [0x3400, 0x3401, 0x3402]},
      'Samsung CLP': {0x04E8: [0x3403, 0x3404, 0x3405]},
      'Samsung SCX': {0x04E8: [0x3406, 0x3407, 0x3408]},
      'Brother HL': {0x04F9: [0x2000, 0x2001, 0x2002]},
      'Brother MFC': {0x04F9: [0x2003, 0x2004, 0x2005]},
      'Brother DCP': {0x04F9: [0x2006, 0x2007, 0x2008]},
      'Epson Stylus': {0x04B8: [0x0001, 0x0002, 0x0003]},
      'Epson WorkForce': {0x04B8: [0x0004, 0x0005, 0x0006]},
      'Lexmark Laser': {0x04B3: [0x3000, 0x3001, 0x3002]},
      'Lexmark Inkjet': {0x04B3: [0x3003, 0x3004, 0x3005]},
    };
    
    // البحث عن الطابعة المعروفة
    for (String printerName in knownPrinters.keys) {
      Map<int, List<int>> printerData = knownPrinters[printerName]!;
      for (int vid in printerData.keys) {
        if (device.vid == vid && printerData[vid]!.contains(device.pid)) {
          return printerName;
        }
      }
    }
    
    // إذا لم تكن طابعة معروفة، إنشاء اسم بناءً على معرفات المنتج
    String manufacturer = _getManufacturerName(device.vid ?? 0);
    String deviceId = '${device.vid?.toRadixString(16) ?? 'unknown'}:${device.pid?.toRadixString(16) ?? 'unknown'}';
    return '$manufacturer Printer ($deviceId)';
  }

  String _getManufacturerName(int vid) {
    switch (vid) {
      case 0x03F0:
        return 'HP';
      case 0x04A9:
        return 'Canon';
      case 0x04E8:
        return 'Samsung';
      case 0x04F9:
        return 'Brother';
      case 0x03EB:
        return 'Atmel';
      case 0x04B8:
        return 'Epson';
      case 0x04B3:
        return 'Lexmark';
      case 0x04B9:
        return 'Xerox';
      case 0x04B0:
        return 'Ricoh';
      case 0x04B1:
        return 'Kyocera';
      case 0x04B2:
        return 'Konica Minolta';
      case 0x04B4:
        return 'Sharp';
      case 0x04B5:
        return 'Toshiba';
      case 0x04B6:
        return 'Panasonic';
      case 0x04B7:
        return 'OKI';
      default:
        return 'Unknown';
    }
  }

  Future<void> _addPrinterToSystem(String printerName) async {
    try {
      // فتح إعدادات الطابعات النظامية
      bool success = false;
      
      // الطريقة الأولى: إعدادات الطابعات العامة
      try {
        final AndroidIntent intent1 = AndroidIntent(
          action: 'android.settings.PRINT_SETTINGS',
        );
        await intent1.launch();
        success = true;
      } catch (e) {
        // الطريقة الثانية: إعدادات النظام العامة
        try {
          final AndroidIntent intent2 = AndroidIntent(
            action: 'android.settings.SETTINGS',
          );
          await intent2.launch();
          success = true;
        } catch (e2) {
          // الطريقة الثالثة: إعدادات الجهاز
          try {
            final AndroidIntent intent3 = AndroidIntent(
              action: 'android.settings.DEVICE_INFO_SETTINGS',
            );
            await intent3.launch();
            success = true;
          } catch (e3) {
            // فشل في فتح أي إعدادات
            success = false;
          }
        }
      }
      
      if (mounted) {
        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('تم فتح إعدادات النظام. ابحث عن "الطابعات" أو "Printers" لإضافة "$printerName"'),
              backgroundColor: const Color(0xFF8B4513),
              duration: const Duration(seconds: 8),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('لا يمكن فتح إعدادات النظام. يرجى الذهاب يدوياً إلى إعدادات الجهاز > الطابعات'),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 5),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('خطأ في فتح الإعدادات: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _autoRegisterPrinter(String printerName) async {
    try {
      setState(() {
        _isLoading = true;
      });

      // تسجيل الطابعة بناءً على نوعها
      if (printerName.startsWith('HP LaserJet')) {
        await _registerHPLaserJetPrinter(printerName);
      } else if (printerName.startsWith('Canon')) {
        await _registerCanonPrinter(printerName);
      } else if (printerName.startsWith('Samsung')) {
        await _registerSamsungPrinter(printerName);
      } else if (printerName.startsWith('Brother')) {
        await _registerBrotherPrinter(printerName);
      } else if (printerName.startsWith('Epson')) {
        await _registerEpsonPrinter(printerName);
      } else if (printerName.startsWith('Lexmark')) {
        await _registerLexmarkPrinter(printerName);
      } else {
        await _registerGenericPrinter(printerName);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تم تسجيل الطابعة "$printerName" في النظام بنجاح'),
            backgroundColor: const Color(0xFF8B4513),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('خطأ في تسجيل الطابعة: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _registerHPLaserJetPrinter(String printerName) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('selected_printer', printerName);
    await prefs.setString('printer_type', 'hp_laserjet');
    await prefs.setString('printer_resolution', '600x600');
    await prefs.setString('printer_paper_size', 'A4');
    await prefs.setBool('printer_color_support', false); // طابعات HP LaserJet عادة أبيض وأسود
    await prefs.setBool('printer_duplex_support', printerName.contains('n')); // الطابعات التي تنتهي بـ 'n' تدعم الطباعة على الوجهين
    await prefs.setString('printer_connection', 'USB');
    await prefs.setString('printer_driver', 'hp_laserjet_driver');
  }

  Future<void> _registerCanonPrinter(String printerName) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('selected_printer', printerName);
    await prefs.setString('printer_type', 'canon');
    await prefs.setString('printer_resolution', '600x600');
    await prefs.setString('printer_paper_size', 'A4');
    await prefs.setBool('printer_color_support', printerName.contains('PIXMA')); // PIXMA طابعات ملونة
    await prefs.setBool('printer_duplex_support', false);
    await prefs.setString('printer_connection', 'USB');
    await prefs.setString('printer_driver', 'canon_driver');
  }

  Future<void> _registerSamsungPrinter(String printerName) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('selected_printer', printerName);
    await prefs.setString('printer_type', 'samsung');
    await prefs.setString('printer_resolution', '600x600');
    await prefs.setString('printer_paper_size', 'A4');
    await prefs.setBool('printer_color_support', printerName.contains('CLP')); // CLP طابعات ملونة
    await prefs.setBool('printer_duplex_support', false);
    await prefs.setString('printer_connection', 'USB');
    await prefs.setString('printer_driver', 'samsung_driver');
  }

  Future<void> _registerBrotherPrinter(String printerName) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('selected_printer', printerName);
    await prefs.setString('printer_type', 'brother');
    await prefs.setString('printer_resolution', '600x600');
    await prefs.setString('printer_paper_size', 'A4');
    await prefs.setBool('printer_color_support', printerName.contains('MFC')); // MFC طابعات متعددة الوظائف قد تكون ملونة
    await prefs.setBool('printer_duplex_support', false);
    await prefs.setString('printer_connection', 'USB');
    await prefs.setString('printer_driver', 'brother_driver');
  }

  Future<void> _registerEpsonPrinter(String printerName) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('selected_printer', printerName);
    await prefs.setString('printer_type', 'epson');
    await prefs.setString('printer_resolution', '1440x720');
    await prefs.setString('printer_paper_size', 'A4');
    await prefs.setBool('printer_color_support', true); // طابعات Epson عادة ملونة
    await prefs.setBool('printer_duplex_support', false);
    await prefs.setString('printer_connection', 'USB');
    await prefs.setString('printer_driver', 'epson_driver');
  }

  Future<void> _registerLexmarkPrinter(String printerName) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('selected_printer', printerName);
    await prefs.setString('printer_type', 'lexmark');
    await prefs.setString('printer_resolution', '600x600');
    await prefs.setString('printer_paper_size', 'A4');
    await prefs.setBool('printer_color_support', printerName.contains('Inkjet')); // Inkjet طابعات ملونة
    await prefs.setBool('printer_duplex_support', false);
    await prefs.setString('printer_connection', 'USB');
    await prefs.setString('printer_driver', 'lexmark_driver');
  }

  List<Color> _getPrinterGradient(String printerName) {
    if (printerName.startsWith('HP')) {
      return [Colors.blue.shade600, Colors.blue.shade800];
    } else if (printerName.startsWith('Canon')) {
      return [Colors.red.shade600, Colors.red.shade800];
    } else if (printerName.startsWith('Samsung')) {
      return [Colors.purple.shade600, Colors.purple.shade800];
    } else if (printerName.startsWith('Brother')) {
      return [Colors.orange.shade600, Colors.orange.shade800];
    } else if (printerName.startsWith('Epson')) {
      return [Colors.teal.shade600, Colors.teal.shade800];
    } else if (printerName.startsWith('Lexmark')) {
      return [Colors.indigo.shade600, Colors.indigo.shade800];
    } else {
      return [Colors.grey.shade600, Colors.grey.shade800];
    }
  }

  Color _getPrinterShadowColor(String printerName) {
    if (printerName.startsWith('HP')) {
      return Colors.blue.shade300;
    } else if (printerName.startsWith('Canon')) {
      return Colors.red.shade300;
    } else if (printerName.startsWith('Samsung')) {
      return Colors.purple.shade300;
    } else if (printerName.startsWith('Brother')) {
      return Colors.orange.shade300;
    } else if (printerName.startsWith('Epson')) {
      return Colors.teal.shade300;
    } else if (printerName.startsWith('Lexmark')) {
      return Colors.indigo.shade300;
    } else {
      return Colors.grey.shade300;
    }
  }

  IconData _getPrinterIcon(String printerName) {
    if (printerName.startsWith('HP')) {
      return Icons.print;
    } else if (printerName.startsWith('Canon')) {
      return Icons.print_outlined;
    } else if (printerName.startsWith('Samsung')) {
      return Icons.print_disabled;
    } else if (printerName.startsWith('Brother')) {
      return Icons.print_outlined;
    } else if (printerName.startsWith('Epson')) {
      return Icons.print_outlined;
    } else if (printerName.startsWith('Lexmark')) {
      return Icons.print_outlined;
    } else {
      return Icons.print_outlined;
    }
  }

  String _getPrinterDescription(String printerName) {
    if (printerName.startsWith('HP LaserJet')) {
      return 'طابعة ليزر عالية الجودة - مدعومة بالكامل';
    } else if (printerName.startsWith('Canon PIXMA')) {
      return 'طابعة حبر ملونة - جودة عالية';
    } else if (printerName.startsWith('Canon LBP')) {
      return 'طابعة ليزر - موثوقة وسريعة';
    } else if (printerName.startsWith('Samsung ML')) {
      return 'طابعة ليزر - اقتصادية وفعالة';
    } else if (printerName.startsWith('Samsung CLP')) {
      return 'طابعة ليزر ملونة - أداء ممتاز';
    } else if (printerName.startsWith('Brother HL')) {
      return 'طابعة ليزر - مثالية للمكتب';
    } else if (printerName.startsWith('Brother MFC')) {
      return 'طابعة متعددة الوظائف - شاملة';
    } else if (printerName.startsWith('Epson Stylus')) {
      return 'طابعة حبر ملونة - دقة عالية';
    } else if (printerName.startsWith('Epson WorkForce')) {
      return 'طابعة متعددة الوظائف - احترافية';
    } else if (printerName.startsWith('Lexmark Laser')) {
      return 'طابعة ليزر - موثوقة';
    } else if (printerName.startsWith('Lexmark Inkjet')) {
      return 'طابعة حبر ملونة - جودة ممتازة';
    } else {
      return 'طابعة متوافقة - دعم أساسي';
    }
  }

  String _getPrinterResolution(String printerName) {
    if (printerName.startsWith('HP LaserJet')) {
      return '600 DPI';
    } else if (printerName.startsWith('Canon PIXMA')) {
      return '4800 DPI';
    } else if (printerName.startsWith('Canon LBP')) {
      return '600 DPI';
    } else if (printerName.startsWith('Samsung ML')) {
      return '600 DPI';
    } else if (printerName.startsWith('Samsung CLP')) {
      return '600 DPI';
    } else if (printerName.startsWith('Brother HL')) {
      return '600 DPI';
    } else if (printerName.startsWith('Brother MFC')) {
      return '600 DPI';
    } else if (printerName.startsWith('Epson Stylus')) {
      return '1440 DPI';
    } else if (printerName.startsWith('Epson WorkForce')) {
      return '1440 DPI';
    } else if (printerName.startsWith('Lexmark Laser')) {
      return '600 DPI';
    } else if (printerName.startsWith('Lexmark Inkjet')) {
      return '1200 DPI';
    } else {
      return '300 DPI';
    }
  }

  Future<void> _registerGenericPrinter(String printerName) async {
    // تسجيل طابعة عامة
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('selected_printer', printerName);
    await prefs.setString('printer_type', 'generic');
    await prefs.setString('printer_resolution', '300x300');
    await prefs.setString('printer_paper_size', 'A4');
    await prefs.setBool('printer_color_support', true);
    await prefs.setBool('printer_duplex_support', false);
    await prefs.setString('printer_connection', 'USB');
  }

  Future<void> _enablePrintService() async {
    try {
      // فتح إعدادات خدمة الطباعة
      final AndroidIntent intent = AndroidIntent(
        action: 'android.settings.ACTION_PRINT_SETTINGS',
      );
      
      await intent.launch();
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم فتح إعدادات خدمة الطباعة. يرجى تفعيل "قضاء السودان"'),
            backgroundColor: Color(0xFF8B4513),
            duration: Duration(seconds: 5),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('خطأ في فتح إعدادات خدمة الطباعة: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _savePrinterName() async {
    final printerName = _printerNameController.text.trim();
    if (printerName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى إدخال اسم الطابعة'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('selected_printer', printerName);
    setState(() {
      _selectedPrinter = printerName;
    });
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم حفظ اسم الطابعة: $printerName'),
          backgroundColor: const Color(0xFF8B4513),
        ),
      );
    }
  }

  Future<void> _testPrint() async {
    if (_selectedPrinter == null || _selectedPrinter!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى إدخال اسم الطابعة أولاً'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // طباعة صفحة اختبار بسيطة
      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async {
          // إنشاء صفحة اختبار بسيطة
          final pdf = _createTestPage();
          return pdf.save();
        },
        name: 'اختبار_الطابعة.pdf',
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم إرسال صفحة الاختبار للطابعة بنجاح'),
            backgroundColor: Color(0xFF8B4513),
          ),
        );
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
      setState(() {
        _isLoading = false;
      });
    }
  }

  pw.Document _createTestPage() {
    return pw.Document()..addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.SizedBox(height: 50),
              pw.Text(
                'اختبار الطابعة',
                style: pw.TextStyle(
                  fontSize: 24,
                  fontWeight: pw.FontWeight.bold,
                ),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 30),
              pw.Text(
                'الجهاز القضائي الولاية الشمالية',
                style: pw.TextStyle(fontSize: 18),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 20),
              pw.Text(
                'محكمة دلقو الجزئية',
                style: pw.TextStyle(fontSize: 16),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 40),
              pw.Text(
                'تاريخ الاختبار: ${DateTime.now().toString().split(' ')[0]}',
                style: pw.TextStyle(fontSize: 14),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 20),
              pw.Text(
                'إذا ظهر هذا النص بوضوح، فإن الطابعة تعمل بشكل صحيح',
                style: pw.TextStyle(fontSize: 12),
                textAlign: pw.TextAlign.center,
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF8B4513),
              Color(0xFFA0522D),
              Color(0xFFD2691E),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // شريط علوي مخصص
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.print, color: Colors.white, size: 28),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'تعريف الطابعة',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: _scanForPrintersNew,
                      icon: const Icon(Icons.refresh, color: Colors.white),
                    ),
                  ],
                ),
              ),
              
              // المحتوى الرئيسي
              Expanded(
                child: Container(
                  margin: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 10,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // الطابعات المكتشفة
                        if (_detectedPrinters.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          const Text(
                            'الطابعات المتصلة:',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF8B4513),
                              fontFamily: 'Cairo',
                            ),
                          ),
                          const SizedBox(height: 12),
                          ..._detectedPrinters.map((printer) => 
                            Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: () {
                                    _connectAndTestPrinterById(
                                      printer['vendorId'], 
                                      printer['productId'], 
                                      printer['display']
                                    );
                                  },
                                  borderRadius: BorderRadius.circular(16),
                                  child: Container(
                                    padding: const EdgeInsets.all(20),
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: _getPrinterGradient(printer['display']),
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      borderRadius: BorderRadius.circular(16),
                                      boxShadow: [
                                        BoxShadow(
                                          color: _getPrinterShadowColor(printer['display']),
                                          blurRadius: 8,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withOpacity(0.2),
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          child: Icon(
                                            _getPrinterIcon(printer['display']),
                                            color: Colors.white,
                                            size: 28,
                                          ),
                                        ),
                                        const SizedBox(width: 16),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                printer['display'],
                                                style: const TextStyle(
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.white,
                                                  fontFamily: 'Cairo',
                                                ),
                                              ),
                                              const SizedBox(height: 6),
                                              Text(
                                                'VID=${printer['vendorId']} PID=${printer['productId']} • USB',
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  color: Colors.white.withOpacity(0.9),
                                                  fontFamily: 'Cairo',
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Row(
                                                children: [
                                                  Icon(
                                                    Icons.usb,
                                                    color: Colors.white.withOpacity(0.8),
                                                    size: 16,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    'USB',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: Colors.white.withOpacity(0.8),
                                                      fontFamily: 'Cairo',
                                                    ),
                                                  ),
                                                  const SizedBox(width: 12),
                                                  Icon(
                                                    Icons.print,
                                                    color: Colors.white.withOpacity(0.8),
                                                    size: 16,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    _getPrinterResolution(printer['display']),
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: Colors.white.withOpacity(0.8),
                                                      fontFamily: 'Cairo',
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withOpacity(0.2),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: const Icon(
                                            Icons.add_circle_outline,
                                            color: Colors.white,
                                            size: 24,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ).toList(),
                        ] else if (_isScanning) ...[
                          const SizedBox(height: 20),
                          const Center(
                            child: Column(
                              children: [
                                CircularProgressIndicator(
                                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF8B4513)),
                                ),
                                SizedBox(height: 16),
                                Text(
                                  'جاري البحث عن الطابعات...',
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: Color(0xFF8B4513),
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else ...[
                          const SizedBox(height: 20),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: Colors.orange.shade50,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.orange.shade200),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.print_disabled,
                                  color: Colors.orange.shade600,
                                  size: 48,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'لم يتم العثور على طابعات متصلة',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.orange.shade800,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'تأكد من:\n• توصيل الطابعة عبر USB OTG\n• تشغيل الطابعة\n• تثبيت تعريفات الطابعة',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.orange.shade700,
                                    fontFamily: 'Cairo',
                                    height: 1.5,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        ],

                        // معلومات إضافية
                        const SizedBox(height: 20),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.blue.shade200),
                          ),
                          child: const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.info_outline,
                                    color: Colors.blue,
                                    size: 20,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'معلومات مهمة',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.blue,
                                      fontFamily: 'Cairo',
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 8),
                              Text(
                                '• اضغط على زر التحديث للبحث عن الطابعات المتصلة\n'
                                '• تأكد من توصيل الطابعة عبر USB OTG\n'
                                '• تأكد من تثبيت تعريفات الطابعة\n'
                                '• يمكنك النقر على الطابعة المكتشفة لتحديدها تلقائياً',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.black87,
                                  fontFamily: 'Cairo',
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),

                        // أزرار إدارة الطابعة
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () => _enablePrintService(),
                                icon: const Icon(Icons.settings),
                                label: const Text(
                                  'تفعيل خدمة الطباعة',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blue,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: _selectedPrinter != null && _selectedPrinter!.isNotEmpty
                                    ? () => _addPrinterToSystem(_selectedPrinter!)
                                    : null,
                                icon: const Icon(Icons.add),
                                label: const Text(
                                  'إضافة للنظام',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF8B4513),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        
                        // زر اختبار الطباعة
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _isLoading ? null : _testPrint,
                            icon: _isLoading 
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                    ),
                                  )
                                : const Icon(Icons.print),
                            label: Text(
                              _isLoading ? 'جاري الطباعة...' : 'اختبار الطباعة',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Cairo',
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
