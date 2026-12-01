package com.moneymatters.money_matters

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.provider.Telephony
import java.util.UUID

class SmsReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return
        val parts = Telephony.Sms.Intents.getMessagesFromIntent(intent)
        if (parts.isEmpty()) return
        val message = mapOf(
            "id" to UUID.randomUUID().toString(),
            "sender" to (parts.first().originatingAddress ?: ""),
            "body" to parts.joinToString(separator = "") { it.messageBody ?: "" },
            "receivedAtMillis" to parts.minOf { it.timestampMillis },
        )
        SmsChannel.publish(message)
    }
}
