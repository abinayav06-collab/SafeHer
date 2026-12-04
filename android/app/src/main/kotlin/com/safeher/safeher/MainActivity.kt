package com.safeher.safeher

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Telephony
import android.telephony.SmsManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * SMS bridge for the SOS feature:
 *  - sendSms: sends the text directly with SmsManager (needs the SEND_SMS permission)
 *  - openComposer: opens the device's default SMS app (never a chooser) with the text pre-filled
 *  - hasSmsPermission / requestSmsPermission: runtime permission handling
 */
class MainActivity : FlutterActivity() {
    private val channelName = "com.safeher.safeher/sms"
    private val smsPermissionRequestCode = 4242
    private var pendingPermissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result -> handle(call, result) }
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "hasSmsPermission" -> result.success(hasSmsPermission())
            "requestSmsPermission" -> requestSmsPermission(result)
            "sendSms" -> {
                val number = call.argument<String>("number")
                val message = call.argument<String>("message")
                if (number.isNullOrBlank() || message.isNullOrEmpty()) {
                    result.error("bad_args", "number and message are required", null)
                } else {
                    sendSms(number, message, result)
                }
            }
            "openComposer" -> {
                val number = call.argument<String>("number") ?: ""
                val message = call.argument<String>("message") ?: ""
                openComposer(number, message, result)
            }
            else -> result.notImplemented()
        }
    }

    private fun hasSmsPermission(): Boolean =
        ContextCompat.checkSelfPermission(this, Manifest.permission.SEND_SMS) ==
            PackageManager.PERMISSION_GRANTED

    private fun requestSmsPermission(result: MethodChannel.Result) {
        if (hasSmsPermission()) {
            result.success(true)
            return
        }
        pendingPermissionResult?.success(false)
        pendingPermissionResult = result
        ActivityCompat.requestPermissions(
            this, arrayOf(Manifest.permission.SEND_SMS), smsPermissionRequestCode
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == smsPermissionRequestCode) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermissionResult?.success(granted)
            pendingPermissionResult = null
        }
    }

    private fun sendSms(number: String, message: String, result: MethodChannel.Result) {
        if (!hasSmsPermission()) {
            result.error("no_permission", "SEND_SMS permission not granted", null)
            return
        }
        try {
            val smsManager: SmsManager =
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    getSystemService(SmsManager::class.java)
                } else {
                    @Suppress("DEPRECATION")
                    SmsManager.getDefault()
                }
            val parts = smsManager.divideMessage(message)
            if (parts.size > 1) {
                smsManager.sendMultipartTextMessage(number, null, parts, null, null)
            } else {
                smsManager.sendTextMessage(number, null, message, null, null)
            }
            result.success(true)
        } catch (e: Exception) {
            result.error("send_failed", e.message, null)
        }
    }

    private fun openComposer(number: String, message: String, result: MethodChannel.Result) {
        try {
            val intent = Intent(Intent.ACTION_SENDTO, Uri.parse("smsto:" + Uri.encode(number)))
            intent.putExtra("sms_body", message)
            // Target the default SMS app (e.g. Google Messages) so no "Open with" chooser appears.
            val defaultSms = Telephony.Sms.getDefaultSmsPackage(this)
            if (defaultSms != null) intent.setPackage(defaultSms)
            startActivity(intent)
            result.success(true)
        } catch (e: Exception) {
            result.error("compose_failed", e.message, null)
        }
    }
}
