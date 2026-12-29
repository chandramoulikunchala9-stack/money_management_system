package com.moneymatters.money_matters

import android.content.Context
import android.net.Uri

object SmsReader {
    fun readInbox(context: Context, sinceMillis: Long?, limit: Int, afterDate: Long?, afterId: String?): List<Map<String, Any?>> {
        val messages = mutableListOf<Map<String, Any?>>()
        val projection = arrayOf("_id", "address", "body", "date")
        val paged = afterDate != null && afterId != null
        val selection = if (paged) "(date > ? OR (date = ? AND _id > ?))" else "date >= ?"
        val arguments = if (paged) arrayOf(afterDate.toString(), afterDate.toString(), afterId!!)
                        else arrayOf((sinceMillis ?: 0).toString())

        context.contentResolver.query(
            Uri.parse("content://sms/inbox"),
            projection,
            selection,
            arguments,
            "date ASC, _id ASC",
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
