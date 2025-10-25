package com.example.jud_e15.usb;

import android.hardware.usb.UsbDevice;
import android.util.Log;

public class UsbRepo {
    private static final String TAG = "UsbRepo";
    private static UsbDevice currentDevice = null;

    public static void setDevice(UsbDevice device) {
        currentDevice = device;
        Log.d(TAG, "USB device stored: " + device.getDeviceName());
    }

    public static UsbDevice currentDevice() {
        return currentDevice;
    }

    public static void clearDevice() {
        currentDevice = null;
        Log.d(TAG, "USB device cleared");
    }
}
