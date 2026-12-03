package com.manik.silenttimer.silent_timer

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.location.LocationManager
import android.os.PowerManager
import android.util.Log

class RestoreSoundReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val powerManager = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
        val wakeLock = powerManager?.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "SilentTimer:RestoreWakeLock"
        )
        try {
            wakeLock?.acquire(10_000L)

            when (intent.action) {
                SilentTimerManager.ACTION_STOP_TIMER -> SilentTimerManager.stop(context)
                SilentTimerManager.ACTION_EXTEND_5 -> SilentTimerManager.extend(context, 5)
                SilentTimerManager.ACTION_EXTEND_10 -> SilentTimerManager.extend(context, 10)
                SilentTimerManager.ACTION_WIDGET_START -> {
                    val minutes = SilentTimerManager.getWidgetPresetMinutes(context)
                    SilentTimerManager.start(context, minutes)
                }
                SilentTimerManager.ACTION_AUTOMATION_ALARM ->
                    AutomationManager.evaluateSchedulesAndReschedule(context)
                SilentTimerManager.ACTION_GEOFENCE_EVENT -> {
                    val id = intent.getStringExtra(AutomationManager.EXTRA_GEOFENCE_ID)
                    if (!id.isNullOrBlank()) {
                        val entering = intent.getBooleanExtra(LocationManager.KEY_PROXIMITY_ENTERING, false)
                        AutomationManager.handleGeofenceTransition(context, id, entering)
                    }
                }
                else -> {
                    val session = intent.getLongExtra(SilentTimerManager.EXTRA_SESSION, -1L)
                    if (session == -1L) {
                        Log.w("SilentTimer", "Missing session ID in alarm broadcast")
                        return
                    }
                    SilentTimerManager.completeIfDue(context, session, vibrateOnEnd = true)
                }
            }
        } catch (e: Exception) {
            Log.e("SilentTimer", "Timer receiver action failed", e)
        } finally {
            try {
                if (wakeLock?.isHeld == true) {
                    wakeLock.release()
                }
            } catch (_: Exception) {
                // Ignore WakeLock release errors on already-released locks.
            }
        }
    }
}
