package com.moneymatters.money_matters

import android.content.Intent
import android.provider.Settings
import io.flutter.plugin.common.MethodChannel
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        SmsChannel.configure(this, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "money_matters/payment_notifications").setMethodCallHandler { call, result ->
            when (call.method) {
                "settings" -> { startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)); result.success(null) }
                "snapshot" -> result.success(PaymentNotificationService.snapshot())
                "clear" -> { PaymentNotificationService.clear(); result.success(null) }
                else -> result.notImplemented()
            }
        }
    }
}
