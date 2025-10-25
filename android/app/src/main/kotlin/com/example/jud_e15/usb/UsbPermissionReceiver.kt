package com.example.jud_e15.usb

import android.content.*

class UsbPermissionReceiver: BroadcastReceiver() {
  override fun onReceive(ctx: Context, intent: Intent) {
    // فقط للحصول على الإذن التلقائي - المنطق الرئيسي في الـ MethodChannel
  }
}
