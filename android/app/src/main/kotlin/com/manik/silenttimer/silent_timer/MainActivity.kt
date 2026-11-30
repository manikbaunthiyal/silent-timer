package com.manik.silenttimer.silent_timer

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val channelName = "com.manik.silenttimer/silent_timer"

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
                "stopTimer" -> result.success(SilentTimerManager.stop(this))
                "getRemainingTime" -> result.success(SilentTimerManager.getRemainingTime(this))
                "getTotalDurationMs" -> result.success(SilentTimerManager.getTotalDurationMs(this))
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

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
    }
}
