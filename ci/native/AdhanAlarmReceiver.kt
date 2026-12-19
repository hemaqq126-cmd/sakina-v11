package com.sakina.sakina

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

/**
 * Fired by the exact alarm Android holds for a prayer. It starts the playback
 * service, which owns the audio and the foreground notification.
 */
class AdhanAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val service = Intent(context, AdhanPlaybackService::class.java).apply {
            putExtra("label", intent.getStringExtra("label") ?: "")
        }
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(service)
            } else {
                context.startService(service)
            }
        } catch (_: Exception) {
            // Android may refuse a background start; nothing safe to do here.
        }
    }
}
