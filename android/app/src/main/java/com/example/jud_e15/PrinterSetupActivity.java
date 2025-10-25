package com.example.jud_e15;

import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;
import android.print.PrintManager;
import android.print.PrinterId;
import android.print.PrinterInfo;
import android.util.Log;
import android.widget.Toast;
import java.util.List;

public class PrinterSetupActivity extends Activity {
    private static final String TAG = "PrinterSetupActivity";
    
    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        
        Log.d(TAG, "PrinterSetupActivity created");
        
        // عرض رسالة للمستخدم
        Toast.makeText(this, "تم فتح إعدادات الطابعات", Toast.LENGTH_SHORT).show();
        
        // فتح إعدادات الطابعات في النظام
        openSystemPrintSettings();
        
        // إنهاء النشاط
        finish();
    }
    
    private void openSystemPrintSettings() {
        try {
            Intent intent = new Intent(android.provider.Settings.ACTION_PRINT_SETTINGS);
            startActivity(intent);
        } catch (Exception e) {
            Log.e(TAG, "Error opening print settings: " + e.getMessage());
            Toast.makeText(this, "خطأ في فتح إعدادات الطابعات", Toast.LENGTH_SHORT).show();
        }
    }
}
