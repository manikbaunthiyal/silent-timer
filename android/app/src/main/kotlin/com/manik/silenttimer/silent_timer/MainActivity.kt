package com.manik.silenttimer.silent_timer

import android.app.Activity
import android.app.AlarmManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.io.ByteArrayOutputStream

class MainActivity : FlutterActivity() {

    private val channelName = "com.manik.silenttimer/silent_timer"
    private var pendingLocationPermissionResult: MethodChannel.Result? = null
    private var pendingExportResult: MethodChannel.Result? = null
    private var pendingExportJson: String? = null
    private var pendingExportCounts: Pair<Int, Int> = 0 to 0
    private var pendingImportResult: MethodChannel.Result? = null

    companion object {
        private const val EXPORT_BACKUP_REQUEST_CODE = 7401
        private const val IMPORT_BACKUP_REQUEST_CODE = 7402
        private const val MAX_BACKUP_BYTES = 1_048_576
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        unlockHighRefreshRate()
    }

    private fun unlockHighRefreshRate() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        val currentDisplay = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            display
        } else {
            @Suppress("DEPRECATION")
            windowManager.defaultDisplay
        } ?: return

        val currentMode = currentDisplay.mode
        val bestMode = currentDisplay.supportedModes
            .filter {
                it.physicalWidth == currentMode.physicalWidth &&
                    it.physicalHeight == currentMode.physicalHeight
            }
            .maxByOrNull { it.refreshRate } ?: return

        val params = window.attributes
        params.preferredDisplayModeId = bestMode.modeId
        params.preferredRefreshRate = bestMode.refreshRate
        window.attributes = params
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            channelName
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "hasPermission" -> result.success(SilentTimerManager.hasPermission(this))
                "openPermissionSettings" -> {
                    SilentTimerManager.openPermissionSettings(this)
                    result.success(true)
                }
                "canScheduleExactAlarms" ->
                    result.success(SilentTimerManager.canScheduleExactAlarms(this))
                "openExactAlarmSettings" -> {
                    SilentTimerManager.openExactAlarmSettings(this)
                    result.success(true)
                }
                "hasNotificationPermission" ->
                    result.success(SilentTimerManager.hasNotificationPermission(this))
                "requestNotificationPermission" -> {
                    SilentTimerManager.requestNotificationPermission(this)
                    result.success(true)
                }
                "canPostPromotedNotifications" ->
                    result.success(SilentTimerManager.canPostPromotedNotifications(this))
                "openPromotedNotificationSettings" -> {
                    SilentTimerManager.openPromotedNotificationSettings(this)
                    result.success(true)
                }
                "isIgnoringBatteryOptimizations" ->
                    result.success(SilentTimerManager.isIgnoringBatteryOptimizations(this))
                "openBatteryOptimizationSettings" -> {
                    SilentTimerManager.openBatteryOptimizationSettings(this)
                    result.success(true)
                }
                "startTimer" -> {
                    val minutes = call.argument<Int>("minutes") ?: 5
                    result.success(SilentTimerManager.start(this, minutes))
                }
                "extendTimer" -> {
                    val minutes = call.argument<Int>("minutes") ?: 5
                    result.success(SilentTimerManager.extend(this, minutes))
                }
                "stopTimer" -> result.success(SilentTimerManager.stop(this))
                "getRemainingTime" -> result.success(SilentTimerManager.getRemainingTime(this))
                "getTotalDurationMs" -> result.success(SilentTimerManager.getTotalDurationMs(this))
                "getActiveState" -> result.success(
                    mapOf(
                        "remainingMs" to SilentTimerManager.getRemainingTime(this),
                        "totalDurationMs" to SilentTimerManager.getTotalDurationMs(this),
                        "source" to SilentTimerManager.getActiveSource(this),
                        "label" to SilentTimerManager.getActiveLabel(this),
                        "activeAutomationReason" to AutomationManager.getActiveAutomationReason(this),
                    )
                )
                "getNextAlarmClock" -> {
                    val alarmManager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
                    val triggerTime = alarmManager.nextAlarmClock?.triggerTime
                    val now = System.currentTimeMillis()
                    if (triggerTime == null || triggerTime <= now) {
                        result.success(null)
                    } else {
                        val ceilMinutes = ((triggerTime - now) + 59_999L) / 60_000L
                        result.success(
                            mapOf(
                                "triggerTimeMillis" to triggerTime,
                                "remainingMinutes" to ceilMinutes.coerceAtLeast(1L),
                            )
                        )
                    }
                }
                "getReliabilityHealth" -> {
                    val batteryOk = SilentTimerManager.isIgnoringBatteryOptimizations(this)
                    val exactAlarmOk = SilentTimerManager.canScheduleExactAlarms(this)
                    val dndOk = SilentTimerManager.hasPermission(this)
                    val bgLocationOk = AutomationManager.hasBackgroundLocationPermission(this)
                    val promotedOk = SilentTimerManager.canPostPromotedNotificationsReflective(this)
                    val hasEnabledGeofences = AutomationManager.getGeofences(this).any { it.enabled }
                    val allHealthy = batteryOk && exactAlarmOk && dndOk && promotedOk &&
                        (!hasEnabledGeofences || bgLocationOk)
                    result.success(
                        mapOf(
                            "ignoringBatteryOptimizations" to batteryOk,
                            "canScheduleExactAlarms" to exactAlarmOk,
                            "dndAccessGranted" to dndOk,
                            "backgroundLocationGranted" to bgLocationOk,
                            "promotedNotificationsAllowed" to promotedOk,
                            "allHealthy" to allHealthy,
                        )
                    )
                }
                "openReliabilitySetting" -> {
                    val target = call.argument<String>("target") ?: ""
                    when (target) {
                        "battery" -> SilentTimerManager.openBatteryOptimizationSettings(this)
                        "exact_alarm" -> SilentTimerManager.openExactAlarmSettings(this)
                        "dnd" -> SilentTimerManager.openPermissionSettings(this)
                        "location" -> SilentTimerManager.safeLaunchSettings(
                            this,
                            Intent(
                                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.parse("package:$packageName")
                            )
                        )
                        "notifications" -> {
                            val notifIntent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                    putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                                }
                            } else {
                                Intent(
                                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                    Uri.parse("package:$packageName")
                                )
                            }
                            SilentTimerManager.safeLaunchSettings(this, notifIntent)
                        }
                        else -> SilentTimerManager.safeLaunchSettings(this)
                    }
                    result.success(true)
                }
                "skipNextSchedule" -> {
                    val id = call.argument<String>("id") ?: ""
                    val skip = call.argument<Boolean>("skip") ?: false
                    result.success(AutomationManager.skipNextSchedule(this, id, skip))
                }
                "exportBackupJson" -> {
                    pendingExportResult?.success(
                        mapOf("status" to "cancelled", "schedulesCount" to 0, "geofencesCount" to 0)
                    )
                    pendingExportResult = null
                    val schedulesJson = AutomationManager.exportSchedulesJson(this)
                    val geofencesJson = AutomationManager.exportGeofencesJson(this)
                    val payload = JSONObject()
                        .put("schemaVersion", 1)
                        .put("exportedAtMillis", System.currentTimeMillis())
                        .put("preferences", JSONObject(SilentTimerManager.exportPrefsMap(this)))
                        .put("schedules", schedulesJson)
                        .put("geofences", geofencesJson)
                        .toString(2)
                    pendingExportResult = result
                    pendingExportJson = payload
                    pendingExportCounts = schedulesJson.length() to geofencesJson.length()
                    val createIntent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "application/json"
                        putExtra(Intent.EXTRA_TITLE, "silent_timer_backup.json")
                    }
                    try {
                        startActivityForResult(createIntent, EXPORT_BACKUP_REQUEST_CODE)
                    } catch (_: Exception) {
                        pendingExportResult = null
                        pendingExportJson = null
                        result.success(
                            mapOf("status" to "cancelled", "schedulesCount" to 0, "geofencesCount" to 0)
                        )
                    }
                }
                "importBackupJson" -> {
                    pendingImportResult?.success(
                        mapOf("status" to "cancelled", "schedulesCount" to 0, "geofencesCount" to 0)
                    )
                    pendingImportResult = result
                    val openIntent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "*/*"
                        putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("application/json", "text/plain"))
                    }
                    try {
                        startActivityForResult(openIntent, IMPORT_BACKUP_REQUEST_CODE)
                    } catch (_: Exception) {
                        pendingImportResult = null
                        result.success(
                            mapOf("status" to "cancelled", "schedulesCount" to 0, "geofencesCount" to 0)
                        )
                    }
                }
                "getThemeMode" -> result.success(SilentTimerManager.getThemeMode(this))
                "setThemeMode" -> {
                    val mode = call.argument<String>("mode") ?: "system"
                    result.success(SilentTimerManager.setThemeMode(this, mode))
                }
                "getLayoutStyle" -> result.success(SilentTimerManager.getLayoutStyle(this))
                "setLayoutStyle" -> {
                    val style = call.argument<String>("style") ?: "clock"
                    result.success(SilentTimerManager.setLayoutStyle(this, style))
                }
                "getExtraPresetMinutes" ->
                    result.success(SilentTimerManager.getExtraPresetMinutes(this))
                "setExtraPresetMinutes" -> {
                    val minutes = call.argument<Int>("minutes") ?: 0
                    result.success(SilentTimerManager.setExtraPresetMinutes(this, minutes))
                }
                "getTargetMode" -> result.success(SilentTimerManager.getTargetMode(this))
                "setTargetMode" -> {
                    val mode = call.argument<String>("mode") ?: "vibrate"
                    result.success(SilentTimerManager.setTargetMode(this, mode))
                }
                "getRestoreMode" -> result.success(SilentTimerManager.getRestoreMode(this))
                "setRestoreMode" -> {
                    val mode = call.argument<String>("mode") ?: "previous"
                    result.success(SilentTimerManager.setRestoreMode(this, mode))
                }
                "getCompletionHaptic" -> result.success(SilentTimerManager.getCompletionHaptic(this))
                "setCompletionHaptic" -> {
                    val pattern = call.argument<String>("pattern") ?: "double"
                    result.success(SilentTimerManager.setCompletionHaptic(this, pattern))
                }
                "getRecentDurations" ->
                    result.success(SilentTimerManager.getRecentDurations(this))
                "getSchedules" ->
                    result.success(AutomationManager.getSchedules(this).map { it.toMap() })
                "saveSchedules" -> {
                    @Suppress("UNCHECKED_CAST")
                    val list = call.argument<List<Map<String, Any?>>>("schedules") ?: emptyList()
                    result.success(AutomationManager.saveSchedules(this, list))
                }
                "getGeofences" ->
                    result.success(AutomationManager.getGeofences(this).map { it.toMap() })
                "saveGeofences" -> {
                    @Suppress("UNCHECKED_CAST")
                    val list = call.argument<List<Map<String, Any?>>>("geofences") ?: emptyList()
                    result.success(AutomationManager.saveGeofences(this, list))
                }
                "hasLocationPermission" ->
                    result.success(AutomationManager.hasLocationPermission(this))
                "hasBackgroundLocationPermission" ->
                    result.success(AutomationManager.hasBackgroundLocationPermission(this))
                "requestLocationPermission" -> {
                    pendingLocationPermissionResult?.success(false)
                    pendingLocationPermissionResult = result
                    AutomationManager.requestForegroundLocation(this)
                }
                "requestBackgroundLocationPermission" -> {
                    pendingLocationPermissionResult?.success(false)
                    pendingLocationPermissionResult = result
                    AutomationManager.requestBackgroundLocation(this)
                }
                "openAppLocationSettings" -> {
                    SilentTimerManager.safeLaunchSettings(
                        this,
                        Intent(
                            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.parse("package:$packageName")
                        )
                    )
                    result.success(true)
                }
                "getCurrentLocation" -> {
                    AutomationManager.captureCurrentLocation(this) { loc ->
                        result.success(loc)
                    }
                }
                "searchLocation" -> {
                    val query = call.argument<String>("query") ?: ""
                    AutomationManager.searchPlaceCoordinates(this, query) { items ->
                        result.success(items)
                    }
                }
                "openMapPicker" -> {
                    val query = (call.argument<String>("query") ?: "").trim()
                    val lat = call.argument<Double>("latitude")
                    val lng = call.argument<Double>("longitude")
                    val uri = when {
                        lat != null && lng != null ->
                            Uri.parse("geo:$lat,$lng?q=$lat,$lng(${Uri.encode(query.ifBlank { "Selected Place" })})")
                        query.isNotEmpty() -> Uri.parse("geo:0,0?q=${Uri.encode(query)}")
                        else -> Uri.parse("geo:0,0?q=")
                    }
                    val mapIntent = Intent(Intent.ACTION_VIEW, uri)
                    val chooser = Intent.createChooser(mapIntent, "Pick Location in Maps")
                    val opened = try {
                        startActivity(chooser)
                        true
                    } catch (_: Exception) {
                        try {
                            startActivity(mapIntent)
                            true
                        } catch (_: Exception) {
                            false
                        }
                    }
                    result.success(opened)
                }
                "getPendingSharedLocation" -> {
                    val action = intent?.action
                    val payload = when (action) {
                        Intent.ACTION_SEND -> {
                            val raw = intent?.getStringExtra(Intent.EXTRA_TEXT) ?: ""
                            val subject = intent?.getStringExtra(Intent.EXTRA_SUBJECT) ?: ""
                            if (raw.isNotBlank() || subject.isNotBlank()) {
                                mapOf("raw" to raw, "title" to subject)
                            } else null
                        }
                        Intent.ACTION_VIEW -> {
                            val data = intent?.dataString ?: ""
                            if (data.startsWith("geo:", ignoreCase = true)) {
                                mapOf("raw" to data, "title" to "")
                            } else null
                        }
                        else -> null
                    }
                    result.success(payload)
                }
                "clearPendingSharedLocation" -> {
                    if (intent?.action == Intent.ACTION_SEND ||
                        (intent?.action == Intent.ACTION_VIEW &&
                            intent?.dataString?.startsWith("geo:", ignoreCase = true) == true)
                    ) {
                        val cleaned = (intent?.let { Intent(it) } ?: Intent()).apply {
                            action = null
                            data = null
                            removeExtra(Intent.EXTRA_TEXT)
                            removeExtra(Intent.EXTRA_SUBJECT)
                        }
                        setIntent(cleaned)
                    }
                    result.success(true)
                }
                "getLaunchAction" -> result.success(intent?.action)
                "clearLaunchAction" -> {
                    val cleaned = (intent?.let { Intent(it) } ?: Intent()).apply { action = null }
                    setIntent(cleaned)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        when (requestCode) {
            SilentTimerManager.LOCATION_PERMISSION_REQUEST_CODE -> {
                val granted = AutomationManager.hasLocationPermission(this)
                if (granted) AutomationManager.syncGeofences(this)
                pendingLocationPermissionResult?.success(granted)
                pendingLocationPermissionResult = null
            }
            SilentTimerManager.BACKGROUND_LOCATION_REQUEST_CODE -> {
                val granted = AutomationManager.hasBackgroundLocationPermission(this)
                if (granted) AutomationManager.syncGeofences(this)
                pendingLocationPermissionResult?.success(granted)
                pendingLocationPermissionResult = null
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        when (requestCode) {
            EXPORT_BACKUP_REQUEST_CODE -> {
                val callback = pendingExportResult
                val jsonText = pendingExportJson
                val counts = pendingExportCounts
                pendingExportResult = null
                pendingExportJson = null
                if (callback == null) return

                val uri = data?.data
                if (resultCode != Activity.RESULT_OK || uri == null || jsonText == null) {
                    callback.success(
                        mapOf("status" to "cancelled", "schedulesCount" to 0, "geofencesCount" to 0)
                    )
                    return
                }
                try {
                    contentResolver.openOutputStream(uri)?.use { out ->
                        out.write(jsonText.toByteArray(Charsets.UTF_8))
                        out.flush()
                    } ?: throw IllegalStateException("Null output stream")
                    callback.success(
                        mapOf(
                            "status" to "saved",
                            "schedulesCount" to counts.first,
                            "geofencesCount" to counts.second,
                        )
                    )
                } catch (_: Exception) {
                    callback.success(
                        mapOf("status" to "cancelled", "schedulesCount" to 0, "geofencesCount" to 0)
                    )
                }
            }
            IMPORT_BACKUP_REQUEST_CODE -> {
                val callback = pendingImportResult
                pendingImportResult = null
                if (callback == null) return

                val uri = data?.data
                if (resultCode != Activity.RESULT_OK || uri == null) {
                    callback.success(
                        mapOf("status" to "cancelled", "schedulesCount" to 0, "geofencesCount" to 0)
                    )
                    return
                }
                try {
                    val bytes = contentResolver.openInputStream(uri)?.use { input ->
                        val buffer = ByteArray(8192)
                        val out = ByteArrayOutputStream()
                        var total = 0
                        while (true) {
                            val read = input.read(buffer)
                            if (read == -1) break
                            total += read
                            if (total > MAX_BACKUP_BYTES) {
                                callback.success(
                                    mapOf("status" to "invalid", "schedulesCount" to 0, "geofencesCount" to 0)
                                )
                                return
                            }
                            out.write(buffer, 0, read)
                        }
                        out.toByteArray()
                    } ?: throw IllegalStateException("Null input stream")

                    val root = JSONObject(String(bytes, Charsets.UTF_8))
                    if (root.optInt("schemaVersion", -1) != 1) {
                        callback.success(
                            mapOf("status" to "invalid", "schedulesCount" to 0, "geofencesCount" to 0)
                        )
                        return
                    }
                    val counts = AutomationManager.importBackupPayload(this, root)
                    callback.success(
                        mapOf(
                            "status" to "restored",
                            "schedulesCount" to counts.first,
                            "geofencesCount" to counts.second,
                        )
                    )
                } catch (_: Exception) {
                    callback.success(
                        mapOf("status" to "invalid", "schedulesCount" to 0, "geofencesCount" to 0)
                    )
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
    }
}
