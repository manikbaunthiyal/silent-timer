package com.manik.silenttimer.silent_timer

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import android.util.Log

object SilentTimerManager {

    private const val TAG = "SilentTimer"
    private const val PREFS = "silent_timer_prefs"
    private const val KEY_PREVIOUS_MODE = "previous_mode"
    private const val KEY_DEADLINE = "deadline"
    private const val KEY_TOTAL_DURATION_MS = "total_duration_ms"
    private const val KEY_SESSION = "session"
    private const val KEY_THEME_MODE = "theme_mode"
    private const val KEY_LAYOUT_STYLE = "layout_style"
    private const val KEY_EXTRA_PRESET_MINUTES = "extra_preset_minutes"
    private const val REQUEST_CODE = 7105
    private const val SHOW_INTENT_REQUEST_CODE = 7107
    const val POST_NOTIFICATIONS_REQUEST_CODE = 7108
    const val EXTRA_SESSION = "session"
    const val ACTION_STOP_TIMER = "com.manik.silenttimer.ACTION_STOP_TIMER"
    const val ACTION_TIMER_EXPIRED = "com.manik.silenttimer.ACTION_TIMER_EXPIRED"

    private fun prefs(context: Context) =
        context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun audioManager(context: Context) =
        context.applicationContext.getSystemService(Context.AUDIO_SERVICE) as AudioManager

    private fun notificationManager(context: Context) =
        context.applicationContext.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    private fun alarmManager(context: Context) =
        context.applicationContext.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    private fun powerManager(context: Context) =
        context.applicationContext.getSystemService(Context.POWER_SERVICE) as PowerManager

    private fun modeName(mode: Int): String = when (mode) {
        AudioManager.RINGER_MODE_NORMAL -> "RING"
        AudioManager.RINGER_MODE_VIBRATE -> "VIBRATE"
        AudioManager.RINGER_MODE_SILENT -> "SILENT"
        else -> "UNKNOWN($mode)"
    }

    fun hasPermission(context: Context): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            notificationManager(context).isNotificationPolicyAccessGranted
    }

    fun canScheduleExactAlarms(context: Context): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
            alarmManager(context).canScheduleExactAlarms()
    }

    fun hasNotificationPermission(context: Context): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
    }

    fun isIgnoringBatteryOptimizations(context: Context): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            powerManager(context).isIgnoringBatteryOptimizations(context.packageName)
    }

    fun requestNotificationPermission(activity: Activity) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            !hasNotificationPermission(activity)
        ) {
            activity.requestPermissions(
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                POST_NOTIFICATIONS_REQUEST_CODE
            )
        }
    }

    private fun safeLaunchSettings(context: Context, vararg intents: Intent) {
        val appContext = context.applicationContext
        val appDetails = Intent(
            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
            Uri.parse("package:${appContext.packageName}")
        )
        for (candidate in intents.asList() + appDetails) {
            try {
                candidate.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                appContext.startActivity(candidate)
                return
            } catch (e: Exception) {
                Log.w(TAG, "Unable to open settings action=${candidate.action}", e)
            }
        }
    }

    fun openPermissionSettings(context: Context) {
        safeLaunchSettings(
            context,
            Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
        )
    }

    fun openExactAlarmSettings(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            safeLaunchSettings(
                context,
                Intent(
                    Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                    Uri.parse("package:${context.packageName}")
                ),
                Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM)
            )
        }
    }

    fun openBatteryOptimizationSettings(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            safeLaunchSettings(
                context,
                Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
            )
        }
    }

    @Synchronized
    fun getRemainingTime(context: Context): Long {
        val deadline = prefs(context).getLong(KEY_DEADLINE, 0L)
        if (deadline <= 0L) return 0L
        return (deadline - System.currentTimeMillis()).coerceAtLeast(0L)
    }

    @Synchronized
    fun getActiveSession(context: Context): Long {
        val p = prefs(context)
        val deadline = p.getLong(KEY_DEADLINE, 0L)
        if (deadline <= 0L) return -1L
        return p.getLong(KEY_SESSION, -1L)
    }

    @Synchronized
    fun getActiveDeadline(context: Context): Long {
        return prefs(context).getLong(KEY_DEADLINE, 0L)
    }

    @Synchronized
    fun getTotalDurationMs(context: Context): Long {
        val p = prefs(context)
        if (p.getLong(KEY_DEADLINE, 0L) <= 0L) return 0L
        return p.getLong(KEY_TOTAL_DURATION_MS, 0L)
    }

    fun getThemeMode(context: Context): String {
        return prefs(context).getString(KEY_THEME_MODE, "system") ?: "system"
    }

    fun setThemeMode(context: Context, mode: String): Boolean {
        val normalized = when (mode) {
            "light", "dark", "system" -> mode
            else -> "system"
        }
        return prefs(context).edit().putString(KEY_THEME_MODE, normalized).commit()
    }

    fun getLayoutStyle(context: Context): String {
        val saved = prefs(context).getString(KEY_LAYOUT_STYLE, "clock")
        return if (saved == "minimal") "minimal" else "clock"
    }

    fun setLayoutStyle(context: Context, style: String): Boolean {
        val normalized = if (style == "minimal") "minimal" else "clock"
        return prefs(context).edit().putString(KEY_LAYOUT_STYLE, normalized).commit()
    }

    fun getExtraPresetMinutes(context: Context): Int {
        val minutes = prefs(context).getInt(KEY_EXTRA_PRESET_MINUTES, 0)
        return if (minutes in 1..1440) minutes else 0
    }

    fun setExtraPresetMinutes(context: Context, minutes: Int): Boolean {
        val editor = prefs(context).edit()
        if (minutes in 1..1440) {
            editor.putInt(KEY_EXTRA_PRESET_MINUTES, minutes)
        } else {
            editor.remove(KEY_EXTRA_PRESET_MINUTES)
        }
        return editor.commit()
    }

    @Synchronized
    fun start(context: Context, durationMinutes: Int = 5): Boolean {
        val appContext = context.applicationContext
        if (durationMinutes !in 1..1440) return false

        if (!hasPermission(appContext)) {
            openPermissionSettings(appContext)
            return false
        }

        val p = prefs(appContext)
        val audio = audioManager(appContext)
        val now = System.currentTimeMillis()
        val oldDeadline = p.getLong(KEY_DEADLINE, 0L)

        val previousMode = if (p.contains(KEY_PREVIOUS_MODE) && oldDeadline > now) {
            p.getInt(KEY_PREVIOUS_MODE, audio.ringerMode)
        } else {
            audio.ringerMode
        }

        val session = p.getLong(KEY_SESSION, 0L) + 1L
        val totalDurationMs = durationMinutes * 60_000L
        val deadline = now + totalDurationMs

        p.edit()
            .putInt(KEY_PREVIOUS_MODE, previousMode)
            .putLong(KEY_DEADLINE, deadline)
            .putLong(KEY_TOTAL_DURATION_MS, totalDurationMs)
            .putLong(KEY_SESSION, session)
            .commit()

        try {
            audio.ringerMode = AudioManager.RINGER_MODE_VIBRATE
        } catch (e: SecurityException) {
            Log.w(TAG, "Unable to set ringer mode to vibrate", e)
            p.edit()
                .remove(KEY_DEADLINE)
                .remove(KEY_PREVIOUS_MODE)
                .commit()
            openPermissionSettings(appContext)
            return false
        }

        Log.i(TAG, "START: saved=${modeName(previousMode)}, session=$session, duration=$durationMinutes")
        scheduleRestore(appContext, deadline, session)
        SilentTimerService.start(appContext, deadline, session)
        SilentTileService.requestRefresh(appContext)
        return true
    }

    /** Stops the active timer, cancels alarms/service, and restores the saved ringer mode. */
    @Synchronized
    fun stop(context: Context): Boolean {
        val appContext = context.applicationContext
        val p = prefs(appContext)
        val deadline = p.getLong(KEY_DEADLINE, 0L)
        val currentSession = p.getLong(KEY_SESSION, 0L)
        if (deadline <= 0L) {
            SilentTimerService.stop(appContext)
            SilentTileService.requestRefresh(appContext)
            return true
        }

        val previousMode = p.getInt(KEY_PREVIOUS_MODE, AudioManager.RINGER_MODE_NORMAL)

        cancelAlarm(appContext, currentSession)
        SilentTimerService.stop(appContext)

        if (!hasPermission(appContext)) {
            Log.w(TAG, "Stop: notification policy access missing; clearing timer state")
            clearActiveTimer(p, currentSession)
            SilentTileService.requestRefresh(appContext)
            return false
        }

        return try {
            audioManager(appContext).ringerMode = previousMode
            clearActiveTimer(p, currentSession)
            SilentTileService.requestRefresh(appContext)
            Log.i(TAG, "STOP SUCCESS: restored=${modeName(previousMode)}")
            true
        } catch (e: Exception) {
            Log.e(TAG, "Stop failed while restoring sound mode", e)
            clearActiveTimer(p, currentSession)
            SilentTileService.requestRefresh(appContext)
            false
        }
    }

    @Synchronized
    fun completeIfDue(context: Context, session: Long, vibrateOnEnd: Boolean = true) {
        val appContext = context.applicationContext
        val p = prefs(appContext)
        val activeSession = p.getLong(KEY_SESSION, -1L)
        if (activeSession != session) {
            return
        }

        val deadline = p.getLong(KEY_DEADLINE, 0L)
        if (deadline <= 0L) {
            SilentTimerService.stop(appContext)
            SilentTileService.requestRefresh(appContext)
            return
        }

        val now = System.currentTimeMillis()
        if (now < deadline) {
            scheduleRestore(appContext, deadline, session)
            return
        }

        // Claim completion immediately so concurrent service/alarm callbacks cannot double-fire.
        val previousMode = p.getInt(KEY_PREVIOUS_MODE, AudioManager.RINGER_MODE_NORMAL)
        clearActiveTimer(p, session)
        cancelAlarm(appContext, session)
        SilentTimerService.stop(appContext)

        if (vibrateOnEnd) {
            vibrateCompletionAlert(appContext)
        }

        if (hasPermission(appContext)) {
            try {
                audioManager(appContext).ringerMode = previousMode
                Log.i(TAG, "RESTORE SUCCESS: mode=${modeName(previousMode)}")
            } catch (e: Exception) {
                Log.e(TAG, "Restore failed", e)
            }
        } else {
            Log.w(TAG, "Restore skipped: notification policy access missing")
        }

        SilentTileService.requestRefresh(appContext)
    }

    @Synchronized
    fun syncStateOnBoot(context: Context) {
        val appContext = context.applicationContext
        val p = prefs(appContext)
        val deadline = p.getLong(KEY_DEADLINE, 0L)
        if (deadline <= 0L) return

        val session = p.getLong(KEY_SESSION, -1L)
        if (session <= 0L) return

        val now = System.currentTimeMillis()
        if (now >= deadline) {
            completeIfDue(appContext, session, vibrateOnEnd = true)
            return
        }

        if (hasPermission(appContext)) {
            try {
                audioManager(appContext).ringerMode = AudioManager.RINGER_MODE_VIBRATE
            } catch (e: Exception) {
                Log.w(TAG, "Unable to re-apply vibrate mode on boot", e)
            }
        }
        scheduleRestore(appContext, deadline, session)
        SilentTimerService.start(appContext, deadline, session)
        SilentTileService.requestRefresh(appContext)
    }

    private fun clearActiveTimer(p: android.content.SharedPreferences, session: Long) {
        p.edit()
            .putLong(KEY_SESSION, session + 1L)
            .remove(KEY_DEADLINE)
            .remove(KEY_TOTAL_DURATION_MS)
            .remove(KEY_PREVIOUS_MODE)
            .commit()
    }

    private fun alarmPendingIntent(context: Context, session: Long): PendingIntent {
        val intent = Intent(context, RestoreSoundReceiver::class.java).apply {
            action = ACTION_TIMER_EXPIRED
            putExtra(EXTRA_SESSION, session)
        }
        return PendingIntent.getBroadcast(
            context,
            REQUEST_CODE,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun cancelAlarm(context: Context, session: Long) {
        val pendingIntent = alarmPendingIntent(context, session)
        try {
            alarmManager(context).cancel(pendingIntent)
        } catch (e: Exception) {
            Log.w(TAG, "Error cancelling alarm", e)
        }
        pendingIntent.cancel()
    }

    private fun scheduleRestore(context: Context, deadline: Long, session: Long) {
        val pendingIntent = alarmPendingIntent(context, session)
        val alarm = alarmManager(context)

        if (canScheduleExactAlarms(context)) {
            try {
                val showIntent = PendingIntent.getActivity(
                    context,
                    SHOW_INTENT_REQUEST_CODE,
                    Intent(context, MainActivity::class.java).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                    },
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                alarm.setAlarmClock(
                    AlarmManager.AlarmClockInfo(deadline, showIntent),
                    pendingIntent
                )
                Log.i(TAG, "AlarmClock scheduled: session=$session")
                return
            } catch (e: SecurityException) {
                Log.w(TAG, "AlarmClock scheduling blocked; falling back", e)
            }

            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    alarm.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, deadline, pendingIntent)
                } else {
                    alarm.setExact(AlarmManager.RTC_WAKEUP, deadline, pendingIntent)
                }
                Log.i(TAG, "Exact alarm scheduled: session=$session")
                return
            } catch (e: SecurityException) {
                Log.w(TAG, "Exact alarm scheduling blocked; using inexact idle fallback", e)
            }
        }

        // Fallback when exact alarm permission is unavailable on Android 12+ OEM devices.
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, deadline, pendingIntent)
            } else {
                alarm.set(AlarmManager.RTC_WAKEUP, deadline, pendingIntent)
            }
            Log.i(TAG, "Fallback allow-while-idle alarm scheduled: session=$session")
        } catch (e: Exception) {
            Log.e(TAG, "Fallback alarm scheduling failed", e)
        }
    }

    private fun vibrateCompletionAlert(context: Context) {
        try {
            val vibrator: Vibrator? =
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    val manager = context.getSystemService(
                        Context.VIBRATOR_MANAGER_SERVICE
                    ) as? VibratorManager
                    manager?.defaultVibrator
                } else {
                    @Suppress("DEPRECATION")
                    context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
                }

            if (vibrator == null || !vibrator.hasVibrator()) return

            val pattern = longArrayOf(0, 250, 150, 250)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vibrator.vibrate(VibrationEffect.createWaveform(pattern, -1))
            } else {
                @Suppress("DEPRECATION")
                vibrator.vibrate(pattern, -1)
            }
        } catch (e: Exception) {
            Log.w(TAG, "Completion vibration failed", e)
        }
    }
}
