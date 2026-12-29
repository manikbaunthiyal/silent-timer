package com.manik.silenttimer.silent_timer

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Address
import android.location.Geocoder
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
import android.os.CancellationSignal
import android.os.Handler
import android.os.Looper
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar
import java.util.Locale
import java.util.concurrent.atomic.AtomicBoolean

object AutomationManager {

    private const val TAG = "SilentTimer"
    private const val KEY_SCHEDULES = "schedules_json"
    private const val KEY_GEOFENCES = "geofences_json"
    private const val KEY_INSIDE_GEOFENCE_ID = "inside_geofence_id"
    private const val KEY_SKIPPED_SCHEDULE_KEY = "skipped_schedule_key"
    private const val KEY_PENDING_EXIT_GEOFENCE_IDS = "pending_exit_geofence_ids"
    private const val AUTOMATION_ALARM_REQ = 7201
    private const val GEOFENCE_REQ_BASE = 8200
    private const val GEOFENCE_EXIT_REQ_BASE = 8300
    private const val GEOFENCE_EXIT_DWELL_MS = 75_000L
    private const val MAX_GEOFENCE_SLOTS = 20
    const val EXTRA_GEOFENCE_ID = "geofence_id"

    data class ScheduleRule(
        val id: String,
        val label: String,
        val daysMask: Int,
        val startMinutes: Int,
        val endMinutes: Int,
        val targetMode: String,
        val restoreMode: String,
        val enabled: Boolean,
        val skipNextOccurrence: Boolean = false,
    ) {
        fun toJson(): JSONObject = JSONObject()
            .put("id", id)
            .put("label", label)
            .put("daysMask", daysMask)
            .put("startMinutes", startMinutes)
            .put("endMinutes", endMinutes)
            .put("targetMode", targetMode)
            .put("restoreMode", restoreMode)
            .put("enabled", enabled)
            .put("skipNextOccurrence", skipNextOccurrence)

        fun toMap(): Map<String, Any> = mapOf(
            "id" to id,
            "label" to label,
            "daysMask" to daysMask,
            "startMinutes" to startMinutes,
            "endMinutes" to endMinutes,
            "targetMode" to targetMode,
            "restoreMode" to restoreMode,
            "enabled" to enabled,
            "skipNextOccurrence" to skipNextOccurrence,
        )
    }

    data class GeofenceRule(
        val id: String,
        val name: String,
        val latitude: Double,
        val longitude: Double,
        val radiusMeters: Int,
        val daysMask: Int,
        val startMinutes: Int = -1,
        val endMinutes: Int = -1,
        val targetMode: String,
        val restoreMode: String,
        val enabled: Boolean,
    ) {
        val hasTimeWindow: Boolean
            get() = startMinutes in 0..1439 && endMinutes in 0..1439 && startMinutes != endMinutes

        fun toJson(): JSONObject = JSONObject()
            .put("id", id)
            .put("name", name)
            .put("latitude", latitude)
            .put("longitude", longitude)
            .put("radiusMeters", radiusMeters)
            .put("daysMask", daysMask)
            .put("startMinutes", startMinutes)
            .put("endMinutes", endMinutes)
            .put("targetMode", targetMode)
            .put("restoreMode", restoreMode)
            .put("enabled", enabled)

        fun toMap(): Map<String, Any> = mapOf(
            "id" to id,
            "name" to name,
            "latitude" to latitude,
            "longitude" to longitude,
            "radiusMeters" to radiusMeters,
            "daysMask" to daysMask,
            "startMinutes" to startMinutes,
            "endMinutes" to endMinutes,
            "targetMode" to targetMode,
            "restoreMode" to restoreMode,
            "enabled" to enabled,
        )
    }

    private fun dayBitForCalendar(dayOfWeek: Int): Int = when (dayOfWeek) {
        Calendar.MONDAY -> 1 shl 0
        Calendar.TUESDAY -> 1 shl 1
        Calendar.WEDNESDAY -> 1 shl 2
        Calendar.THURSDAY -> 1 shl 3
        Calendar.FRIDAY -> 1 shl 4
        Calendar.SATURDAY -> 1 shl 5
        Calendar.SUNDAY -> 1 shl 6
        else -> 0
    }

    fun getSchedules(context: Context): List<ScheduleRule> {
        val raw = SilentTimerManager.prefs(context).getString(KEY_SCHEDULES, "[]") ?: "[]"
        return try {
            val arr = JSONArray(raw)
            buildList {
                for (i in 0 until arr.length()) {
                    val o = arr.optJSONObject(i) ?: continue
                    val start = o.optInt("startMinutes", -1)
                    val end = o.optInt("endMinutes", -1)
                    if (start !in 0..1439 || end !in 0..1439 || start == end) continue
                    add(
                        ScheduleRule(
                            id = o.optString("id", "sch_$i"),
                            label = o.optString("label", "Schedule").ifBlank { "Schedule" },
                            daysMask = o.optInt("daysMask", 127),
                            startMinutes = start,
                            endMinutes = end,
                            targetMode = if (o.optString("targetMode") == "silent") "silent" else "vibrate",
                            restoreMode = if (o.optString("restoreMode") == "ring") "ring" else "previous",
                            enabled = o.optBoolean("enabled", true),
                            skipNextOccurrence = o.optBoolean("skipNextOccurrence", false),
                        )
                    )
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "Failed parsing schedules JSON", e)
            emptyList()
        }
    }

    @Synchronized
    fun saveSchedules(context: Context, list: List<Map<String, Any?>>): Boolean {
        val arr = JSONArray()
        for ((index, raw) in list.withIndex()) {
            val start = (raw["startMinutes"] as? Number)?.toInt() ?: continue
            val end = (raw["endMinutes"] as? Number)?.toInt() ?: continue
            if (start !in 0..1439 || end !in 0..1439 || start == end) continue
            val rule = ScheduleRule(
                id = (raw["id"] as? String)?.takeIf { it.isNotBlank() }
                    ?: "sch_${System.currentTimeMillis()}_$index",
                label = (raw["label"] as? String)?.trim()?.ifBlank { "Schedule" } ?: "Schedule",
                daysMask = ((raw["daysMask"] as? Number)?.toInt() ?: 127) and 127,
                startMinutes = start,
                endMinutes = end,
                targetMode = if (raw["targetMode"] == "silent") "silent" else "vibrate",
                restoreMode = if (raw["restoreMode"] == "ring") "ring" else "previous",
                enabled = (raw["enabled"] as? Boolean) ?: true,
                skipNextOccurrence = (raw["skipNextOccurrence"] as? Boolean) ?: false,
            )
            arr.put(rule.toJson())
        }
        val ok = SilentTimerManager.prefs(context).edit()
            .putString(KEY_SCHEDULES, arr.toString())
            .commit()
        evaluateSchedulesAndReschedule(context.applicationContext)
        return ok
    }

    @Synchronized
    fun skipNextSchedule(context: Context, id: String, skip: Boolean): Map<String, Any>? {
        if (id.isBlank()) return null
        val appContext = context.applicationContext
        val rules = getSchedules(appContext)
        var updatedRule: ScheduleRule? = null
        val arr = JSONArray()
        for (rule in rules) {
            val next = if (rule.id == id) {
                rule.copy(skipNextOccurrence = skip).also { updatedRule = it }
            } else {
                rule
            }
            arr.put(next.toJson())
        }
        if (updatedRule == null) return null
        val editor = SilentTimerManager.prefs(appContext).edit()
            .putString(KEY_SCHEDULES, arr.toString())
        if (!skip) {
            val skippedKey = SilentTimerManager.prefs(appContext).getString(KEY_SKIPPED_SCHEDULE_KEY, "") ?: ""
            if (skippedKey.startsWith("$id:")) {
                editor.remove(KEY_SKIPPED_SCHEDULE_KEY)
            }
        }
        editor.commit()
        evaluateSchedulesAndReschedule(appContext)
        return updatedRule?.toMap()
    }

    fun getGeofences(context: Context): List<GeofenceRule> {
        val raw = SilentTimerManager.prefs(context).getString(KEY_GEOFENCES, "[]") ?: "[]"
        return try {
            val arr = JSONArray(raw)
            buildList {
                for (i in 0 until arr.length()) {
                    val o = arr.optJSONObject(i) ?: continue
                    add(
                        GeofenceRule(
                            id = o.optString("id", "geo_$i"),
                            name = o.optString("name", "Place").ifBlank { "Place" },
                            latitude = o.optDouble("latitude", 0.0),
                            longitude = o.optDouble("longitude", 0.0),
                            radiusMeters = o.optInt("radiusMeters", 200).coerceIn(150, 500),
                            daysMask = o.optInt("daysMask", 127),
                            startMinutes = o.optInt("startMinutes", -1),
                            endMinutes = o.optInt("endMinutes", -1),
                            targetMode = if (o.optString("targetMode") == "silent") "silent" else "vibrate",
                            restoreMode = if (o.optString("restoreMode") == "ring") "ring" else "previous",
                            enabled = o.optBoolean("enabled", true),
                        )
                    )
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "Failed parsing geofences JSON", e)
            emptyList()
        }
    }

    @Synchronized
    fun saveGeofences(context: Context, list: List<Map<String, Any?>>): Boolean {
        val arr = JSONArray()
        for ((index, raw) in list.withIndex()) {
            if (index >= MAX_GEOFENCE_SLOTS) break
            val lat = (raw["latitude"] as? Number)?.toDouble() ?: continue
            val lng = (raw["longitude"] as? Number)?.toDouble() ?: continue
            val startMin = (raw["startMinutes"] as? Number)?.toInt() ?: -1
            val endMin = (raw["endMinutes"] as? Number)?.toInt() ?: -1
            val hasWindow = startMin in 0..1439 && endMin in 0..1439 && startMin != endMin
            val rule = GeofenceRule(
                id = (raw["id"] as? String)?.takeIf { it.isNotBlank() }
                    ?: "geo_${System.currentTimeMillis()}_$index",
                name = (raw["name"] as? String)?.trim()?.ifBlank { "Place" } ?: "Place",
                latitude = lat,
                longitude = lng,
                radiusMeters = ((raw["radiusMeters"] as? Number)?.toInt() ?: 200).coerceIn(150, 500),
                daysMask = ((raw["daysMask"] as? Number)?.toInt() ?: 127) and 127,
                startMinutes = if (hasWindow) startMin else -1,
                endMinutes = if (hasWindow) endMin else -1,
                targetMode = if (raw["targetMode"] == "silent") "silent" else "vibrate",
                restoreMode = if (raw["restoreMode"] == "ring") "ring" else "previous",
                enabled = (raw["enabled"] as? Boolean) ?: true,
            )
            arr.put(rule.toJson())
        }
        val appContext = context.applicationContext
        val ok = SilentTimerManager.prefs(appContext).edit()
            .putString(KEY_GEOFENCES, arr.toString())
            .commit()

        val activeSource = SilentTimerManager.getActiveSource(appContext)
        if (activeSource.startsWith("geofence:")) {
            val activeId = activeSource.removePrefix("geofence:")
            val stillEnabled = getGeofences(appContext).any { it.id == activeId && it.enabled }
            if (!stillEnabled) {
                SilentTimerManager.releaseAutomationMute(appContext, activeSource)
                SilentTimerManager.prefs(appContext).edit().remove(KEY_INSIDE_GEOFENCE_ID).commit()
            }
        }
        syncGeofences(appContext)
        evaluateSchedulesAndReschedule(appContext)
        return ok
    }

    private fun windowForDay(
        daysMask: Int,
        startMinutes: Int,
        endMinutes: Int,
        baseCal: Calendar,
    ): Pair<Long, Long>? {
        val bit = dayBitForCalendar(baseCal.get(Calendar.DAY_OF_WEEK))
        if ((daysMask and bit) == 0) return null

        val startCal = (baseCal.clone() as Calendar).apply {
            set(Calendar.HOUR_OF_DAY, startMinutes / 60)
            set(Calendar.MINUTE, startMinutes % 60)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val endCal = (baseCal.clone() as Calendar).apply {
            if (endMinutes <= startMinutes) add(Calendar.DAY_OF_YEAR, 1)
            set(Calendar.HOUR_OF_DAY, endMinutes / 60)
            set(Calendar.MINUTE, endMinutes % 60)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        return startCal.timeInMillis to endCal.timeInMillis
    }

    private fun activeWindowBoundsMs(
        daysMask: Int,
        startMinutes: Int,
        endMinutes: Int,
        now: Long,
    ): Pair<Long, Long>? {
        if (daysMask == 0) return null
        for (dayOffset in -1..0) {
            val cal = Calendar.getInstance().apply {
                timeInMillis = now
                add(Calendar.DAY_OF_YEAR, dayOffset)
            }
            val bounds = windowForDay(daysMask, startMinutes, endMinutes, cal) ?: continue
            if (now in bounds.first until bounds.second) return bounds
        }
        return null
    }

    private fun activeWindowEndMs(
        daysMask: Int,
        startMinutes: Int,
        endMinutes: Int,
        now: Long,
    ): Long? = activeWindowBoundsMs(daysMask, startMinutes, endMinutes, now)?.second

    private fun nextWindowTransitionMs(
        daysMask: Int,
        startMinutes: Int,
        endMinutes: Int,
        now: Long,
    ): Long {
        if (daysMask == 0) return Long.MAX_VALUE
        var soonest = Long.MAX_VALUE
        for (dayOffset in -1..7) {
            val cal = Calendar.getInstance().apply {
                timeInMillis = now
                add(Calendar.DAY_OF_YEAR, dayOffset)
            }
            val (startMs, endMs) = windowForDay(daysMask, startMinutes, endMinutes, cal) ?: continue
            if (startMs > now && startMs < soonest) soonest = startMs
            if (endMs > now && endMs < soonest) soonest = endMs
        }
        return soonest
    }

    private fun activeScheduleAt(rules: List<ScheduleRule>, now: Long): Triple<ScheduleRule, Long, Long>? {
        for (rule in rules) {
            if (!rule.enabled) continue
            val bounds = activeWindowBoundsMs(rule.daysMask, rule.startMinutes, rule.endMinutes, now)
            if (bounds != null) return Triple(rule, bounds.first, bounds.second)
        }
        return null
    }

    private fun persistSchedulesOnly(context: Context, rules: List<ScheduleRule>) {
        val arr = JSONArray()
        for (rule in rules) arr.put(rule.toJson())
        SilentTimerManager.prefs(context).edit()
            .putString(KEY_SCHEDULES, arr.toString())
            .commit()
    }

    fun getActiveAutomationReason(context: Context, now: Long = System.currentTimeMillis()): String? {
        val appContext = context.applicationContext
        val p = SilentTimerManager.prefs(appContext)
        val skippedKey = p.getString(KEY_SKIPPED_SCHEDULE_KEY, "") ?: ""

        val activePair = activeScheduleAt(getSchedules(appContext), now)
        if (activePair != null) {
            val (rule, startMs, _) = activePair
            val windowKey = "${rule.id}:$startMs"
            if (!rule.skipNextOccurrence && skippedKey != windowKey) {
                return rule.label
            }
        }

        val insideId = p.getString(KEY_INSIDE_GEOFENCE_ID, "") ?: ""
        if (insideId.isNotEmpty()) {
            val geo = getGeofences(appContext).firstOrNull { it.id == insideId && it.enabled }
            if (geo != null && geofenceWindowDeadline(geo, now) != null) {
                return geo.name
            }
        }
        return null
    }

    fun hasActiveAutomation(context: Context, now: Long = System.currentTimeMillis()): Boolean =
        getActiveAutomationReason(context, now) != null

    private fun nextAutomationTransitionMs(
        schedules: List<ScheduleRule>,
        geofences: List<GeofenceRule>,
        now: Long,
    ): Long {
        var soonest = Long.MAX_VALUE
        for (rule in schedules) {
            if (!rule.enabled) continue
            val candidate = nextWindowTransitionMs(rule.daysMask, rule.startMinutes, rule.endMinutes, now)
            if (candidate < soonest) soonest = candidate
        }
        for (geo in geofences) {
            if (!geo.enabled || !geo.hasTimeWindow) continue
            val candidate = nextWindowTransitionMs(geo.daysMask, geo.startMinutes, geo.endMinutes, now)
            if (candidate < soonest) soonest = candidate
        }
        return soonest
    }

    private fun automationPendingIntent(context: Context): PendingIntent {
        val intent = Intent(context, RestoreSoundReceiver::class.java).apply {
            action = SilentTimerManager.ACTION_AUTOMATION_ALARM
        }
        return PendingIntent.getBroadcast(
            context,
            AUTOMATION_ALARM_REQ,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    @Synchronized
    fun evaluateSchedulesAndReschedule(context: Context, fromService: Boolean = false) {
        val appContext = context.applicationContext
        val rules = getSchedules(appContext)
        val geofences = getGeofences(appContext)
        val now = System.currentTimeMillis()
        val alarm = appContext.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = automationPendingIntent(appContext)

        val p = SilentTimerManager.prefs(appContext)
        val activeTriple = activeScheduleAt(rules, now)
        val activeSource = SilentTimerManager.getActiveSource(appContext)
        val skippedKey = p.getString(KEY_SKIPPED_SCHEDULE_KEY, "") ?: ""

        var effectiveSchedule: Pair<ScheduleRule, Long>? = null
        if (activeTriple != null) {
            val (rule, startMs, endMs) = activeTriple
            val windowKey = "${rule.id}:$startMs"
            if (rule.skipNextOccurrence) {
                val updated = rules.map {
                    if (it.id == rule.id) it.copy(skipNextOccurrence = false) else it
                }
                persistSchedulesOnly(appContext, updated)
                p.edit().putString(KEY_SKIPPED_SCHEDULE_KEY, windowKey).commit()
                Log.i(TAG, "SCHEDULE SKIPPED: ${rule.label} ($windowKey)")
            } else if (skippedKey == windowKey) {
                Log.i(TAG, "SCHEDULE REMAINS SKIPPED for current window: ${rule.label}")
            } else {
                effectiveSchedule = rule to endMs
            }
        } else if (skippedKey.isNotEmpty()) {
            p.edit().remove(KEY_SKIPPED_SCHEDULE_KEY).commit()
        }

        if (effectiveSchedule != null) {
            val (rule, endMs) = effectiveSchedule
            val source = "schedule:${rule.id}"
            // If another schedule ended cleanly or changed, release old schedule first unless same.
            if (activeSource.startsWith("schedule:") && activeSource != source) {
                SilentTimerManager.releaseAutomationMute(appContext, activeSource, fromService = fromService)
            }
            if (!SilentTimerManager.isManualTimerActive(appContext)) {
                SilentTimerManager.applyAutomationMute(
                    context = appContext,
                    source = source,
                    label = rule.label,
                    targetMode = rule.targetMode,
                    restoreMode = rule.restoreMode,
                    deadlineMs = endMs,
                    fromService = fromService,
                )
            }
        } else {
            if (activeSource.startsWith("schedule:")) {
                SilentTimerManager.releaseAutomationMute(appContext, activeSource, fromService = fromService)
            }
            evaluateGeofenceIfInside(appContext, now, fromService = fromService)
        }

        val nextTransition = nextAutomationTransitionMs(rules, geofences, now)
        if (nextTransition != Long.MAX_VALUE) {
            SilentTimerManager.scheduleExactOrFallbackAlarm(
                context = appContext,
                triggerAtMs = nextTransition,
                pendingIntent = pi,
                tagLabel = "automation next=$nextTransition",
            )
        } else {
            try {
                alarm.cancel(pi)
            } catch (_: Exception) {}
            pi.cancel()
        }
    }

    @Synchronized
    fun evaluateAfterManualEnd(context: Context, fromService: Boolean = false) {
        val appContext = context.applicationContext
        if (SilentTimerManager.isManualTimerActive(appContext)) return
        evaluateSchedulesAndReschedule(appContext, fromService = fromService)
    }

    private fun geofenceWindowDeadline(rule: GeofenceRule, now: Long): Long? {
        if (rule.hasTimeWindow) {
            return activeWindowEndMs(rule.daysMask, rule.startMinutes, rule.endMinutes, now)
        }
        val bit = dayBitForCalendar(Calendar.getInstance().get(Calendar.DAY_OF_WEEK))
        return if ((rule.daysMask and bit) != 0) 0L else null
    }

    private fun evaluateGeofenceIfInside(
        context: Context,
        now: Long = System.currentTimeMillis(),
        fromService: Boolean = false,
    ) {
        if (SilentTimerManager.isManualTimerActive(context)) return
        val currentSource = SilentTimerManager.getActiveSource(context)
        if (currentSource.startsWith("schedule:")) return

        val insideId = SilentTimerManager.prefs(context).getString(KEY_INSIDE_GEOFENCE_ID, "") ?: ""
        val rule = if (insideId.isNotEmpty()) {
            getGeofences(context).firstOrNull { it.id == insideId && it.enabled }
        } else null

        if (rule == null) {
            if (currentSource.startsWith("geofence:")) {
                SilentTimerManager.releaseAutomationMute(context, currentSource, fromService = fromService)
            }
            return
        }

        val source = "geofence:${rule.id}"
        if (currentSource.startsWith("geofence:") && currentSource != source) {
            SilentTimerManager.releaseAutomationMute(context, currentSource, fromService = fromService)
        }

        val deadlineMs = geofenceWindowDeadline(rule, now)
        if (deadlineMs == null) {
            if (SilentTimerManager.getActiveSource(context) == source) {
                SilentTimerManager.releaseAutomationMute(context, source, fromService = fromService)
            }
            return
        }

        SilentTimerManager.applyAutomationMute(
            context = context,
            source = source,
            label = rule.name,
            targetMode = rule.targetMode,
            restoreMode = rule.restoreMode,
            deadlineMs = deadlineMs,
            fromService = fromService,
        )
    }

    fun hasLocationPermission(context: Context): Boolean {
        return context.checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED
    }

    fun hasBackgroundLocationPermission(context: Context): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.Q ||
            context.checkSelfPermission(Manifest.permission.ACCESS_BACKGROUND_LOCATION) ==
            PackageManager.PERMISSION_GRANTED
    }

    fun requestForegroundLocation(activity: Activity) {
        activity.requestPermissions(
            arrayOf(
                Manifest.permission.ACCESS_FINE_LOCATION,
                Manifest.permission.ACCESS_COARSE_LOCATION,
            ),
            SilentTimerManager.LOCATION_PERMISSION_REQUEST_CODE
        )
    }

    fun requestBackgroundLocation(activity: Activity) {
        if (!hasLocationPermission(activity)) {
            requestForegroundLocation(activity)
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            // Android 11+ requires granting "Allow all the time" from App Location settings.
            activity.requestPermissions(
                arrayOf(Manifest.permission.ACCESS_BACKGROUND_LOCATION),
                SilentTimerManager.BACKGROUND_LOCATION_REQUEST_CODE
            )
        } else if (Build.VERSION.SDK_INT == Build.VERSION_CODES.Q) {
            activity.requestPermissions(
                arrayOf(Manifest.permission.ACCESS_BACKGROUND_LOCATION),
                SilentTimerManager.BACKGROUND_LOCATION_REQUEST_CODE
            )
        }
    }

    private fun geofencePendingIntent(context: Context, slot: Int, ruleId: String): PendingIntent {
        val intent = Intent(context, RestoreSoundReceiver::class.java).apply {
            action = SilentTimerManager.ACTION_GEOFENCE_EVENT
            putExtra(EXTRA_GEOFENCE_ID, ruleId)
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE
            else 0
        return PendingIntent.getBroadcast(
            context,
            GEOFENCE_REQ_BASE + slot,
            intent,
            flags
        )
    }

    private fun geofenceExitPendingIntent(context: Context, slot: Int, ruleId: String): PendingIntent {
        val intent = Intent(context, RestoreSoundReceiver::class.java).apply {
            action = SilentTimerManager.ACTION_GEOFENCE_EXIT_DWELL
            putExtra(EXTRA_GEOFENCE_ID, ruleId)
        }
        return PendingIntent.getBroadcast(
            context,
            GEOFENCE_EXIT_REQ_BASE + slot,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun pendingExitIds(context: Context): MutableSet<String> =
        SilentTimerManager.prefs(context)
            .getStringSet(KEY_PENDING_EXIT_GEOFENCE_IDS, emptySet())
            ?.toMutableSet()
            ?: mutableSetOf()

    private fun setPendingExitId(context: Context, ruleId: String, pending: Boolean) {
        val ids = pendingExitIds(context)
        val changed = if (pending) ids.add(ruleId) else ids.remove(ruleId)
        if (changed) {
            SilentTimerManager.prefs(context).edit()
                .putStringSet(KEY_PENDING_EXIT_GEOFENCE_IDS, ids)
                .commit()
        }
    }

    private fun cancelGeofenceExitDwell(context: Context, ruleId: String) {
        val rules = getGeofences(context)
        val slot = rules.indexOfFirst { it.id == ruleId }
        if (slot in 0 until MAX_GEOFENCE_SLOTS) {
            val pi = geofenceExitPendingIntent(context, slot, ruleId)
            val alarm = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
            try {
                alarm?.cancel(pi)
            } catch (_: Exception) {}
            pi.cancel()
        }
        setPendingExitId(context, ruleId, false)
    }

    private fun scheduleGeofenceExitDwell(context: Context, ruleId: String) {
        val rules = getGeofences(context)
        val slot = rules.indexOfFirst { it.id == ruleId }
        if (slot !in 0 until MAX_GEOFENCE_SLOTS) {
            confirmGeofenceExit(context, ruleId, fromService = false)
            return
        }
        setPendingExitId(context, ruleId, true)
        val triggerAtMs = System.currentTimeMillis() + GEOFENCE_EXIT_DWELL_MS
        SilentTimerManager.scheduleExactOrFallbackAlarm(
            context = context,
            triggerAtMs = triggerAtMs,
            pendingIntent = geofenceExitPendingIntent(context, slot, ruleId),
            tagLabel = "geofence exit dwell=$ruleId",
        )
    }

    @Synchronized
    fun syncGeofences(context: Context) {
        val appContext = context.applicationContext
        val lm = appContext.getSystemService(Context.LOCATION_SERVICE) as? LocationManager ?: return
        val enabledIds = getGeofences(appContext).filter { it.enabled }.map { it.id }.toSet()
        val stalePending = pendingExitIds(appContext).filterNot { it in enabledIds }
        if (stalePending.isNotEmpty()) {
            val kept = pendingExitIds(appContext).filter { it in enabledIds }.toSet()
            SilentTimerManager.prefs(appContext).edit()
                .putStringSet(KEY_PENDING_EXIT_GEOFENCE_IDS, kept)
                .commit()
        }

        for (slot in 0 until MAX_GEOFENCE_SLOTS) {
            val emptyIntent = PendingIntent.getBroadcast(
                appContext,
                GEOFENCE_REQ_BASE + slot,
                Intent(appContext, RestoreSoundReceiver::class.java).apply {
                    action = SilentTimerManager.ACTION_GEOFENCE_EVENT
                },
                PendingIntent.FLAG_NO_CREATE or
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE
                    else 0
            )
            if (emptyIntent != null) {
                try {
                    lm.removeProximityAlert(emptyIntent)
                } catch (_: SecurityException) {
                } catch (_: Exception) {}
                emptyIntent.cancel()
            }
        }

        if (!hasLocationPermission(appContext)) return
        val rules = getGeofences(appContext)
        for ((slot, rule) in rules.withIndex()) {
            if (slot >= MAX_GEOFENCE_SLOTS || !rule.enabled) continue
            try {
                val pi = geofencePendingIntent(appContext, slot, rule.id)
                lm.addProximityAlert(
                    rule.latitude,
                    rule.longitude,
                    rule.radiusMeters.toFloat(),
                    -1L,
                    pi
                )
            } catch (e: SecurityException) {
                Log.w(TAG, "Missing location permission for proximity alert ${rule.id}", e)
            } catch (e: Exception) {
                Log.w(TAG, "Failed registering geofence ${rule.id}", e)
            }
        }
    }

    @Synchronized
    fun handleGeofenceTransition(
        context: Context,
        ruleId: String,
        entering: Boolean,
        fromService: Boolean = false,
    ) {
        val appContext = context.applicationContext
        val p = SilentTimerManager.prefs(appContext)
        val rule = getGeofences(appContext).firstOrNull { it.id == ruleId && it.enabled } ?: return
        val source = "geofence:${rule.id}"

        if (entering) {
            cancelGeofenceExitDwell(appContext, rule.id)
            p.edit().putString(KEY_INSIDE_GEOFENCE_ID, rule.id).commit()
            SilentTimerManager.clearSuppressedForSource(appContext, source)
            evaluateGeofenceIfInside(appContext, fromService = fromService)
        } else {
            // Apply 75s exit-dwell hysteresis to avoid false sound restores from indoor GPS drift.
            Log.i(TAG, "GEOFENCE EXIT DWELL STARTED (75s): ${rule.name}")
            scheduleGeofenceExitDwell(appContext, rule.id)
        }
    }

    @Synchronized
    fun confirmGeofenceExit(
        context: Context,
        ruleId: String,
        fromService: Boolean = false,
    ) {
        val appContext = context.applicationContext
        if (ruleId !in pendingExitIds(appContext)) {
            Log.i(TAG, "GEOFENCE EXIT CANCELLED (re-entered during dwell): $ruleId")
            return
        }
        setPendingExitId(appContext, ruleId, false)
        val p = SilentTimerManager.prefs(appContext)
        if (p.getString(KEY_INSIDE_GEOFENCE_ID, "") == ruleId) {
            p.edit().remove(KEY_INSIDE_GEOFENCE_ID).commit()
        }
        SilentTimerManager.releaseAutomationMute(appContext, "geofence:$ruleId", fromService = fromService)
        evaluateSchedulesAndReschedule(appContext, fromService = fromService)
    }

    fun captureCurrentLocation(
        context: Context,
        onComplete: (Map<String, Any>?) -> Unit,
    ) {
        if (!hasLocationPermission(context)) {
            onComplete(null)
            return
        }
        val lm = context.getSystemService(Context.LOCATION_SERVICE) as? LocationManager
        if (lm == null) {
            onComplete(null)
            return
        }

        val candidates = buildList {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) add(LocationManager.FUSED_PROVIDER)
            add(LocationManager.GPS_PROVIDER)
            add(LocationManager.NETWORK_PROVIDER)
        }.filter {
            try {
                lm.isProviderEnabled(it)
            } catch (_: Exception) {
                false
            }
        }

        var bestLast: Location? = null
        for (p in candidates) {
            try {
                val loc = lm.getLastKnownLocation(p)
                if (loc != null && (bestLast == null || loc.time > bestLast.time)) {
                    bestLast = loc
                }
            } catch (_: SecurityException) {}
        }

        // If a fresh (< 2 min) fix exists, return immediately without keeping the GPS radio waiting.
        if (bestLast != null && System.currentTimeMillis() - bestLast.time <= 120_000L) {
            onComplete(
                mapOf(
                    "latitude" to bestLast.latitude,
                    "longitude" to bestLast.longitude,
                    "accuracy" to bestLast.accuracy.toDouble(),
                )
            )
            return
        }

        val provider = candidates.firstOrNull()
        if (provider == null) {
            onComplete(bestLast?.let {
                mapOf("latitude" to it.latitude, "longitude" to it.longitude, "accuracy" to it.accuracy.toDouble())
            })
            return
        }

        val done = AtomicBoolean(false)
        val handler = Handler(Looper.getMainLooper())
        val cancelSignal = CancellationSignal()

        fun finish(loc: Location?) {
            if (!done.compareAndSet(false, true)) return
            val resolved = loc ?: bestLast
            handler.post {
                onComplete(resolved?.let {
                    mapOf("latitude" to it.latitude, "longitude" to it.longitude, "accuracy" to it.accuracy.toDouble())
                })
            }
        }

        handler.postDelayed({
            cancelSignal.cancel()
            finish(null)
        }, 7000L)

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                lm.getCurrentLocation(
                    provider,
                    cancelSignal,
                    context.mainExecutor,
                ) { location -> finish(location) }
            } else {
                @Suppress("DEPRECATION")
                lm.requestSingleUpdate(
                    provider,
                    object : LocationListener {
                        override fun onLocationChanged(location: Location) {
                            finish(location)
                        }
                        @Deprecated("Deprecated in Android API")
                        override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
                        override fun onProviderEnabled(provider: String) {}
                        override fun onProviderDisabled(provider: String) {}
                    },
                    Looper.getMainLooper()
                )
            }
        } catch (e: SecurityException) {
            Log.w(TAG, "Location capture failed", e)
            finish(null)
        }
    }

    private fun formatAddresses(addresses: List<Address>): List<Map<String, Any>> {
        return addresses.mapNotNull { addr ->
            val line = (0..addr.maxAddressLineIndex)
                .mapNotNull { idx -> addr.getAddressLine(idx)?.takeIf { it.isNotBlank() } }
                .joinToString(", ")
                .ifBlank { listOfNotNull(addr.featureName, addr.locality, addr.adminArea).joinToString(", ") }
            val title = addr.featureName
                ?.takeIf { it.isNotBlank() && !it.all { ch -> ch.isDigit() } }
                ?: line.substringBefore(',').trim().ifBlank { "Location" }
            mapOf(
                "name" to title,
                "address" to line.ifBlank { "${addr.latitude}, ${addr.longitude}" },
                "latitude" to addr.latitude,
                "longitude" to addr.longitude,
            )
        }
    }

    fun searchPlaceCoordinates(
        context: Context,
        query: String,
        onComplete: (List<Map<String, Any>>) -> Unit,
    ) {
        val trimmed = query.trim()
        val handler = Handler(Looper.getMainLooper())
        if (trimmed.isEmpty() || !Geocoder.isPresent()) {
            handler.post { onComplete(emptyList()) }
            return
        }
        val geocoder = Geocoder(context, Locale.getDefault())
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                geocoder.getFromLocationName(trimmed, 5, object : Geocoder.GeocodeListener {
                    override fun onGeocode(addresses: MutableList<Address>) {
                        val mapped = formatAddresses(addresses)
                        handler.post { onComplete(mapped) }
                    }

                    override fun onError(errorMessage: String?) {
                        handler.post { onComplete(emptyList()) }
                    }
                })
            } else {
                Thread {
                    val mapped = try {
                        @Suppress("DEPRECATION")
                        formatAddresses(geocoder.getFromLocationName(trimmed, 5) ?: emptyList())
                    } catch (_: Exception) {
                        emptyList()
                    }
                    handler.post { onComplete(mapped) }
                }.start()
            }
        } catch (e: Exception) {
            Log.w(TAG, "Geocoder lookup failed for '$trimmed'", e)
            handler.post { onComplete(emptyList()) }
        }
    }

    fun exportSchedulesJson(context: Context): JSONArray {
        val arr = JSONArray()
        for (rule in getSchedules(context)) arr.put(rule.toJson())
        return arr
    }

    fun exportGeofencesJson(context: Context): JSONArray {
        val arr = JSONArray()
        for (rule in getGeofences(context)) arr.put(rule.toJson())
        return arr
    }

    @Synchronized
    fun importBackupPayload(context: Context, root: JSONObject): Pair<Int, Int> {
        val appContext = context.applicationContext
        root.optJSONObject("preferences")?.let {
            SilentTimerManager.restorePrefsFromJson(appContext, it)
        }
        val schedulesList = mutableListOf<Map<String, Any?>>()
        val schedulesArr = root.optJSONArray("schedules")
        if (schedulesArr != null) {
            for (i in 0 until schedulesArr.length()) {
                val o = schedulesArr.optJSONObject(i) ?: continue
                schedulesList.add(
                    mapOf(
                        "id" to o.optString("id", ""),
                        "label" to o.optString("label", "Schedule"),
                        "daysMask" to o.optInt("daysMask", 127),
                        "startMinutes" to o.optInt("startMinutes", -1),
                        "endMinutes" to o.optInt("endMinutes", -1),
                        "targetMode" to o.optString("targetMode", "vibrate"),
                        "restoreMode" to o.optString("restoreMode", "previous"),
                        "enabled" to o.optBoolean("enabled", true),
                        "skipNextOccurrence" to o.optBoolean("skipNextOccurrence", false),
                    )
                )
            }
        }
        saveSchedules(appContext, schedulesList)

        val geofencesList = mutableListOf<Map<String, Any?>>()
        val geofencesArr = root.optJSONArray("geofences")
        if (geofencesArr != null) {
            for (i in 0 until geofencesArr.length()) {
                val o = geofencesArr.optJSONObject(i) ?: continue
                if (!o.has("latitude") || !o.has("longitude")) continue
                geofencesList.add(
                    mapOf(
                        "id" to o.optString("id", ""),
                        "name" to o.optString("name", "Place"),
                        "latitude" to o.optDouble("latitude", 0.0),
                        "longitude" to o.optDouble("longitude", 0.0),
                        "radiusMeters" to o.optInt("radiusMeters", 200),
                        "daysMask" to o.optInt("daysMask", 127),
                        "startMinutes" to o.optInt("startMinutes", -1),
                        "endMinutes" to o.optInt("endMinutes", -1),
                        "targetMode" to o.optString("targetMode", "vibrate"),
                        "restoreMode" to o.optString("restoreMode", "previous"),
                        "enabled" to o.optBoolean("enabled", true),
                    )
                )
            }
        }
        saveGeofences(appContext, geofencesList)
        return getSchedules(appContext).size to getGeofences(appContext).size
    }

    fun syncAllOnBoot(context: Context) {
        evaluateSchedulesAndReschedule(context)
        syncGeofences(context)
    }
}
