package com.sakina.sakina

import android.Manifest
import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

class MainActivity : FlutterActivity() {

    private val channelName = "sakina/native"
    private var pendingLocation: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "locate" -> locate(result)
                    "exactAlarmGranted" -> result.success(exactAlarmGranted())
                    "openExactAlarmSettings" -> {
                        openExactAlarmSettings()
                        result.success(null)
                    }
                    "requestNotification" -> {
                        requestNotification()
                        result.success(null)
                    }
                    "scheduleAdhan" -> {
                        val at = call.argument<List<Number>>("at") ?: emptyList()
                        val labels = call.argument<List<String>>("labels") ?: emptyList()
                        schedule(at.map { it.toLong() }, labels)
                        result.success(null)
                    }
                    "cancelAdhan" -> {
                        cancelAll()
                        result.success(null)
                    }
                    "playAdhanNow" -> {
                        startAdhanService()
                        result.success(null)
                    }
                    "stopAdhan" -> {
                        stopService(Intent(this, AdhanPlaybackService::class.java))
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    // ---------------------------------------------------------------- location

    private fun hasLocationPermission(): Boolean =
        ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_COARSE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED ||
            ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED

    private fun locate(result: MethodChannel.Result) {
        if (!hasLocationPermission()) {
            pendingLocation = result
            ActivityCompat.requestPermissions(
                this,
                arrayOf(
                    Manifest.permission.ACCESS_FINE_LOCATION,
                    Manifest.permission.ACCESS_COARSE_LOCATION
                ),
                4101
            )
            return
        }
        result.success(readLocation())
    }

    private fun readLocation(): String? {
        val lm = getSystemService(Context.LOCATION_SERVICE) as? LocationManager ?: return null
        var best: Location? = null
        try {
            for (provider in lm.getProviders(true)) {
                val l = lm.getLastKnownLocation(provider) ?: continue
                if (best == null || l.time > best!!.time) best = l
            }
        } catch (_: SecurityException) {
            return null
        } catch (_: Exception) {
            return null
        }
        val loc = best ?: return null
        return "${loc.latitude},${loc.longitude}"
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 4101) {
            val r = pendingLocation
            pendingLocation = null
            r?.success(readLocation())
        }
    }

    // ------------------------------------------------------------ permissions

    private fun exactAlarmGranted(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        return am.canScheduleExactAlarms()
    }

    private fun openExactAlarmSettings() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return
        try {
            startActivity(
                Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM)
                    .setData(Uri.parse("package:$packageName"))
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
        } catch (_: Exception) {
            try {
                startActivity(
                    Intent(Settings.ACTION_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                )
            } catch (_: Exception) {
            }
        }
    }

    private fun requestNotification() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        ) return
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            4102
        )
    }

    // ---------------------------------------------------------------- alarms

    private fun pendingIntent(at: Long, label: String): PendingIntent {
        val intent = Intent(this, AdhanAlarmReceiver::class.java).apply {
            putExtra("label", label)
            data = Uri.parse("sakina://adhan/$at")
        }
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            flags = flags or PendingIntent.FLAG_IMMUTABLE
        }
        val code = (at % Int.MAX_VALUE).toInt()
        return PendingIntent.getBroadcast(this, code, intent, flags)
    }

    private fun schedule(times: List<Long>, labels: List<String>) {
        val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val now = System.currentTimeMillis()

        // Keep the list so a reboot can put the alarms back.
        val store = JSONArray()
        for (i in times.indices) {
            if (times[i] <= now) continue
            store.put(JSONObject().put("at", times[i]).put("label", labels.getOrNull(i) ?: ""))
        }
        getSharedPreferences("sakina_alarms", MODE_PRIVATE)
            .edit().putString("list", store.toString()).apply()

        setAlarms(store, am)
    }

    private fun setAlarms(store: JSONArray, am: AlarmManager) {
        val exact = exactAlarmGranted()
        for (i in 0 until store.length()) {
            val o = store.optJSONObject(i) ?: continue
            val at = o.optLong("at")
            val label = o.optString("label")
            if (at <= System.currentTimeMillis()) continue
            val pi = pendingIntent(at, label)
            try {
                if (exact) {
                    am.setAlarmClock(AlarmManager.AlarmClockInfo(at, pi), pi)
                } else {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
                }
            } catch (_: SecurityException) {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            } catch (_: Exception) {
            }
        }
    }

    private fun cancelAll() {
        val prefs = getSharedPreferences("sakina_alarms", MODE_PRIVATE)
        val raw = prefs.getString("list", null)
        if (raw != null) {
            try {
                val store = JSONArray(raw)
                val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
                for (i in 0 until store.length()) {
                    val o = store.optJSONObject(i) ?: continue
                    am.cancel(pendingIntent(o.optLong("at"), o.optString("label")))
                }
            } catch (_: Exception) {
            }
        }
        prefs.edit().putString("list", "[]").apply()
        stopService(Intent(this, AdhanPlaybackService::class.java))
    }

    private fun startAdhanService() {
        val intent = Intent(this, AdhanPlaybackService::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(intent)
        } else {
            startService(intent)
        }
    }
}
