package com.example.jud_e15.usb

import android.app.PendingIntent
import android.content.*
import android.hardware.usb.*

class UsbAttachReceiver: BroadcastReceiver() {
  override fun onReceive(ctx: Context, intent: Intent) {
    if (UsbManager.ACTION_USB_DEVICE_ATTACHED == intent.action) {
      val dev = intent.getParcelableExtra<UsbDevice>(UsbManager.EXTRA_DEVICE) ?: return
      val mgr = ctx.getSystemService(UsbManager::class.java)
      val pi = PendingIntent.getBroadcast(
        ctx, 0, Intent("com.example.jud_e15.USB_PERMISSION"),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
      )
      mgr.requestPermission(dev, pi)
    }
  }
}
