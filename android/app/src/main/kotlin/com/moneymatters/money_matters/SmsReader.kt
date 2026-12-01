package com.moneymatters.money_matters

import android.content.Context
import android.net.Uri

object SmsReader {
    fun readInbox(context: Context, sinceMillis: Long?, limit: Int): List<Map<String, Any?>> {
        val messages = mutableListOf<Map<String, Any?>>()
        val projection = arrayOf("_id", "address", "body", "date")
        val selection = if (sinceMillis != null) "date >= ?" else null
        val arguments = sinceMillis?.let { arrayOf(it.toString()) }

        context.contentResolver.query(
            Uri.parse("content://sms/inbox"),
            projection,
            selection,
            arguments,
            if (sinceMillis == null) "date DESC, _id DESC" else "date ASC, _id ASC",
        )?.use { cursor ->
            val idIndex = cursor.getColumnIndexOrThrow("_id")
            val addressIndex = cursor.getColumnIndexOrThrow("address")
            val bodyIndex = cursor.getColumnIndexOrThrow("body")
            val dateIndex = cursor.getColumnIndexOrThrow("date")
            while (cursor.moveToNext() && messages.size < limit.coerceIn(1, 5000)) {
                messages.add(
                    mapOf(
                        "id" to cursor.getString(idIndex),
                        "sender" to (cursor.getString(addressIndex) ?: ""),
                        "body" to (cursor.getString(bodyIndex) ?: ""),
                        "receivedAtMillis" to cursor.getLong(dateIndex),
                    ),
                )
            }
        }
        return messages
    }
}
