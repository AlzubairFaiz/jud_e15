import 'dart:typed_data';
import 'package:flutter/services.dart';

class UsbP2035 {
  static const MethodChannel _ch = MethodChannel('usb_p2035');

  static Future<List<Map<String, dynamic>>> listDevices() async {
    final list = await _ch.invokeMethod('listDevices');
    return (list as List).cast<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  static Future<bool> requestPermission(int vendorId, int productId) async {
    return await _ch.invokeMethod('requestPermission', {
      'vendorId': vendorId,
      'productId': productId,
    });
  }

  static Future<bool> connect(int vendorId, int productId) async {
    return await _ch.invokeMethod('connect', {
      'vendorId': vendorId,
      'productId': productId,
    });
  }

  static Future<bool> printTestPage() async {
    return await _ch.invokeMethod('printTestPage');
  }

  /// الحصول على قائمة الطابعات المتاحة
  static Future<List<Map<String, dynamic>>> getAvailablePrinters() async {
    final list = await _ch.invokeMethod('listDevices');
    return (list as List).cast<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  /// طباعة PDF مباشرة عبر USB
  static Future<bool> printPdf(Uint8List pdfBytes) async {
    return await _ch.invokeMethod('printPdf', {'data': pdfBytes});
  }

  /// طباعة تقرير 67 على طابعة محددة
  static Future<bool> printReport67OnPrinter(int vendorId, int productId, Uint8List pdfBytes) async {
    return await _ch.invokeMethod('printReport67OnPrinter', {
      'vendorId': vendorId,
      'productId': productId,
      'pdfData': pdfBytes,
    });
  }
}
