package com.moneymatters.money_matters

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.core.app.NotificationCompat
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

object CategoryNotice {
    private const val channelId = "payee_categories"
    private const val noticeId = 2301
    fun show(context: Context, needed: Boolean) {
        val manager = context.getSystemService(NotificationManager::class.java)
        if (!needed) {
            manager.cancel(noticeId)
            return
        }
        if (Build.VERSION.SDK_INT >= 33 &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(NotificationChannel(
                channelId, "New payees", NotificationManager.IMPORTANCE_HIGH
            ).apply { description = "Choose a category for a new payment" })
        }
        val open = PendingIntent.getActivity(context, noticeId,
            Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val notice = NotificationCompat.Builder(context, channelId)
            .setSmallIcon(R.drawable.ic_payment_notice)
            .setContentTitle("Choose a payment category")
            .setContentText("Tap to categorize a new payee in Money Matters.")
            .setContentIntent(open).setAutoCancel(true).setOnlyAlertOnce(true)
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .addAction(0, "Choose category", open)
            .build()
        manager.notify(noticeId, notice)
    }
}

// Android starts this short job only for a new payment event when the app's
// event channel is absent. Job extras never contain any SMS or financial data.
class PaymentJob : JobService() {
    private var engine: FlutterEngine? = null
    private var current: JobParameters? = null
    private val handler = Handler(Looper.getMainLooper())
    private val timeout = Runnable { finish(true) }

    override fun onStartJob(params: JobParameters): Boolean {
        if (current != null) return false
        current = params
        val ctx = applicationContext
        try {
            val worker = FlutterEngine(ctx)
            engine = worker
            val messenger = worker.dartExecutor.binaryMessenger
            SmsChannel.configure(ctx, messenger, false)
            val channel = MethodChannel(messenger, "com.moneymatters/imports")
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "read", "ack" -> InboxQueue.handle(ctx, call, result)
                    "complete" -> {
                        val ok = call.argument<Boolean>("success") == true
                        if (ok && InboxQueue.onAvailable == null) {
                            try { CategoryNotice.show(ctx, call.argument<Boolean>("pending") == true) }
                            catch (_: Exception) { /* The in-app picker is still available. */ }
                        }
                        result.success(null)
                        handler.post { if (current === params) finish(!ok) }
                    }
                    else -> result.notImplemented()
                }
            }
            val path = FlutterInjector.instance().flutterLoader().findAppBundlePath()
            worker.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint(path, "paymentWorker"))
            handler.postDelayed(timeout, 45000L)
        } catch (_: Exception) {
            dispose()
            return false
        }
        return true
    }

    private fun finish(retry: Boolean) {
        val params = current ?: return
        dispose()
        InboxQueue.onWorkerComplete?.invoke()
        jobFinished(params, retry && System.currentTimeMillis() - params.extras.getLong("start") < 600000L)
    }
    private fun dispose() {
        handler.removeCallbacks(timeout)
        current = null
        engine?.destroy()
        engine = null
    }
    override fun onStopJob(params: JobParameters): Boolean {
        if (current === params) dispose()
        return System.currentTimeMillis() - params.extras.getLong("start") < 600000L
    }
    companion object {
        private const val jobId = 9302
        fun schedule(context: Context) {
            try {
                val extras = android.os.PersistableBundle().apply { putLong("start", System.currentTimeMillis()) }
                val job = JobInfo.Builder(jobId, ComponentName(context, PaymentJob::class.java))
                    .setMinimumLatency(1500L).setOverrideDeadline(5000L)
                    .setExtras(extras).build()
                context.getSystemService(JobScheduler::class.java).schedule(job)
            } catch (_: Exception) {
                // On-device catch-up reads the inbox and the pending queue on resume.
            }
        }
    }
}
