import 'package:intl/intl.dart';

class AmountFormatter {
  /// تنسيق المبلغ لإظهاره بالأرقام الإنجليزية بدون كسور عشرية
  static String formatAmount(double? amount) {
    if (amount == null) return '0';
    
    final formatter = NumberFormat('#,##0', 'en_US');
    return formatter.format(amount.round());
  }
  
  /// تحويل النص إلى رقم (يتعامل مع الفواصل)
  static double? parseAmount(String? text) {
    if (text == null || text.isEmpty) return null;
    
    // إزالة الفواصل والمسافات
    final cleanText = text.replaceAll(',', '').replaceAll(' ', '');
    
    try {
      return double.parse(cleanText);
    } catch (e) {
      return null;
    }
  }
  
  /// تنسيق المبلغ مع إضافة "جنيه" في النهاية
  static String formatAmountWithCurrency(double? amount) {
    return '${formatAmount(amount)} جنيه';
  }
  
  /// تنسيق المبلغ للعرض في القوائم
  static String formatAmountForList(double? amount) {
    if (amount == null || amount == 0) return '0';
    return formatAmount(amount);
  }
}
