package com.sakina.sakina

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import org.json.JSONArray

/**
 * After a restart Android forgets every alarm. This puts the stored prayer
 * alarms back so the adhan does not silently stop working.
 */
class BootReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        if (action != Intent.ACTION_BOOT_COMPLETED &&
            action != "android.intent.action.QUICKBOOT_POWERON" &&
            action != Intent.ACTION_MY_PACKAGE_REPLACED
        ) return

        val raw = context.getSharedPreferences("sakina_alarms", Context.MODE_PRIVATE)
            .getString("list", null) ?: return
        val store = try {
            JSONArray(raw)
        } catch (_: Exception) {
            return
        }
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val exact = if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) true
        else am.canScheduleExactAlarms()
        val now = System.currentTimeMillis()

        for (i in 0 until store.length()) {
            val o = store.optJSONObject(i) ?: continue
            val at = o.optLong("at")
            val label = o.optString("label")
            if (at <= now) continue
            val pi = pending(context, at, label)
            try {
                if (exact) {
                    am.setAlarmClock(AlarmManager.AlarmClockInfo(at, pi), pi)
                } else {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
                }
            } catch (_: Exception) {
            }
        }
    }

    private fun pending(context: Context, at: Long, label: String): PendingIntent {
        val intent = Intent(context, AdhanAlarmReceiver::class.java).apply {
            putExtra("label", label)
            data = Uri.parse("sakina://adhan/$at")
        }
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            flags = flags or PendingIntent.FLAG_IMMUTABLE
        }
        return PendingIntent.getBroadcast(context, (at % Int.MAX_VALUE).toInt(), intent, flags)
    }
}
