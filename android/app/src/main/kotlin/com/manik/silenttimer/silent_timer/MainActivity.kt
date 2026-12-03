package com.manik.silenttimer.silent_timer

import android.content.Intent
import android.net.Uri
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val channelName = "com.manik.silenttimer/silent_timer"
    private var pendingLocationPermissionResult: MethodChannel.Result? = null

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
                    )
                )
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

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
    }
}
