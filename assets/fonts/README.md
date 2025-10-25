# خطوط التطبيق

## Cairo-Bold.ttf

### كيفية إضافة الخط:

1. **رفع الملف:**
   - ضع ملف `Cairo-Bold.ttf` في مجلد `assets/fonts/`
   - المسار الكامل: `assets/fonts/Cairo-Bold.ttf`

2. **تحديث pubspec.yaml:**
   ```yaml
   flutter:
     fonts:
       - family: Cairo
         fonts:
           - asset: assets/fonts/Cairo-Bold.ttf
             weight: 700
   ```

3. **استخدام الخط في الكود:**
   ```dart
   // استخدام مباشر
   Text(
     'نص بالخط الجديد',
     style: TextStyle(
       fontFamily: 'Cairo',
       fontWeight: FontWeight.w700,
     ),
   )
   
   // استخدام FontUtils
   Text(
     'نص بالخط الجديد',
     style: FontUtils.heading1,
   )
   
   // استخدام CustomText
   CustomText.heading1('نص بالخط الجديد')
   ```

### المميزات:
- خط عربي احترافي
- يدعم النصوص الطويلة
- متوافق مع RTL
- محسن للقراءة

### الأوزان المدعومة:
- Bold (700) - الخط الحالي
