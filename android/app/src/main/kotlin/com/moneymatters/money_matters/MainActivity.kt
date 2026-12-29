package com.moneymatters.money_matters

import android.app.NotificationManager
import android.content.ComponentName
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.activity.result.IntentSenderRequest
import androidx.activity.result.contract.ActivityResultContracts
import com.google.android.gms.auth.api.identity.AuthorizationRequest
import com.google.android.gms.auth.api.identity.Identity
import com.google.android.gms.common.api.Scope
import com.tom_roush.pdfbox.android.PDFBoxResourceLoader
import com.tom_roush.pdfbox.pdmodel.PDDocument
import com.tom_roush.pdfbox.pdmodel.encryption.InvalidPasswordException
import com.tom_roush.pdfbox.text.PDFTextStripper
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : FlutterFragmentActivity() {
    private var pending: MethodChannel.Result? = null
    private val gmail = registerForActivityResult(ActivityResultContracts.StartIntentSenderForResult()) { action ->
        val reply = pending ?: return@registerForActivityResult
        pending = null
        val data = action.data
        if (action.resultCode != RESULT_OK || data == null) {
            reply.success(null)
        } else try {
            reply.success(Identity.getAuthorizationClient(this).getAuthorizationResultFromIntent(data).accessToken)
        } catch (_: Exception) {
            reply.error("gmail","Google authorization failed",null)
        }
    }
    private fun authorize(interactive: Boolean, result: MethodChannel.Result) {
        if (pending != null) {
            result.error("busy","Sign-in already open",null)
            return
        }
        pending = result
        val request = AuthorizationRequest.builder().setRequestedScopes(
            listOf(Scope("https://www.googleapis.com/auth/gmail.readonly"))).build()
        Identity.getAuthorizationClient(this).authorize(request)
            .addOnSuccessListener { grant ->
                if (pending !== result) return@addOnSuccessListener
                val intent = grant.pendingIntent
                if (interactive && grant.hasResolution() && intent != null) {
                    try {
                        gmail.launch(IntentSenderRequest.Builder(intent.intentSender).build())
                    } catch (_: Exception) {
                        pending = null
                        result.error("gmail","Could not open consent",null)
                    }
                } else {
                    pending = null
                    result.success(grant.accessToken)
                }
            }.addOnFailureListener {
                pending = null
                result.error("gmail","Check Android OAuth registration and Google Play services",null)
            }
    }
    private fun hasAccess(): Boolean {
        val component = ComponentName(this, FinanceNotifications::class.java)
        if (Build.VERSION.SDK_INT >= 27) {
            return getSystemService(NotificationManager::class.java).isNotificationListenerAccessGranted(component)
        }
        return Settings.Secure.getString(contentResolver, "enabled_notification_listeners")
            ?.split(':')?.any { ComponentName.unflattenFromString(it) == component } == true
    }
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        SmsChannel.configure(this, messenger)
        val channel = MethodChannel(messenger, "com.moneymatters/imports")
        InboxQueue.onWorkerComplete = { channel.invokeMethod("workerComplete",null) }
        InboxQueue.onAvailable = { channel.invokeMethod("available",null) }
        val context = applicationContext
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "gmail" -> authorize(call.arguments == true, result)
                "settings", "googleSettings" -> try {
                    startActivity(if(call.method == "settings") Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
                        else Intent(Intent.ACTION_VIEW,Uri.parse("https://myaccount.google.com/connections")))
                    result.success(null)
                } catch (_: Exception) { result.error("settings","Could not open settings",null) }
                "access" -> result.success(mapOf("access" to hasAccess(),
                    "apps" to InboxQueue.supported, "enabled" to InboxQueue.enabled(context).toList(),
                    "missed" to InboxQueue.missed(context)))
                "select","read","ack" -> InboxQueue.handle(context,call,result)
                "categoryNotice" -> try {
                    CategoryNotice.show(context,call.arguments == true)
                    result.success(null)
                } catch (_: Exception) { result.error("notification","Check notification settings",null) }
                "pdf" -> pdfWorker.execute {
                    try {
                        PDFBoxResourceLoader.init(context)
                        val bytes = requireNotNull(call.argument<ByteArray>("bytes"))
                        require(bytes.size <= 8 * 1024 * 1024)
                        PDDocument.load(bytes, call.argument<String>("password").orEmpty()).use { document ->
                            require(document.numberOfPages in 1..100 && document.currentAccessPermission.canExtractContent())
                            val stripper = PDFTextStripper().apply { sortByPosition = true }
                            val text = StringBuilder()
                            for (page in 1..document.numberOfPages) {
                                stripper.startPage = page
                                stripper.endPage = page
                                text.appendLine(stripper.getText(document))
                                require(text.length <= 1500000)
                            }
                            result.success(text.toString())
                        }
                    } catch (_: InvalidPasswordException) {
                        result.error("password","Enter the statement password",null)
                    } catch (_: Exception) {
                        result.error("pdf","Could not read this statement",null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        InboxQueue.onAvailable = null
        InboxQueue.onWorkerComplete = null
        SmsChannel.detach()
        pending = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
    companion object { private val pdfWorker = Executors.newSingleThreadExecutor() }
}
