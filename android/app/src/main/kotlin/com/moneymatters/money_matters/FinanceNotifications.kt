package com.moneymatters.money_matters

import android.app.Notification
import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Base64
import java.security.KeyStore
import java.util.UUID
import java.util.concurrent.Executors
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class FinanceNotifications : NotificationListenerService() {
    override fun onNotificationPosted(item: StatusBarNotification) {
        val app = item.packageName
        if (!InboxQueue.enabled(this).contains(app)) return
        val notification = item.notification
        if (notification.flags and Notification.FLAG_GROUP_SUMMARY != 0) return
        val data = notification.extras
        val title = data.getCharSequence(Notification.EXTRA_TITLE)?.toString().orEmpty()
        val body = (data.getCharSequence(Notification.EXTRA_BIG_TEXT)
            ?: data.getCharSequence(Notification.EXTRA_TEXT))?.toString().orEmpty()
        val text = listOf(title, body).distinct().joinToString(" ").take(1500)
        if (!currency.containsMatchIn(text) || privateCode.containsMatchIn(text) ||
            !payment.containsMatchIn(text)) return
        val time = item.postTime
        val context = applicationContext
        InboxQueue.worker.execute {
            if (app !in InboxQueue.enabled(context)) return@execute
            try {
                InboxQueue.add(context, app, time, text)
                android.os.Handler(mainLooper).post {
                    InboxQueue.onAvailable?.invoke() ?: PaymentJob.schedule(context)
                }
            } catch (_: Exception) {
                InboxQueue.reportMiss(context)
            }
        }
    }

    companion object {
        val currency = Regex("""(?:₹|\bINR|\bRs\.?)\s*[\d,]""", RegexOption.IGNORE_CASE)
        val payment = Regex("""\b(sent|spent|credited|received|paid|debited|deducted|charged|deposited|refund(?:ed)?|payment|withdrawn|transaction|reversed|cashback)\b""", RegexOption.IGNORE_CASE)
        val privateCode = Regex("""\b(otp|verification code|passcode|one.time password|do not share|security code|pin)\b""", RegexOption.IGNORE_CASE)
    }
}

// One serial writer. Entries survive engine shutdown until Flutter acknowledges
// a committed import. Never persist cleartext notification bodies.
object InboxQueue {
    val worker = Executors.newSingleThreadExecutor()
    var onWorkerComplete: (() -> Unit)? = null
    fun handle(context: Context, call: io.flutter.plugin.common.MethodCall, result: io.flutter.plugin.common.MethodChannel.Result) {
        worker.execute {
            try {
                when (call.method) {
                    "read" -> result.success(read(context))
                    else -> {
                        val values = (call.arguments as? List<*>)?.filterIsInstance<String>().orEmpty()
                        if (call.method == "ack") ack(context,values) else select(context,values)
                        result.success(null)
                    }
                }
            } catch (_: Exception) { result.error("queue","Could not update alerts",null) }
        }
    }
    var onAvailable: (() -> Unit)? = null
    private const val alias = "money_matters_alert_queue_v1"
    val supported = linkedMapOf(
        "com.google.android.apps.nbu.paisa.user" to "Google Pay",
        "com.phonepe.app" to "PhonePe",
        "net.one97.paytm" to "Paytm",
        "in.org.npci.upiapp" to "BHIM",
        "com.dreamplug.androidapp" to "CRED",
        "com.snapwork.hdfc" to "HDFC Bank",
        "com.csam.icici.bank.imobile" to "ICICI Bank",
        "com.sbi.lotusintouch" to "SBI YONO",
        "com.axis.mobile" to "Axis Bank",
        "com.msf.kbank.mobile" to "Kotak Mahindra Bank",
        "com.idfcfirstbank.optimus" to "IDFC FIRST Bank",
        "com.google.android.gm" to "Gmail",
        "com.microsoft.office.outlook" to "Outlook"
    )
    private fun prefs(context: Context) = context.getSharedPreferences("alert_queue", Context.MODE_PRIVATE)
    fun enabled(context: Context): Set<String> =
        prefs(context).getStringSet("allowed", emptySet()).orEmpty().intersect(supported.keys)
    fun select(context: Context, apps: List<String>) {
        val chosen = apps.intersect(supported.keys)
        val edit = prefs(context).edit().putStringSet("allowed", chosen)
        for (key in ids(context)) if (key.substringAfter('|').substringBefore('|') !in chosen) edit.remove(key)
        edit.commit()
    }
    fun reportMiss(context: Context) { prefs(context).edit().putBoolean("missed",true).apply() }
    fun missed(context: Context) = prefs(context).getBoolean("missed",false)
    private fun ids(context: Context) = prefs(context).all.keys.filter { it.contains('|') }.sorted()
    private fun key(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        return store.getKey(alias,null) as? SecretKey ?: KeyGenerator.getInstance(
            KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore"
        ).apply {
            init(KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build())
        }.generateKey()
    }
    fun add(context: Context, app: String, time: Long, body: String) {
        val id = time.toString() + "|" + app + "|" + UUID.randomUUID()
        val cipher = Cipher.getInstance("AES/GCM/NoPadding").apply {
            init(Cipher.ENCRYPT_MODE, key())
            updateAAD(id.toByteArray())
        }
        val payload = Base64.encodeToString(cipher.iv + cipher.doFinal(body.toByteArray()),Base64.NO_WRAP)
        val edit = prefs(context).edit()
        val ids = ids(context)
        for (old in ids.take((ids.size - 249).coerceAtLeast(0))) edit.remove(old).putBoolean("missed", true)
        if (!edit.putString(id,payload).commit()) reportMiss(context)
    }
    fun read(context: Context): List<Map<String,Any>> {
        val chosen = enabled(context)
        return ids(context).mapNotNull { id ->
            val app = id.substringAfter('|').substringBefore('|')
            val time = id.substringBefore('|').toLongOrNull() ?: 0L
            if (app !in chosen || time < System.currentTimeMillis() - 7L * 86400000) {
                ack(context,listOf(id))
                reportMiss(context)
                return@mapNotNull null
            }
            try {
                val bytes = Base64.decode(prefs(context).getString(id,""), Base64.NO_WRAP)
                val cipher = Cipher.getInstance("AES/GCM/NoPadding").apply {
                    init(Cipher.DECRYPT_MODE,key(),GCMParameterSpec(128,bytes,0,12))
                    updateAAD(id.toByteArray())
                }
                mapOf("id" to id, "sender" to supported.getValue(app),
                    "receivedAtMillis" to time, "body" to String(cipher.doFinal(bytes,12,bytes.size-12),Charsets.UTF_8))
            } catch (_: Exception) {
                reportMiss(context)
                ack(context,listOf(id))
                null
            }
        }
    }
    fun ack(context: Context, ids: List<String>) {
        val edit = prefs(context).edit()
        ids.filter { it.contains('|') }.forEach { edit.remove(it) }
        edit.commit()
    }
}
