package com.example.jud_e15;

import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;
import android.util.Log;
import android.widget.Toast;

public class PrinterSettingsActivity extends Activity {
    private static final String TAG = "PrinterSettingsActivity";
    
    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        
        Log.d(TAG, "PrinterSettingsActivity created");
        
        // عرض رسالة للمستخدم
        Toast.makeText(this, "تم فتح إعدادات خدمة الطباعة", Toast.LENGTH_SHORT).show();
        
        // فتح إعدادات خدمة الطباعة في النظام
        openPrintServiceSettings();
        
        // إنهاء النشاط
        finish();
    }
    
    private void openPrintServiceSettings() {
        try {
            Intent intent = new Intent(android.provider.Settings.ACTION_PRINT_SETTINGS);
            startActivity(intent);
        } catch (Exception e) {
            Log.e(TAG, "Error opening print service settings: " + e.getMessage());
            Toast.makeText(this, "خطأ في فتح إعدادات خدمة الطباعة", Toast.LENGTH_SHORT).show();
        }
    }
}
