package com.manik.silenttimer.silent_timer

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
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
    private const val KEY_APPLIED_MODE = "applied_mode"
    private const val KEY_DEADLINE = "deadline"
    private const val KEY_TOTAL_DURATION_MS = "total_duration_ms"
    private const val KEY_SESSION = "session"
    private const val KEY_ACTIVE_SOURCE = "active_source"
    private const val KEY_ACTIVE_LABEL = "active_label"
    private const val KEY_RULE_RESTORE_MODE = "rule_restore_mode"
    private const val KEY_SUPPRESSED_SOURCE = "suppressed_source"
    private const val KEY_THEME_MODE = "theme_mode"
    private const val KEY_LAYOUT_STYLE = "layout_style"
    private const val KEY_EXTRA_PRESET_MINUTES = "extra_preset_minutes"
    private const val KEY_TARGET_MODE = "target_mode"
    private const val KEY_RESTORE_MODE = "restore_mode"
    private const val KEY_COMPLETION_HAPTIC = "completion_haptic"
    private const val KEY_RECENT_CUSTOM = "recent_custom_minutes"

    private const val REQUEST_CODE = 7105
    private const val SHOW_INTENT_REQUEST_CODE = 7107
    const val POST_NOTIFICATIONS_REQUEST_CODE = 7108
    const val LOCATION_PERMISSION_REQUEST_CODE = 7112
    const val BACKGROUND_LOCATION_REQUEST_CODE = 7113

    const val EXTRA_SESSION = "session"
    const val ACTION_STOP_TIMER = "com.manik.silenttimer.ACTION_STOP_TIMER"
    const val ACTION_EXTEND_5 = "com.manik.silenttimer.ACTION_EXTEND_5"
    const val ACTION_EXTEND_10 = "com.manik.silenttimer.ACTION_EXTEND_10"
    const val ACTION_WIDGET_START = "com.manik.silenttimer.ACTION_WIDGET_START"
    const val ACTION_TIMER_EXPIRED = "com.manik.silenttimer.ACTION_TIMER_EXPIRED"
    const val ACTION_AUTOMATION_ALARM = "com.manik.silenttimer.ACTION_AUTOMATION_ALARM"
    const val ACTION_GEOFENCE_EVENT = "com.manik.silenttimer.ACTION_GEOFENCE_EVENT"
    const val ACTION_GEOFENCE_EXIT_DWELL = "com.manik.silenttimer.ACTION_GEOFENCE_EXIT_DWELL"
    const val ACTION_SYNC_BOOT = "com.manik.silenttimer.ACTION_SYNC_BOOT"

    private val DEFAULT_PRESETS = setOf(5, 15, 30, 60, 120)

    internal fun prefs(context: Context): SharedPreferences =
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

    private fun ringerIntForTarget(targetMode: String): Int =
        if (targetMode == "silent") AudioManager.RINGER_MODE_SILENT
        else AudioManager.RINGER_MODE_VIBRATE

    private fun setRingerIfNeeded(audio: AudioManager, mode: Int): Boolean {
        if (audio.ringerMode == mode) return false
        audio.ringerMode = mode
        val applied = audio.ringerMode == mode
        if (!applied) {
            Log.w(TAG, "Ringer change ignored by system: wanted=${modeName(mode)}, actual=${modeName(audio.ringerMode)}")
        }
        return applied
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

    fun canPostPromotedNotifications(context: Context): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.BAKLAVA ||
            notificationManager(context).canPostPromotedNotifications()
    }

    fun canPostPromotedNotificationsReflective(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.BAKLAVA) return true
        return try {
            val nm = notificationManager(context)
            val method = nm.javaClass.getMethod("canPostPromotedNotifications")
            (method.invoke(nm) as? Boolean) ?: true
        } catch (_: Exception) {
            true
        }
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

    internal fun safeLaunchSettings(context: Context, vararg intents: Intent) {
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

    fun openPromotedNotificationSettings(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.BAKLAVA) {
            safeLaunchSettings(
                context,
                Intent(Settings.ACTION_APP_NOTIFICATION_PROMOTION_SETTINGS).apply {
                    putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
                }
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
        val source = p.getString(KEY_ACTIVE_SOURCE, "") ?: ""
        if (source.isEmpty()) return -1L
        return p.getLong(KEY_SESSION, -1L)
    }

    @Synchronized
    fun getActiveDeadline(context: Context): Long =
        prefs(context).getLong(KEY_DEADLINE, 0L)

    @Synchronized
    fun getActiveSource(context: Context): String =
        prefs(context).getString(KEY_ACTIVE_SOURCE, "") ?: ""

    @Synchronized
    fun getActiveLabel(context: Context): String =
        prefs(context).getString(KEY_ACTIVE_LABEL, "") ?: ""

    @Synchronized
    fun getTotalDurationMs(context: Context): Long {
        val p = prefs(context)
        if (p.getLong(KEY_DEADLINE, 0L) <= 0L) return 0L
        return p.getLong(KEY_TOTAL_DURATION_MS, 0L)
    }

    fun getThemeMode(context: Context): String =
        prefs(context).getString(KEY_THEME_MODE, "system") ?: "system"

    fun setThemeMode(context: Context, mode: String): Boolean {
        val normalized = if (mode in setOf("light", "dark", "system")) mode else "system"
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
        val ok = editor.commit()
        SilentWidgetProvider.requestRefresh(context.applicationContext)
        return ok
    }

    fun getTargetMode(context: Context): String {
        val saved = prefs(context).getString(KEY_TARGET_MODE, "vibrate")
        return if (saved == "silent") "silent" else "vibrate"
    }

    fun setTargetMode(context: Context, mode: String): Boolean {
        val normalized = if (mode == "silent") "silent" else "vibrate"
        val ok = prefs(context).edit().putString(KEY_TARGET_MODE, normalized).commit()
        SilentWidgetProvider.requestRefresh(context.applicationContext)
        return ok
    }

    fun getRestoreMode(context: Context): String {
        val saved = prefs(context).getString(KEY_RESTORE_MODE, "previous")
        return if (saved == "ring") "ring" else "previous"
    }

    fun setRestoreMode(context: Context, mode: String): Boolean {
        val normalized = if (mode == "ring") "ring" else "previous"
        return prefs(context).edit().putString(KEY_RESTORE_MODE, normalized).commit()
    }

    fun getCompletionHaptic(context: Context): String {
        val saved = prefs(context).getString(KEY_COMPLETION_HAPTIC, "double")
        return if (saved in setOf("double", "single", "off")) saved!! else "double"
    }

    fun setCompletionHaptic(context: Context, pattern: String): Boolean {
        val normalized = if (pattern in setOf("double", "single", "off")) pattern else "double"
        return prefs(context).edit().putString(KEY_COMPLETION_HAPTIC, normalized).commit()
    }

    fun getRecentDurations(context: Context): List<Int> {
        val raw = prefs(context).getString(KEY_RECENT_CUSTOM, "") ?: ""
        if (raw.isBlank()) return emptyList()
        return raw.split(",")
            .mapNotNull { it.trim().toIntOrNull() }
            .filter { it in 1..1440 && !DEFAULT_PRESETS.contains(it) }
            .distinct()
            .take(3)
    }

    private fun recordRecentDuration(context: Context, minutes: Int) {
        if (minutes !in 1..1440 || DEFAULT_PRESETS.contains(minutes)) return
        val updated = (listOf(minutes) + getRecentDurations(context)).distinct().take(3)
        prefs(context).edit()
            .putString(KEY_RECENT_CUSTOM, updated.joinToString(","))
            .commit()
    }

    fun getWidgetPresetMinutes(context: Context): Int {
        val extra = getExtraPresetMinutes(context)
        return if (extra > 0) extra else 15
    }

    fun exportPrefsMap(context: Context): Map<String, Any> = mapOf(
        "themeMode" to getThemeMode(context),
        "layoutStyle" to getLayoutStyle(context),
        "extraPresetMinutes" to getExtraPresetMinutes(context),
        "targetMode" to getTargetMode(context),
        "restoreMode" to getRestoreMode(context),
        "completionHaptic" to getCompletionHaptic(context),
        "recentDurations" to getRecentDurations(context),
    )

    fun restorePrefsFromJson(context: Context, prefsObj: org.json.JSONObject) {
        if (prefsObj.has("themeMode")) setThemeMode(context, prefsObj.optString("themeMode", "system"))
        if (prefsObj.has("layoutStyle")) setLayoutStyle(context, prefsObj.optString("layoutStyle", "clock"))
        if (prefsObj.has("extraPresetMinutes")) {
            setExtraPresetMinutes(context, prefsObj.optInt("extraPresetMinutes", 0))
        }
        if (prefsObj.has("targetMode")) setTargetMode(context, prefsObj.optString("targetMode", "vibrate"))
        if (prefsObj.has("restoreMode")) setRestoreMode(context, prefsObj.optString("restoreMode", "previous"))
        if (prefsObj.has("completionHaptic")) {
            setCompletionHaptic(context, prefsObj.optString("completionHaptic", "double"))
        }
        val recentArr = prefsObj.optJSONArray("recentDurations")
        if (recentArr != null) {
            val cleaned = (0 until recentArr.length())
                .mapNotNull { recentArr.optInt(it, -1).takeIf { m -> m in 1..1440 && !DEFAULT_PRESETS.contains(m) } }
                .distinct()
                .take(3)
            prefs(context).edit()
                .putString(KEY_RECENT_CUSTOM, cleaned.joinToString(","))
                .commit()
        }
        notifySurfaces(context)
    }

    private fun desiredRestoreRingerMode(p: SharedPreferences, context: Context): Int {
        val overrideRule = p.getString(KEY_RULE_RESTORE_MODE, null)
        val effective = overrideRule ?: getRestoreMode(context)
        return if (effective == "ring") {
            AudioManager.RINGER_MODE_NORMAL
        } else {
            p.getInt(KEY_PREVIOUS_MODE, AudioManager.RINGER_MODE_NORMAL)
        }
    }

    @Synchronized
    fun isManualTimerActive(context: Context): Boolean {
        val p = prefs(context)
        return p.getString(KEY_ACTIVE_SOURCE, "") == "manual" &&
            p.getLong(KEY_DEADLINE, 0L) > System.currentTimeMillis()
    }

    @Synchronized
    fun start(context: Context, durationMinutes: Int = 5, fromService: Boolean = false): Boolean {
        val appContext = context.applicationContext
        if (durationMinutes !in 1..1440) return false

        if (!hasPermission(appContext)) {
            if (!fromService) openPermissionSettings(appContext)
            return false
        }

        val p = prefs(appContext)
        val audio = audioManager(appContext)
        val now = System.currentTimeMillis()
        val activeSource = p.getString(KEY_ACTIVE_SOURCE, "") ?: ""
        val oldDeadline = p.getLong(KEY_DEADLINE, 0L)

        // Preserve original pre-mute ringer mode if extending or overriding an existing mute session.
        val previousMode = if (p.contains(KEY_PREVIOUS_MODE) &&
            (oldDeadline > now || activeSource.isNotEmpty())
        ) {
            p.getInt(KEY_PREVIOUS_MODE, audio.ringerMode)
        } else {
            audio.ringerMode
        }

        val targetMode = getTargetMode(appContext)
        val appliedMode = ringerIntForTarget(targetMode)
        val session = p.getLong(KEY_SESSION, 0L) + 1L
        val totalDurationMs = durationMinutes * 60_000L
        val deadline = now + totalDurationMs

        p.edit()
            .putInt(KEY_PREVIOUS_MODE, previousMode)
            .putInt(KEY_APPLIED_MODE, appliedMode)
            .putLong(KEY_DEADLINE, deadline)
            .putLong(KEY_TOTAL_DURATION_MS, totalDurationMs)
            .putLong(KEY_SESSION, session)
            .putString(KEY_ACTIVE_SOURCE, "manual")
            .remove(KEY_ACTIVE_LABEL)
            .remove(KEY_RULE_RESTORE_MODE)
            .remove(KEY_SUPPRESSED_SOURCE)
            .commit()

        try {
            setRingerIfNeeded(audio, appliedMode)
        } catch (e: SecurityException) {
            Log.w(TAG, "Unable to set ringer mode", e)
            clearActiveTimer(p, session)
            if (!fromService) openPermissionSettings(appContext)
            return false
        }

        recordRecentDuration(appContext, durationMinutes)
        Log.i(TAG, "START: saved=${modeName(previousMode)}, applied=${modeName(appliedMode)}, session=$session, min=$durationMinutes")
        scheduleRestore(appContext, deadline, session)
        if (!fromService) {
            SilentTimerService.start(appContext, deadline, session)
        }
        notifySurfaces(appContext)
        return true
    }

    @Synchronized
    fun extend(context: Context, extraMinutes: Int, fromService: Boolean = false): Boolean {
        val appContext = context.applicationContext
        if (extraMinutes !in 1..720) return false

        val p = prefs(appContext)
        val now = System.currentTimeMillis()
        val deadline = p.getLong(KEY_DEADLINE, 0L)
        if (deadline <= now) return false

        val newDeadline = (deadline + extraMinutes * 60_000L).coerceAtMost(now + 1440 * 60_000L)
        val remainingBefore = (deadline - now).coerceAtLeast(0L)
        val totalBefore = p.getLong(KEY_TOTAL_DURATION_MS, remainingBefore).coerceAtLeast(remainingBefore)
        val newTotal = totalBefore + (newDeadline - deadline).coerceAtLeast(0L)
        val oldSession = p.getLong(KEY_SESSION, 0L)
        val newSession = oldSession + 1L

        cancelAlarm(appContext, oldSession)
        p.edit()
            .putLong(KEY_DEADLINE, newDeadline)
            .putLong(KEY_TOTAL_DURATION_MS, newTotal)
            .putLong(KEY_SESSION, newSession)
            .putString(KEY_ACTIVE_SOURCE, "manual")
            .remove(KEY_RULE_RESTORE_MODE)
            .commit()

        Log.i(TAG, "EXTEND: +${extraMinutes}m -> session=$newSession")
        scheduleRestore(appContext, newDeadline, newSession)
        if (!fromService) {
            SilentTimerService.start(appContext, newDeadline, newSession)
        }
        notifySurfaces(appContext)
        return true
    }

    /** Stops the active timer or automation mute, restores sound inside active FGS/UI first, then stops service. */
    @Synchronized
    fun stop(context: Context, fromService: Boolean = false): Boolean {
        val appContext = context.applicationContext
        val p = prefs(appContext)
        val activeSource = p.getString(KEY_ACTIVE_SOURCE, "") ?: ""
        val deadline = p.getLong(KEY_DEADLINE, 0L)
        val currentSession = p.getLong(KEY_SESSION, 0L)
        if (deadline <= 0L && activeSource.isEmpty()) {
            if (!fromService) SilentTimerService.stop(appContext)
            notifySurfaces(appContext)
            return true
        }

        val desiredRestore = desiredRestoreRingerMode(p, appContext)
        val previousMode = p.getInt(KEY_PREVIOUS_MODE, AudioManager.RINGER_MODE_NORMAL)
        cancelAlarm(appContext, currentSession)

        if (activeSource.startsWith("schedule:") || activeSource.startsWith("geofence:")) {
            p.edit().putString(KEY_SUPPRESSED_SOURCE, activeSource).commit()
        }

        clearActiveTimer(p, currentSession)

        // Enforce Manual Timer > Active Schedule / Geofence > Base Mode on manual stop.
        if (activeSource == "manual" && AutomationManager.hasActiveAutomation(appContext)) {
            p.edit().putInt(KEY_PREVIOUS_MODE, previousMode).commit()
            AutomationManager.evaluateAfterManualEnd(appContext, fromService = fromService)
            if (getActiveSource(appContext).isNotEmpty()) {
                notifySurfaces(appContext)
                return true
            }
        }

        val restored = if (!hasPermission(appContext)) {
            Log.w(TAG, "Stop: notification policy access missing; cleared timer state")
            false
        } else {
            try {
                // Execute audio/ringer restore before tearing down the foreground service (Android 17 hardening).
                val changed = setRingerIfNeeded(audioManager(appContext), desiredRestore)
                Log.i(TAG, "STOP SUCCESS: target=${modeName(desiredRestore)}, changed=$changed")
                true
            } catch (e: Exception) {
                Log.e(TAG, "Stop failed while restoring sound mode", e)
                false
            }
        }

        if (!fromService) SilentTimerService.stop(appContext)
        notifySurfaces(appContext)
        return restored
    }

    @Synchronized
    fun completeIfDue(
        context: Context,
        session: Long,
        vibrateOnEnd: Boolean = true,
        fromService: Boolean = false,
    ) {
        val appContext = context.applicationContext
        val p = prefs(appContext)
        val activeSession = p.getLong(KEY_SESSION, -1L)
        if (activeSession != session) return

        val deadline = p.getLong(KEY_DEADLINE, 0L)
        if (deadline <= 0L) {
            if (!fromService) SilentTimerService.stop(appContext)
            notifySurfaces(appContext)
            return
        }

        val now = System.currentTimeMillis()
        if (now < deadline) {
            scheduleRestore(appContext, deadline, session)
            return
        }

        val desiredRestore = desiredRestoreRingerMode(p, appContext)
        val previousMode = p.getInt(KEY_PREVIOUS_MODE, AudioManager.RINGER_MODE_NORMAL)
        val appliedMode = p.getInt(KEY_APPLIED_MODE, -1)
        val audio = audioManager(appContext)
        val userModifiedManually = appliedMode != -1 && audio.ringerMode != appliedMode

        clearActiveTimer(p, session)
        cancelAlarm(appContext, session)

        val handoffToAutomation = AutomationManager.hasActiveAutomation(appContext)
        if (handoffToAutomation) {
            if (vibrateOnEnd) vibrateCompletionAlert(appContext)
            if (!userModifiedManually) {
                p.edit().putInt(KEY_PREVIOUS_MODE, previousMode).commit()
            }
            AutomationManager.evaluateAfterManualEnd(appContext, fromService = fromService)
            if (getActiveSource(appContext).isNotEmpty()) {
                Log.i(TAG, "RESTORE HANDOFF: active automation took over (${getActiveSource(appContext)})")
                notifySurfaces(appContext)
                return
            }
        }

        if (userModifiedManually) {
            Log.i(TAG, "RESTORE SKIPPED: user manually set ${modeName(audio.ringerMode)}")
        } else {
            if (vibrateOnEnd) vibrateCompletionAlert(appContext)
            if (hasPermission(appContext)) {
                try {
                    // Keep active FGS alive across setRingerMode for Android 17 background audio hardening.
                    val changed = setRingerIfNeeded(audio, desiredRestore)
                    Log.i(TAG, "RESTORE: target=${modeName(desiredRestore)}, changed=$changed")
                } catch (e: Exception) {
                    Log.e(TAG, "Restore failed", e)
                }
            } else {
                Log.w(TAG, "Restore skipped: notification policy access missing")
            }
        }

        AutomationManager.evaluateAfterManualEnd(appContext, fromService = fromService)
        if (!fromService && getActiveSource(appContext).isEmpty()) {
            SilentTimerService.stop(appContext)
        }
        notifySurfaces(appContext)
    }

    @Synchronized
    fun applyAutomationMute(
        context: Context,
        source: String,
        label: String,
        targetMode: String,
        restoreMode: String,
        deadlineMs: Long,
        fromService: Boolean = false,
    ): Boolean {
        val appContext = context.applicationContext
        if (!hasPermission(appContext)) return false

        val p = prefs(appContext)
        val now = System.currentTimeMillis()
        val currentSource = p.getString(KEY_ACTIVE_SOURCE, "") ?: ""
        val currentDeadline = p.getLong(KEY_DEADLINE, 0L)

        // Manual quick/custom timer always has higher priority than schedules and geofences.
        if (currentSource == "manual" && currentDeadline > now) return false
        if (p.getString(KEY_SUPPRESSED_SOURCE, "") == source) return false

        val audio = audioManager(appContext)
        val desiredApplied = ringerIntForTarget(targetMode)
        val previousMode = if (p.contains(KEY_PREVIOUS_MODE) && currentSource.isNotEmpty()) {
            p.getInt(KEY_PREVIOUS_MODE, audio.ringerMode)
        } else {
            audio.ringerMode
        }

        val totalMs = if (deadlineMs > now) deadlineMs - now else 0L
        val session = p.getLong(KEY_SESSION, 0L) + 1L

        p.edit()
            .putInt(KEY_PREVIOUS_MODE, previousMode)
            .putInt(KEY_APPLIED_MODE, desiredApplied)
            .putLong(KEY_DEADLINE, deadlineMs)
            .putLong(KEY_TOTAL_DURATION_MS, totalMs)
            .putLong(KEY_SESSION, session)
            .putString(KEY_ACTIVE_SOURCE, source)
            .putString(KEY_ACTIVE_LABEL, label)
            .putString(KEY_RULE_RESTORE_MODE, restoreMode)
            .commit()

        try {
            setRingerIfNeeded(audio, desiredApplied)
        } catch (e: SecurityException) {
            Log.w(TAG, "Automation mute blocked for $source", e)
            clearActiveTimer(p, session)
            return false
        }

        if (!fromService) {
            SilentTimerService.start(appContext, deadlineMs, session)
        }
        notifySurfaces(appContext)
        return true
    }

    @Synchronized
    fun releaseAutomationMute(
        context: Context,
        sourcePrefixOrExact: String,
        fromService: Boolean = false,
    ) {
        val appContext = context.applicationContext
        val p = prefs(appContext)
        val suppressed = p.getString(KEY_SUPPRESSED_SOURCE, "") ?: ""
        if (suppressed == sourcePrefixOrExact || suppressed.startsWith(sourcePrefixOrExact)) {
            p.edit().remove(KEY_SUPPRESSED_SOURCE).commit()
        }

        val activeSource = p.getString(KEY_ACTIVE_SOURCE, "") ?: ""
        if (activeSource.isEmpty() || activeSource == "manual") return
        if (activeSource != sourcePrefixOrExact && !activeSource.startsWith(sourcePrefixOrExact)) return

        val currentSession = p.getLong(KEY_SESSION, 0L)
        val desiredRestore = desiredRestoreRingerMode(p, appContext)
        val appliedMode = p.getInt(KEY_APPLIED_MODE, -1)
        val audio = audioManager(appContext)
        val userModifiedManually = appliedMode != -1 && audio.ringerMode != appliedMode

        clearActiveTimer(p, currentSession)
        cancelAlarm(appContext, currentSession)

        if (!userModifiedManually && hasPermission(appContext)) {
            try {
                // Restore ringer before stopping FGS so Android 17 audio hardening accepts it.
                setRingerIfNeeded(audio, desiredRestore)
            } catch (e: Exception) {
                Log.e(TAG, "Automation restore failed", e)
            }
        }
        if (!fromService) {
            SilentTimerService.stop(appContext)
        }
        notifySurfaces(appContext)
    }

    @Synchronized
    fun clearSuppressedForSource(context: Context, source: String) {
        val p = prefs(context)
        if (p.getString(KEY_SUPPRESSED_SOURCE, "") == source) {
            p.edit().remove(KEY_SUPPRESSED_SOURCE).commit()
        }
    }

    @Synchronized
    fun syncStateOnBoot(context: Context, fromService: Boolean = false) {
        val appContext = context.applicationContext
        val p = prefs(appContext)
        val activeSource = p.getString(KEY_ACTIVE_SOURCE, "") ?: ""
        val deadline = p.getLong(KEY_DEADLINE, 0L)
        val session = p.getLong(KEY_SESSION, -1L)

        if (activeSource == "manual" && deadline > 0L && session > 0L) {
            val now = System.currentTimeMillis()
            if (now >= deadline) {
                completeIfDue(appContext, session, vibrateOnEnd = true, fromService = fromService)
            } else {
                val applied = p.getInt(KEY_APPLIED_MODE, ringerIntForTarget(getTargetMode(appContext)))
                if (hasPermission(appContext)) {
                    try {
                        setRingerIfNeeded(audioManager(appContext), applied)
                    } catch (e: Exception) {
                        Log.w(TAG, "Unable to re-apply mode on boot", e)
                    }
                }
                scheduleRestore(appContext, deadline, session)
                if (!fromService) {
                    SilentTimerService.start(appContext, deadline, session)
                }
            }
        }

        AutomationManager.evaluateSchedulesAndReschedule(appContext, fromService = fromService)
        AutomationManager.syncGeofences(appContext)
        notifySurfaces(appContext)
    }

    private fun clearActiveTimer(p: SharedPreferences, session: Long) {
        p.edit()
            .putLong(KEY_SESSION, session + 1L)
            .remove(KEY_DEADLINE)
            .remove(KEY_TOTAL_DURATION_MS)
            .remove(KEY_PREVIOUS_MODE)
            .remove(KEY_APPLIED_MODE)
            .remove(KEY_ACTIVE_SOURCE)
            .remove(KEY_ACTIVE_LABEL)
            .remove(KEY_RULE_RESTORE_MODE)
            .commit()
    }

    private fun notifySurfaces(context: Context) {
        SilentTileService.requestRefresh(context)
        SilentWidgetProvider.requestRefresh(context)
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
        scheduleExactOrFallbackAlarm(
            context = context,
            triggerAtMs = deadline,
            pendingIntent = alarmPendingIntent(context, session),
            tagLabel = "timer session=$session",
        )
    }

    internal fun scheduleExactOrFallbackAlarm(
        context: Context,
        triggerAtMs: Long,
        pendingIntent: PendingIntent,
        tagLabel: String,
    ) {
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
                    AlarmManager.AlarmClockInfo(triggerAtMs, showIntent),
                    pendingIntent
                )
                Log.i(TAG, "AlarmClock scheduled: $tagLabel")
                return
            } catch (e: SecurityException) {
                Log.w(TAG, "AlarmClock blocked for $tagLabel; falling back", e)
            }

            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    alarm.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pendingIntent)
                } else {
                    alarm.setExact(AlarmManager.RTC_WAKEUP, triggerAtMs, pendingIntent)
                }
                Log.i(TAG, "Exact alarm scheduled: $tagLabel")
                return
            } catch (e: SecurityException) {
                Log.w(TAG, "Exact alarm blocked for $tagLabel; fallback", e)
            }
        }

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pendingIntent)
            } else {
                alarm.set(AlarmManager.RTC_WAKEUP, triggerAtMs, pendingIntent)
            }
            Log.i(TAG, "Inexact fallback alarm scheduled: $tagLabel")
        } catch (e: Exception) {
            Log.e(TAG, "Alarm scheduling failed for $tagLabel", e)
        }
    }

    private fun vibrateCompletionAlert(context: Context) {
        val patternName = getCompletionHaptic(context)
        if (patternName == "off") return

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

            if (patternName == "single") {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    vibrator.vibrate(VibrationEffect.createOneShot(200L, VibrationEffect.DEFAULT_AMPLITUDE))
                } else {
                    @Suppress("DEPRECATION")
                    vibrator.vibrate(200L)
                }
                return
            }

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
