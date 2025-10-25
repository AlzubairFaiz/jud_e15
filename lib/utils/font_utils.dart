import 'package:flutter/material.dart';

class FontUtils {
  // خط Cairo Bold كخط افتراضي
  static const String cairoBold = 'Cairo';
  
  // أوزان الخطوط
  static const FontWeight bold = FontWeight.w700;
  static const FontWeight semiBold = FontWeight.w600;
  static const FontWeight medium = FontWeight.w500;
  static const FontWeight regular = FontWeight.w400;
  
  // أحجام الخطوط
  static const double extraLarge = 24.0;
  static const double large = 20.0;
  static const double mediumSize = 18.0;
  static const double normal = 16.0;
  static const double small = 14.0;
  static const double extraSmall = 12.0;
  
  // أنماط النص الجاهزة
  static const TextStyle heading1 = TextStyle(
    fontFamily: cairoBold,
    fontSize: extraLarge,
    fontWeight: bold,
    height: 1.2,
  );
  
  static const TextStyle heading2 = TextStyle(
    fontFamily: cairoBold,
    fontSize: large,
    fontWeight: bold,
    height: 1.3,
  );
  
  static const TextStyle heading3 = TextStyle(
    fontFamily: cairoBold,
    fontSize: mediumSize,
    fontWeight: semiBold,
    height: 1.4,
  );
  
  static const TextStyle bodyLarge = TextStyle(
    fontFamily: cairoBold,
    fontSize: normal,
    fontWeight: medium,
    height: 1.5,
  );
  
  static const TextStyle bodyMedium = TextStyle(
    fontFamily: cairoBold,
    fontSize: normal,
    fontWeight: regular,
    height: 1.5,
  );
  
  static const TextStyle bodySmall = TextStyle(
    fontFamily: cairoBold,
    fontSize: small,
    fontWeight: regular,
    height: 1.4,
  );
  
  static const TextStyle caption = TextStyle(
    fontFamily: cairoBold,
    fontSize: extraSmall,
    fontWeight: regular,
    height: 1.3,
  );
  
  // دالة للحصول على نمط نص مخصص
  static TextStyle getCustomStyle({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? height,
    TextDecoration? decoration,
  }) {
    return TextStyle(
      fontFamily: cairoBold,
      fontSize: fontSize ?? normal,
      fontWeight: fontWeight ?? regular,
      color: color,
      height: height ?? 1.5,
      decoration: decoration,
    );
  }
}
