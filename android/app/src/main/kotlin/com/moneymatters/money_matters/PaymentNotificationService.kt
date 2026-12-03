package com.moneymatters.money_matters

import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.app.Notification

class PaymentNotificationService : NotificationListenerService() {
    companion object {
        private val allowed = setOf("com.google.android.apps.nbu.paisa.user", "com.phonepe.app", "net.one97.paytm", "in.org.npci.upiapp", "in.amazon.mShop.android.shopping", "com.sbi.lotusintouch", "com.csam.icici.bank.imobile", "com.axis.mobile", "com.snapwork.hdfc")
        private val queue = LinkedHashMap<String, Map<String, Any>>()
        @Synchronized fun snapshot(): List<Map<String, Any>> = queue.values.toList()
        @Synchronized fun clear() = queue.clear()
        @Synchronized private fun capture(key: String, item: Map<String, Any>) {
            queue[key] = item
            while (queue.size > 100) queue.remove(queue.keys.first())
        }
    }
    override fun onNotificationPosted(sbn: StatusBarNotification) {
        if (sbn.packageName !in allowed) return
        val extras = sbn.notification.extras
        val body = (extras.getCharSequence(Notification.EXTRA_BIG_TEXT)
            ?: extras.getCharSequence(Notification.EXTRA_TEXT))?.toString() ?: return
        if (body.length > 2048 || !Regex("₹|\\bINR\\b|\\bRs\\b", RegexOption.IGNORE_CASE).containsMatchIn(body)) return
        if (Regex("\\b(otp|password|verification code)\\b", RegexOption.IGNORE_CASE).containsMatchIn(body)) return
        if (!Regex("\\b(paid|sent|debited|received|credited)\\b", RegexOption.IGNORE_CASE).containsMatchIn(body)) return
        capture(sbn.key, mapOf("packageName" to sbn.packageName, "text" to body, "time" to sbn.postTime))
    }
    override fun onListenerDisconnected() {
        clear()
        super.onListenerDisconnected()
    }
}
