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

            if (intent.action == SilentTimerManager.ACTION_STOP_TIMER) {
                SilentTimerManager.stop(context)
                return
            }

            val session = intent.getLongExtra(SilentTimerManager.EXTRA_SESSION, -1L)
            if (session == -1L) {
                Log.w("SilentTimer", "Missing session ID in alarm broadcast")
                return
            }

            SilentTimerManager.completeIfDue(context, session, vibrateOnEnd = true)
        } catch (e: Exception) {
            Log.e("SilentTimer", "Timer-end alert or restore failed", e)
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
