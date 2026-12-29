package com.moneymatters.money_matters

import android.content.Context
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

object SmsChannel : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private const val methodChannelName = "com.moneymatters/sms"
    private const val eventChannelName = "com.moneymatters/sms_events"

    private lateinit var applicationContext: Context
    private var eventSink: EventChannel.EventSink? = null

    fun configure(context: Context, messenger: BinaryMessenger, live: Boolean = true) {
        applicationContext = context.applicationContext
        MethodChannel(
            messenger,
            methodChannelName,
            io.flutter.plugin.common.StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue(),
        ).setMethodCallHandler(this)
        if (live) EventChannel(messenger, eventChannelName).setStreamHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isSupported" -> result.success(true)
            "scanInbox" -> {
                val sinceMillis = call.argument<Number>("sinceMillis")?.toLong()
                val limit = call.argument<Number>("limit")?.toInt() ?: 1000
                try {
                    result.success(SmsReader.readInbox(applicationContext, sinceMillis, limit, call.argument<Number>("afterDate")?.toLong(), call.argument<String>("afterId")))
                } catch (error: SecurityException) {
                    result.error("permission_denied", "SMS permission is required.", null)
                } catch (error: Exception) {
                    result.error("scan_failed", error.message, null)
                }
            }
            else -> result.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    fun detach() { eventSink = null }
    fun publish(message: Map<String, Any?>): Boolean {
        val sink = eventSink ?: return false
        sink.success(message)
        return true
    }
}
