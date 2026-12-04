package com.manik.silenttimer.silent_timer

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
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
            SilentTimerService.dispatchAction(context, intent)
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
