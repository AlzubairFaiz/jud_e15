package com.example.jud_e15

import android.app.PendingIntent
import android.content.*
import android.hardware.usb.*
import android.os.Build
import androidx.annotation.NonNull
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel.Result
import kotlin.math.min

class MainActivity : FlutterActivity() {
  override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "usb_p2035")
      .setMethodCallHandler(UsbP2035Handler(this))
  }
}

class UsbP2035Handler(private val ctx: Context): MethodChannel.MethodCallHandler {
  private val usb by lazy { ctx.getSystemService(UsbManager::class.java) }
  private var currentDevice: UsbDevice? = null
  private var connection: UsbDeviceConnection? = null
  private var outEp: UsbEndpoint? = null
  private var inEp: UsbEndpoint? = null
  private var intf: UsbInterface? = null

  override fun onMethodCall(call: MethodCall, result: Result) {
    when (call.method) {
      "listDevices" -> {
        val list = usb.deviceList.values.map { d ->
          mapOf(
            "deviceName" to d.deviceName,
            "vendorId" to d.vendorId,
            "productId" to d.productId,
            "productName" to (if (Build.VERSION.SDK_INT >= 21) d.productName else null),
            "displayName" to getDisplayName(d) // إضافة اسم العرض الصحيح
          )
        }
        result.success(list)
      }

      "requestPermission" -> {
        val v = call.argument<Int>("vendorId") ?: 0
        val p = call.argument<Int>("productId") ?: 0
        android.util.Log.d("UsbP2035", "طلب إذن للجهاز: VID=$v, PID=$p")
        
        val dev = findDevice(v, p)
        if (dev == null) { 
          android.util.Log.w("UsbP2035", "الجهاز غير موجود")
          result.success(false); 
          return 
        }
        
        if (usb.hasPermission(dev)) { 
          android.util.Log.d("UsbP2035", "الجهاز لديه إذن بالفعل")
          result.success(true); 
          return 
        }
        
        android.util.Log.d("UsbP2035", "طلب إذن جديد")
        val pi = PendingIntent.getBroadcast(
          ctx, 0, Intent("com.example.jud_e15.USB_PERMISSION"),
          PendingIntent.FLAG_MUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        ctx.registerReceiver(object: BroadcastReceiver() {
          override fun onReceive(context: Context?, intent: Intent?) {
            if ("com.example.jud_e15.USB_PERMISSION" == intent?.action) {
              val granted = intent.getBooleanExtra(UsbManager.EXTRA_PERMISSION_GRANTED, false)
              android.util.Log.d("UsbP2035", "نتيجة طلب الإذن: $granted")
              result.success(granted)
              try { ctx.unregisterReceiver(this) } catch (_: Exception) {}
            }
          }
        }, IntentFilter("com.example.jud_e15.USB_PERMISSION"))
        usb.requestPermission(dev, pi)
      }

      "connect" -> {
        val v = call.argument<Int>("vendorId") ?: 0
        val p = call.argument<Int>("productId") ?: 0
        android.util.Log.d("UsbP2035", "محاولة الاتصال بالجهاز: VID=$v, PID=$p")
        
        val dev = findDevice(v, p)
        if (dev == null) { 
          android.util.Log.w("UsbP2035", "الجهاز غير موجود للاتصال")
          result.success(false); 
          return 
        }
        
        if (!usb.hasPermission(dev)) { 
          android.util.Log.w("UsbP2035", "لا يوجد إذن للجهاز")
          result.success(false); 
          return 
        }

        android.util.Log.d("UsbP2035", "فتح الجهاز...")
        val conn = usb.openDevice(dev) ?: run { 
          android.util.Log.e("UsbP2035", "فشل في فتح الجهاز")
          result.success(false); 
          return 
        }
        
        android.util.Log.d("UsbP2035", "اختيار الواجهة...")
        val iface = pickInterface(dev) ?: run { 
          android.util.Log.e("UsbP2035", "لا توجد واجهة مناسبة")
          result.success(false); 
          return 
        }
        
        android.util.Log.d("UsbP2035", "الاستيلاء على الواجهة...")
        if (!conn.claimInterface(iface, true)) { 
          android.util.Log.e("UsbP2035", "فشل في الاستيلاء على الواجهة")
          result.success(false); 
          return 
        }
        if (!conn.setInterface(iface)) {           
          android.util.Log.w("UsbP2035", "setInterface failed (continuing anyway)")
        }

        android.util.Log.d("UsbP2035", "البحث عن endpoint...")
        val epOut = (0 until iface.endpointCount)
          .map { iface.getEndpoint(it) }
          .filter { it.type == UsbConstants.USB_ENDPOINT_XFER_BULK && it.direction == UsbConstants.USB_DIR_OUT }
          .maxByOrNull { it.maxPacketSize }   // ← يختار الأفضل

        val epInOpt = (0 until iface.endpointCount).map { iface.getEndpoint(it) }
          .firstOrNull { it.type == UsbConstants.USB_ENDPOINT_XFER_BULK && it.direction == UsbConstants.USB_DIR_IN }

        if (epOut == null) {
          android.util.Log.e("UsbP2035", "لا يوجد bulk OUT endpoint")
          conn.releaseInterface(iface); conn.close()
          result.success(false); return
        }
        
        android.util.Log.d("UsbP2035", "تم العثور على OUT endpoint: ${epOut.address}, MaxPacketSize: ${epOut.maxPacketSize}")
        if (epInOpt != null) {
          android.util.Log.d("UsbP2035", "تم العثور على IN endpoint: ${epInOpt.address}, MaxPacketSize: ${epInOpt.maxPacketSize}")
        }

        android.util.Log.d("UsbP2035", "تم الاتصال بنجاح!")
        currentDevice = dev
        connection = conn
        intf = iface
        outEp = epOut
        inEp = epInOpt
        result.success(true)
      }

      "probePjl" -> {
        val ok = try {
          val seq = java.io.ByteArrayOutputStream().apply {
            write(esc("%-12345X")); write("@PJL JOB NAME=\"PROBE\"\r\n".toByteArray())
            write("@PJL ENTER LANGUAGE=PCL\r\n".toByteArray()); write(esc("E"))
            write("TEST\r\n".toByteArray()); write(esc("&l0H"))
            write(esc("%-12345X")); write("@PJL EOJ\r\n".toByteArray()); write(esc("%-12345X"))
          }.toByteArray()
          bulkSend(seq); true
        } catch (e: Exception) { 
          android.util.Log.e("UsbP2035","probe failed: ${e.message}"); false 
        }
        result.success(ok)
      }

      "printTestPage" -> {
        val conn = connection
        val ep = outEp
        if (conn == null || ep == null) { result.success(false); return }

        val data = PclEncoder.testPage()
        var off = 0
        val chunk = 16 * 1024
        while (off < data.size) {
          val n = min(chunk, data.size - off)
          val sent = conn.bulkTransfer(ep, data, off, n, 5000)
          if (sent <= 0) { result.success(false); return }
          off += sent
        }
        result.success(true)
      }

      "printPcl" -> {
        val bytes = call.argument<ByteArray>("data") ?: byteArrayOf()
        val conn = connection
        val ep = outEp
        if (conn == null || ep == null) { result.success(false); return }
        var off = 0
        val chunk = 16 * 1024
        while (off < bytes.size) {
          val n = min(chunk, bytes.size - off)
          val sent = conn.bulkTransfer(ep, bytes, off, n, 5000)
          if (sent <= 0) { result.success(false); return }
          off += sent
        }
        result.success(true)
      }

      "printReport67" -> {
        val report = call.argument<Map<String, Any>>("report") ?: emptyMap()
        val reportDetails = call.argument<List<Any>>("reportDetails") ?: emptyList()
        val feeDetails = call.argument<List<Any>>("feeDetails") ?: emptyList()
        
        val conn = connection
        val ep = outEp
        if (conn == null || ep == null) { result.success(false); return }

        val data = PclEncoder.report67(report, reportDetails, feeDetails)
        var off = 0
        val chunk = 16 * 1024
        while (off < data.size) {
          val n = min(chunk, data.size - off)
          val sent = conn.bulkTransfer(ep, data, off, n, 5000)
          if (sent <= 0) { result.success(false); return }
          off += sent
        }
        result.success(true)
      }

      "printPdf" -> {
        val bytes = call.argument<ByteArray>("data") ?: run { result.success(false); return }
        val ok = printPdfInternal(bytes)
        result.success(ok)
      }

      "printReport67OnPrinter" -> {
        val vendorId = call.argument<Int>("vendorId") ?: 0
        val productId = call.argument<Int>("productId") ?: 0
        val pdfBytes = call.argument<ByteArray>("pdfData")
        
        android.util.Log.d("UsbP2035", "طباعة تقرير 67 PDF على طابعة محددة: VID=$vendorId, PID=$productId")
        android.util.Log.d("UsbP2035", "حجم PDF: ${pdfBytes?.size ?: 0} بايت")
        
        if (pdfBytes == null) {
          android.util.Log.e("UsbP2035", "لم يتم تمرير بيانات PDF")
          result.success(false)
          return
        }
        
        // البحث عن الجهاز
        val dev = findDevice(vendorId, productId)
        if (dev == null) { 
          android.util.Log.w("UsbP2035", "الجهاز غير موجود")
          result.success(false); 
          return 
        }
        
        // التحقق من الإذن
        if (!usb.hasPermission(dev)) { 
          android.util.Log.w("UsbP2035", "لا يوجد إذن للجهاز")
          result.success(false); 
          return 
        }

        // الاتصال بالجهاز
        android.util.Log.d("UsbP2035", "فتح الجهاز...")
        val conn = usb.openDevice(dev) ?: run { 
          android.util.Log.e("UsbP2035", "فشل في فتح الجهاز")
          result.success(false); 
          return 
        }
        
        android.util.Log.d("UsbP2035", "اختيار الواجهة...")
        val iface = pickInterface(dev) ?: run { 
          android.util.Log.e("UsbP2035", "لا توجد واجهة مناسبة")
          result.success(false); 
          return 
        }
        
        android.util.Log.d("UsbP2035", "الاستيلاء على الواجهة...")
        if (!conn.claimInterface(iface, true)) { 
          android.util.Log.e("UsbP2035", "فشل في الاستيلاء على الواجهة")
          result.success(false); 
          return 
        }
        if (!conn.setInterface(iface)) {           
          android.util.Log.w("UsbP2035", "setInterface failed (continuing anyway)")
        }

        android.util.Log.d("UsbP2035", "البحث عن endpoint...")
        val epOut = (0 until iface.endpointCount).map { iface.getEndpoint(it) }
          .firstOrNull { it.type == UsbConstants.USB_ENDPOINT_XFER_BULK && it.direction == UsbConstants.USB_DIR_OUT }

        if (epOut == null) {
          android.util.Log.e("UsbP2035", "لا يوجد bulk OUT endpoint")
          conn.releaseInterface(iface); conn.close()
          result.success(false); return
        }

        // استخدام مسار PDF → PCL Raster (يدعم العربية)
        android.util.Log.d("UsbP2035", "بدء تحويل PDF إلى PCL Raster...")
        val ok = try {
          // ربط الاتصال الحالي قبل النداء
          connection = conn
          outEp = epOut
          intf = iface
          primeChannel(conn, epOut)
          printPdfInternal(pdfBytes)   // سيحوّل PDF إلى صفحات Bitmap ثم PCL
        } catch (e: Exception) {
          android.util.Log.e("UsbP2035", "فشل في تحويل PDF: ${e.message}")
          android.util.Log.e("UsbP2035", "تفاصيل الخطأ: ${e.stackTraceToString()}")
          false
        } finally {
          connection = null
          outEp = null
          intf = null
        }

        conn.releaseInterface(iface)
        conn.close()
        
        if (ok) {
          android.util.Log.d("UsbP2035", "تمت طباعة PDF بنجاح!")
        } else {
          android.util.Log.e("UsbP2035", "فشلت طباعة PDF")
        }
        
        result.success(ok)
      }

      else -> result.notImplemented()
    }
  }

  private fun findDevice(v: Int, p: Int): UsbDevice? =
    usb.deviceList.values.firstOrNull { it.vendorId == v && it.productId == p }

  private fun getDisplayName(device: UsbDevice): String {
    val productName = if (Build.VERSION.SDK_INT >= 21) device.productName else null
    val vendorId = device.vendorId
    val productId = device.productId
    
    // طابعة PDF محاكاة
    if (vendorId == 0x9999 && productId == 0x9999) {
      return "طابعة PDF (محاكاة)"
    }
    
    // تحسين اسم الطابعة
    if (vendorId == 0x03F0 && productId == 0x5D17) {
      return "HP LaserJet P2035"
    } else if (vendorId == 0x03F0) {
      return "HP ${productName ?: "Printer"}"
    } else if (vendorId == 0x04E8) {
      return "Samsung ${productName ?: "Printer"}"
    } else if (vendorId == 0x04F9) {
      return "Brother ${productName ?: "Printer"}"
    }
    
    return productName ?: device.deviceName ?: "جهاز غير معروف"
  }

  private fun pickInterface(dev: UsbDevice): UsbInterface? {
    android.util.Log.d("UsbP2035", "عدد الواجهات: ${dev.interfaceCount}")
    var candidate: UsbInterface? = null

    for (i in 0 until dev.interfaceCount) {
      val iface = dev.getInterface(i)
      val hasBulkOut = (0 until iface.endpointCount).any {
        val ep = iface.getEndpoint(it)
        ep.type == UsbConstants.USB_ENDPOINT_XFER_BULK &&
        ep.direction == UsbConstants.USB_DIR_OUT
      }

      android.util.Log.d("UsbP2035", "واجهة $i: class=${iface.interfaceClass}, bulkOut=$hasBulkOut")

      if (iface.interfaceClass == UsbConstants.USB_CLASS_PRINTER && hasBulkOut) {
        android.util.Log.d("UsbP2035", "تم اختيار واجهة طابعة $i")
        return iface // الأفضلية للطابعة
      } else if (hasBulkOut && candidate == null) {
        android.util.Log.d("UsbP2035", "احتياطي: واجهة $i (DOT4/Vendor)")
        candidate = iface // احتياطي (DOT4 أو Vendor)
      }
    }

    if (candidate != null) {
      android.util.Log.d("UsbP2035", "استخدام الواجهة الاحتياطية")
    } else {
      android.util.Log.e("UsbP2035", "لم يتم العثور على واجهة مناسبة")
    }
    return candidate
  }

  private fun printPdfInternal(pdfBytes: ByteArray): Boolean {
    val conn = connection ?: run {
      android.util.Log.e("UsbP2035", "لا يوجد اتصال بالطابعة")
      return false
    }
    val ep = outEp ?: run {
      android.util.Log.e("UsbP2035", "لا توجد نقطة إرسال")
      return false
    }
    val intf = intf ?: run {
      android.util.Log.e("UsbP2035", "لا توجد واجهة")
      return false
    }

    android.util.Log.d("UsbP2035", "=== بدء طباعة PDF ===")
    android.util.Log.d("UsbP2035", "حجم PDF: ${pdfBytes.size} بايت")
    android.util.Log.d("UsbP2035", "معلومات الاتصال: ${conn.serial}")
    android.util.Log.d("UsbP2035", "معلومات النقطة: ${ep.address}, ${ep.maxPacketSize}")
    android.util.Log.d("UsbP2035", "معلومات الواجهة: ${intf.id}")

    // اختبار الاتصال أولاً
    try {
      android.util.Log.d("UsbP2035", "اختبار الاتصال...")
      val testBytes = byteArrayOf(0x0A) // بايت اختبار بسيط
      val testResult = conn.bulkTransfer(ep, testBytes, 0, 1, 5000)
      android.util.Log.d("UsbP2035", "نتيجة اختبار الاتصال: $testResult")
      
      if (testResult < 0) {
        android.util.Log.e("UsbP2035", "فشل اختبار الاتصال")
        return false
      }
    } catch (e: Exception) {
      android.util.Log.e("UsbP2035", "خطأ في اختبار الاتصال: ${e.message}")
      return false
    }

    // 1) خزّن PDF مؤقتًا وافتحه بـ PdfRenderer
    val cache = java.io.File(ctx.cacheDir, "r67_${System.currentTimeMillis()}.pdf")
    cache.writeBytes(pdfBytes)

    val pfd = android.os.ParcelFileDescriptor.open(cache, android.os.ParcelFileDescriptor.MODE_READ_ONLY)
    val renderer = android.graphics.pdf.PdfRenderer(pfd)

    // إعدادات دقة الطباعة محسنة (120dpi للسرعة والاستقرار) - أفقي
    val dpi = 120
    val pageWidthPx  = (11.69f * dpi).toInt()  // ~1403 (العرض في الأفقي)
    val pageHeightPx = (8.27f * dpi).toInt()   // ~992 (الارتفاع في الأفقي)

    android.util.Log.d("UsbP2035", "إعدادات الطباعة: DPI=$dpi, العرض=${pageWidthPx}px, الارتفاع=${pageHeightPx}px")

    try {
      android.util.Log.d("UsbP2035", "إرسال أوامر بدء العملية...")
      // تهيئة القناة أولاً
      primeChannel(conn, ep)
      
      // إرسال أوامر بدء العملية مع معالجة الأخطاء
      try {
        bulkSendWith(conn, ep, PclEncoderKtx.jobStart(), intf)
        android.util.Log.d("UsbP2035", "تم إرسال أوامر بدء العملية بنجاح")
      } catch (e: Exception) {
        android.util.Log.e("UsbP2035", "فشل في إرسال أوامر بدء العملية: ${e.message}")
        throw e
      }

      android.util.Log.d("UsbP2035", "عدد الصفحات: ${renderer.pageCount}")
      for (i in 0 until renderer.pageCount) {
        android.util.Log.d("UsbP2035", "معالجة الصفحة $i...")
        renderer.openPage(i).use { page ->
          // استخدام RGB_565 للسرعة بدلاً من ARGB_8888
          val bmp = android.graphics.Bitmap.createBitmap(pageWidthPx, pageHeightPx, android.graphics.Bitmap.Config.RGB_565)
          bmp.eraseColor(android.graphics.Color.WHITE)
          // RENDER_MODE_FOR_DISPLAY للسرعة بدلاً من RENDER_MODE_FOR_PRINT
          page.render(bmp, null, null, android.graphics.pdf.PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)

          android.util.Log.d("UsbP2035", "تحويل الصفحة $i إلى PCL...")
          // 2) حوّل إلى 1-bpp (أبيض/أسود) ثم إلى PCL Raster
          val pclPage = PclEncoderKtx.bitmapToPclPage(bmp, dpi)
          
          try {
            bulkSendWith(conn, ep, pclPage, intf)
            android.util.Log.d("UsbP2035", "تم إرسال الصفحة $i بنجاح")
          } catch (e: Exception) {
            android.util.Log.e("UsbP2035", "فشل في إرسال الصفحة $i: ${e.message}")
            throw e
          }
          
          // تحرير الذاكرة فوراً
          bmp.recycle()
        }
      }

      android.util.Log.d("UsbP2035", "إرسال أوامر إنهاء العملية...")
      // إنهاء PJL
      try {
        bulkSendWith(conn, ep, PclEncoderKtx.jobEnd(), intf)
        android.util.Log.d("UsbP2035", "تم إرسال أوامر إنهاء العملية بنجاح")
      } catch (e: Exception) {
        android.util.Log.e("UsbP2035", "فشل في إرسال أوامر إنهاء العملية: ${e.message}")
        throw e
      }
      
      android.util.Log.d("UsbP2035", "=== تمت الطباعة بنجاح! ===")
    } catch (e: Exception) {
      android.util.Log.e("UsbP2035", "خطأ في طباعة PDF: ${e.message}")
      android.util.Log.e("UsbP2035", "تفاصيل الخطأ: ${e.stackTraceToString()}")
      return false
    } finally {
      renderer.close()
      pfd.close()
      cache.delete()
    }
    return true
  }

  private fun esc(s: String) = byteArrayOf(0x1B) + s.encodeToByteArray()

  private fun primeChannel(conn: UsbDeviceConnection, ep: UsbEndpoint) {
    // بايت بسيط لفتح القناة (يتجاهله PCL)
    android.util.Log.d("UsbP2035", "تهيئة القناة...")
    conn.bulkTransfer(ep, byteArrayOf(0x0A), 0, 1, 1000)
  }

  private fun clearHalt(conn: UsbDeviceConnection, epAddress: Int) {
    // bmRequestType: Host-to-Device | Standard | Endpoint = 0x02
    // bRequest: CLEAR_FEATURE (0x01)
    // wValue: ENDPOINT_HALT (0)
    val result = conn.controlTransfer(0x02, 0x01, 0x0000, epAddress, null, 0, 1000)
    android.util.Log.d("UsbP2035", "clearHalt result: $result")
  }

  private fun bulkSend(bytes: ByteArray) {
    val conn = connection ?: error("No connection")
    val ep = outEp ?: error("No endpoint")
    val intf = intf
    bulkSendWith(conn, ep, bytes, intf)
  }

  private fun bulkSendWith(conn: UsbDeviceConnection, ep: UsbEndpoint, bytes: ByteArray, intf: UsbInterface? = null) {
    val mps = ep.maxPacketSize.coerceAtLeast(64)
    val chunk = (mps * 4).coerceAtMost(512) // تقليل حجم القطعة للاستقرار
    var off = 0
    var total = 0
    var tries = 0
    
    android.util.Log.d("UsbP2035", "بدء إرسال ${bytes.size} بايت عبر USB")
    android.util.Log.d("UsbP2035", "MaxPacketSize: $mps, Chunk: $chunk")
    
    while (off < bytes.size && tries <= 5) { // زيادة عدد المحاولات
      val n = kotlin.math.min(chunk, bytes.size - off)
      var sent: Int
      var chunkTries = 0
      
      do {
        android.util.Log.d("UsbP2035", "إرسال شريحة من $off إلى ${off + n} (حجم: $n)")
        sent = conn.bulkTransfer(ep, bytes, off, n, 15000) // تقليل المهلة
        android.util.Log.d("UsbP2035", "تم إرسال $sent بايت")
        
        if (sent <= 0) {
          android.util.Log.w("UsbP2035", "فشل في إرسال البيانات عند البايت $off، sent=$sent")
          clearHalt(conn, ep.address)
          chunkTries++
          tries++
          
          if (chunkTries == 2 && intf != null) {            // محاولة إنقاذ
            android.util.Log.d("UsbP2035", "محاولة إعادة claim الواجهة...")
            try {
              conn.releaseInterface(intf)
              Thread.sleep(100) // انتظار قصير
              conn.claimInterface(intf, true)
              conn.setInterface(intf)
              android.util.Log.d("UsbP2035", "تم إعادة claim الواجهة بنجاح")
            } catch (e: Exception) {
              android.util.Log.e("UsbP2035", "فشل في إعادة claim الواجهة: ${e.message}")
            }
          }
          if (chunkTries <= 3) Thread.sleep(50) // زيادة وقت الانتظار
        }
      } while (sent <= 0 && chunkTries <= 3)
      
      if (sent <= 0) {
        android.util.Log.e("UsbP2035", "فشل في إرسال البيانات عند البايت $off بعد المحاولات")
        android.util.Log.e("UsbP2035", "حالة الاتصال: ${conn.serial}")
        android.util.Log.e("UsbP2035", "معلومات النقطة: ${ep.address}, ${ep.maxPacketSize}")
        throw Exception("USB send failed at $off after retries")
      }
      
      off += sent
      total += sent
      if (off < bytes.size) Thread.sleep(10) // زيادة وقت الانتظار بين القطع للاستقرار
    }
    
    // تجنّب ZLP
    if (total % mps == 0) {
      android.util.Log.d("UsbP2035", "إرسال بايت حشو لتجنب ZLP")
      conn.bulkTransfer(ep, byteArrayOf(0x0A), 0, 1, 3000)
    }
    
    android.util.Log.d("UsbP2035", "تم إرسال جميع البيانات بنجاح (${total} بايت)")
  }

  companion object {
    fun checkBitmapContent(bmp: android.graphics.Bitmap): Boolean {
      val width = bmp.width
      val height = bmp.height
      val pixels = IntArray(width * height)
      bmp.getPixels(pixels, 0, width, 0, 0, width, height)
      
      // التحقق من وجود أي بكسل غير أبيض
      for (pixel in pixels) {
        if (pixel != android.graphics.Color.WHITE) {
          return true
        }
      }
      return false
    }
  }
}

/** ترميز PCL مبسّط لصفحة اختبار */
object PclEncoder {
  private fun esc(s: String) = byteArrayOf(0x1B) + s.encodeToByteArray()

  fun testPage(): ByteArray {
    val out = java.io.ByteArrayOutputStream()
    // UEL + PJL للدخول PCL
    out.write(esc("%-12345X"))
    out.write("@PJL JOB NAME=\"QAREEB\"\r\n".toByteArray())
    out.write("@PJL ENTER LANGUAGE=PCL\r\n".toByteArray())

    // Reset
    out.write(esc("E"))

    // نص بسيط (لاتيني). العربي لاحقًا كـ Bitmap.
    out.write("Hello from Flutter + USB PCL (HP P2035)\r\n".toByteArray())
    // إخراج صفحة
    out.write(esc("&l0H")) // Form feed

    // إنهاء PJL
    out.write(esc("%-12345X"))
    out.write("@PJL EOJ\r\n".toByteArray())
    out.write(esc("%-12345X"))
    return out.toByteArray()
  }

  fun report67(report: Map<String, Any>, reportDetails: List<Any>, feeDetails: List<Any>): ByteArray {
    val out = java.io.ByteArrayOutputStream()
    
    try {
      android.util.Log.d("UsbP2035", "بدء إنشاء تقرير 67...")
      
      // UEL + PJL للدخول PCL
      out.write(esc("%-12345X"))
      out.write("@PJL JOB NAME=\"REPORT_67\"\r\n".toByteArray())
      out.write("@PJL ENTER LANGUAGE=PCL\r\n".toByteArray())

      // Reset
      out.write(esc("E"))

      // عنوان التقرير
      out.write(esc("&a0L")) // محاذاة لليسار
      out.write(esc("&s18B")) // حجم خط كبير
      val reportNumber = report["report_number"] as? String ?: "غير محدد"
      out.write("تقرير 67 - رقم $reportNumber\r\n".toByteArray())
      out.write(esc("&s12B")) // حجم خط عادي
      out.write("\r\n".toByteArray())

      // تاريخ التقرير
      val reportDate = report["created_at"] as? String ?: ""
      out.write("تاريخ التقرير: $reportDate\r\n".toByteArray())
      out.write("\r\n".toByteArray())

      // إحصائيات عامة
      out.write("إحصائيات عامة:\r\n".toByteArray())
      out.write("• إجمالي الإيصالات: ${reportDetails.size} إيصال\r\n".toByteArray())
      out.write("\r\n".toByteArray())

      // المبالغ المالية
      out.write("المبالغ المالية:\r\n".toByteArray())
      
      // تجميع المبالغ حسب بند الرسوم
      val feeItemTotals = mutableMapOf<String, Double>()
      android.util.Log.d("UsbP2035", "معالجة ${feeDetails.size} بند رسوم...")
      
      for (feeDetail in feeDetails) {
        try {
          val feeDetailMap = feeDetail as? Map<String, Any> ?: emptyMap()
          val feeItemName = feeDetailMap["fee_item_name"] as? String ?: ""
          val amount = (feeDetailMap["amount"] as? Number)?.toDouble() ?: 0.0
          feeItemTotals[feeItemName] = (feeItemTotals[feeItemName] ?: 0.0) + amount
        } catch (e: Exception) {
          android.util.Log.w("UsbP2035", "خطأ في معالجة بند الرسوم: ${e.message}")
        }
      }

      // طباعة تفاصيل بنود الرسوم
      for ((feeItemName, total) in feeItemTotals) {
        out.write("• $feeItemName: ${String.format("%.0f", total)} جنيه\r\n".toByteArray())
      }

      // إجمالي المبالغ
      val grandTotal = feeItemTotals.values.sum()
      out.write("\r\n".toByteArray())
      out.write("• إجمالي المبالغ: ${String.format("%.0f", grandTotal)} جنيه\r\n".toByteArray())
      out.write("\r\n".toByteArray())

      // تفاصيل الإيصالات
      out.write("تفاصيل الإيصالات:\r\n".toByteArray())
      android.util.Log.d("UsbP2035", "معالجة ${reportDetails.size} إيصال...")
      
      for (detail in reportDetails) {
        try {
          val detailMap = detail as? Map<String, Any> ?: emptyMap()
          val receiptNumber = detailMap["receipt_number"] as? Int ?: 0
          val courtName = detailMap["court_name"] as? String ?: ""
          val receivedFrom = detailMap["received_from"] as? String ?: ""
          out.write("• رقم $receiptNumber - $courtName - $receivedFrom\r\n".toByteArray())
        } catch (e: Exception) {
          android.util.Log.w("UsbP2035", "خطأ في معالجة الإيصال: ${e.message}")
        }
      }

      // إخراج صفحة
      out.write(esc("&l0H")) // Form feed

      // إنهاء PJL
      out.write(esc("%-12345X"))
      out.write("@PJL EOJ\r\n".toByteArray())
      out.write(esc("%-12345X"))
      
      android.util.Log.d("UsbP2035", "تم إنشاء تقرير 67 بنجاح")
      
    } catch (e: Exception) {
      android.util.Log.e("UsbP2035", "خطأ في إنشاء تقرير 67: ${e.message}")
      android.util.Log.e("UsbP2035", "تفاصيل الخطأ: ${e.stackTraceToString()}")
      throw e
    }
    
    return out.toByteArray()
  }
}

/** محوّل PCL مبسّط (Raster 1-bpp) */
object PclEncoderKtx {
  private fun esc(s: String) = byteArrayOf(0x1B) + s.encodeToByteArray()

  fun jobStart(): ByteArray {
    val out = java.io.ByteArrayOutputStream()
    
    // PJL Header مع تحسينات - أفقي
    out.write(esc("%-12345X"))
    out.write("@PJL JOB NAME=\"REPORT67\"\r\n".toByteArray())
    out.write("@PJL SET ORIENTATION=LANDSCAPE\r\n".toByteArray()) // تعيين الاتجاه الأفقي
    out.write("@PJL ENTER LANGUAGE=PCL\r\n".toByteArray())
    
    // PCL Initialization محسن - أفقي
    out.write(esc("E"))     // Reset printer
    out.write(esc("&l1O"))  // Landscape orientation (أفقي)
    out.write(esc("&l0E"))  // Top margin mode
    out.write(esc("&a0h0V")) // Cursor home
    
    android.util.Log.d("UsbP2035", "تم إنشاء أوامر بدء العملية بحجم ${out.size()} بايت")
    return out.toByteArray()
  }

  fun jobEnd(): ByteArray {
    val out = java.io.ByteArrayOutputStream()
    
    // PCL End
    out.write(esc("E"))     // Reset printer
    
    // PJL Footer محسن
    out.write(esc("%-12345X"))
    out.write("@PJL EOJ\r\n".toByteArray())
    out.write(esc("%-12345X"))
    
    android.util.Log.d("UsbP2035", "تم إنشاء أوامر إنهاء العملية بحجم ${out.size()} بايت")
    return out.toByteArray()
  }

  /// يحوّل Bitmap ARGB إلى صفحة PCL عند dpi معيّن
  fun bitmapToPclPage(bmp: android.graphics.Bitmap, dpi: Int): ByteArray {
    val w = bmp.width
    val h = bmp.height

    android.util.Log.d("UsbP2035", "=== بدء تحويل Bitmap إلى PCL ===")
    android.util.Log.d("UsbP2035", "تحويل bitmap ${w}x${h} إلى PCL بدرجة وضوح $dpi")
    android.util.Log.d("UsbP2035", "أبعاد الراستر: العرض=${w}px, الارتفاع=${h}px")
    android.util.Log.d("UsbP2035", "إعدادات PCL: Landscape, DPI=$dpi, No Compression")
    android.util.Log.d("UsbP2035", "عدد البايت لكل صف: ${((w + 7) / 8)}")

    val out = java.io.ByteArrayOutputStream()

    // ===== إعدادات أساسية للصفحة - أفقي مع تعريف صحيح للراستر =====
    // هذا القسم يحل مشكلة الطباعة مع طابعات HP P2035
    out.write(esc("&l1O"))          // Landscape orientation (أفقي) - ضروري للاتجاه الصحيح
    out.write(esc("&l0E"))          // Top margin mode
    out.write(esc("*t${dpi}R"))     // Set DPI (120 للاستقرار)
    out.write(esc("&a0h0V"))        // Cursor home position
    
    // ===== تعريف أبعاد الراستر (الحل الرئيسي للمشكلة) =====
    out.write(esc("*p0x0Y"))        // Raster position (0,0) - موضع البداية
    out.write(esc("*r${w}S"))       // Raster width in pixels - عرض الصورة بالبكسل
    out.write(esc("*r${h}T"))       // Raster height in pixels - ارتفاع الصورة بالبكسل
    
    // ===== تأكيد إعدادات الراستر قبل البدء (لضمان التطبيق) =====
    out.write(esc("*r0S"))          // Reset raster width
    out.write(esc("*r0T"))          // Reset raster height
    out.write(esc("*r${w}S"))       // Set raster width again
    out.write(esc("*r${h}T"))       // Set raster height again
    
    // ===== بدء الراستر مع إعدادات محسنة =====
    out.write(esc("*r1A"))          // Start raster graphics
    out.write(esc("*b0M"))          // No compression (مهم للاستقرار مع HP P2035)

    val rowBytes = ((w + 7) / 8)
    val buf = ByteArray(rowBytes)
    val pixels = IntArray(w)

    android.util.Log.d("UsbP2035", "معالجة ${h} صف، ${rowBytes} بايت لكل صف")

    for (y in 0 until h) {
      bmp.getPixels(pixels, 0, w, 0, y, w, 1)
      var i = 0
      var bit = 7
      var b = 0
      var bi = 0
      while (i < w) {
        val px = pixels[i]
        val r = (px shr 16) and 0xFF
        val g = (px shr 8) and 0xFF
        val bl = (px) and 0xFF
        val gray = (r * 299 + g * 587 + bl * 114) / 1000
        val isBlack = gray < 128
        if (isBlack) b = b or (1 shl bit)
        bit--
        if (bit < 0) {
          buf[bi++] = b.toByte()
          bit = 7; b = 0
        }
        i++
      }
      if (bit != 7) { buf[bi++] = b.toByte() }

      // أرسل السطر
      out.write(esc("*b${rowBytes}W"))
      out.write(buf, 0, rowBytes)
      
      // إضافة تأخير صغير كل 50 سطر لتجنب overflow (تقليل من 100)
      if (y % 50 == 0) {
        Thread.sleep(2) // زيادة التأخير قليلاً
      }
    }

    // نهاية الصفحة مع أوامر إضافية للاستقرار
    out.write(esc("*rB"))   // End raster graphics (مهم جداً)
    Thread.sleep(10)       // تأخير بعد إنهاء الراستر
    out.write(esc("&l0H"))  // Eject page
    Thread.sleep(10)       // تأخير بعد إخراج الصفحة
    out.write(esc("E"))     // Reset printer (يضمن تنظيف الحالة)

    android.util.Log.d("UsbP2035", "=== انتهاء تحويل Bitmap إلى PCL ===")
    android.util.Log.d("UsbP2035", "تم إنشاء صفحة PCL بحجم ${out.size()} بايت")
    android.util.Log.d("UsbP2035", "عدد الصفوف المعالجة: $h")
    android.util.Log.d("UsbP2035", "إجمالي البايت المرسل: ${out.size()}")
    return out.toByteArray()
  }

  private fun checkBitmapContent(bmp: android.graphics.Bitmap): Boolean {
    val width = bmp.width
    val height = bmp.height
    val pixels = IntArray(width * height)
    bmp.getPixels(pixels, 0, width, 0, 0, width, height)
    
    // التحقق من وجود أي بكسل غير أبيض
    for (pixel in pixels) {
      if (pixel != android.graphics.Color.WHITE) {
        return true
      }
    }
    return false
  }
}
