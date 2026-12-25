package com.kharcha.app

import android.Manifest
import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var credentialResult: MethodChannel.Result? = null
    private var notificationResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.kharcha.app/device")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "authenticate" -> {
                        val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
                        if (!(if (Build.VERSION.SDK_INT >= 23) km.isDeviceSecure else km.isKeyguardSecure) || credentialResult != null) {
                            result.success(false)
                        } else {
                            val intent = km.createConfirmDeviceCredentialIntent("Unlock Kharcha", "Confirm your device screen lock")
                            if (intent == null) result.success(false)
                            else {
                                credentialResult = result
                                startActivityForResult(intent, 7321)
                            }
                        }
                    }
                    "requestNotifications" -> {
                        if (Build.VERSION.SDK_INT < 33 || checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) {
                            result.success(true)
                        } else if (notificationResult != null) {
                            result.success(false)
                        } else {
                            notificationResult = result
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 7322)
                        }
                    }
                    "scheduleReminders" -> {
                        @Suppress("UNCHECKED_CAST")
                        val reminders = call.arguments as? List<Map<String, Any>> ?: emptyList()
                        ReminderReceiver.replace(this, reminders)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == 7321) {
            credentialResult?.success(resultCode == RESULT_OK)
            credentialResult = null
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 7322) {
            notificationResult?.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
            notificationResult = null
        }
    }
}
