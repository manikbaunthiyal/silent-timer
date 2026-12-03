package com.manik.silenttimer.silent_timer

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.text.format.DateFormat
import android.util.Log
import java.util.Date

class SilentTimerService : Service() {

    companion object {
        private const val TAG = "SilentTimer"
        private const val CHANNEL_ID = "silent_timer_active"
        private const val NOTIFICATION_ID = 7109
        private const val EXTRA_DEADLINE = "deadline"
        private const val CHECK_INTERVAL_MS = 15_000L

        fun start(context: Context, deadline: Long, session: Long) {
            val intent = Intent(context, SilentTimerService::class.java).apply {
                putExtra(EXTRA_DEADLINE, deadline)
                putExtra(SilentTimerManager.EXTRA_SESSION, session)
            }
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(intent)
                } else {
                    context.startService(intent)
                }
            } catch (e: Exception) {
                Log.w(TAG, "Could not start foreground service", e)
            }
        }

        fun stop(context: Context) {
            try {
                context.stopService(Intent(context, SilentTimerService::class.java))
            } catch (e: Exception) {
                Log.w(TAG, "Could not stop foreground service", e)
            }
        }
    }

    private val handler = Handler(Looper.getMainLooper())
    private var activeDeadline: Long = 0L
    private var activeSession: Long = -1L

    private val ticker = object : Runnable {
        override fun run() {
            val source = SilentTimerManager.getActiveSource(this@SilentTimerService)
            val deadline = SilentTimerManager.getActiveDeadline(this@SilentTimerService)
            val session = SilentTimerManager.getActiveSession(this@SilentTimerService)
            if (source.isEmpty() || session <= 0L) {
                stopForegroundCompat()
                stopSelf()
                return
            }
            if (source.startsWith("geofence:") && deadline <= 0L) {
                return
            }
            if (deadline <= 0L) {
                stopForegroundCompat()
                stopSelf()
                return
            }

            val remaining = deadline - System.currentTimeMillis()
            if (remaining <= 0L) {
                if (source.startsWith("schedule:")) {
                    AutomationManager.evaluateSchedulesAndReschedule(this@SilentTimerService)
                } else {
                    SilentTimerManager.completeIfDue(this@SilentTimerService, session)
                }
                if (SilentTimerManager.getActiveSource(this@SilentTimerService).isEmpty()) {
                    stopForegroundCompat()
                    stopSelf()
                }
                return
            }

            val delay = remaining.coerceAtMost(CHECK_INTERVAL_MS)
            handler.postDelayed(this, delay)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        ensureNotificationChannel()

        val source = SilentTimerManager.getActiveSource(this)
        val label = SilentTimerManager.getActiveLabel(this)
        val storedDeadline = SilentTimerManager.getActiveDeadline(this)
        val storedSession = SilentTimerManager.getActiveSession(this)
        val deadline = intent?.getLongExtra(EXTRA_DEADLINE, storedDeadline) ?: storedDeadline
        val session = intent?.getLongExtra(SilentTimerManager.EXTRA_SESSION, storedSession)
            ?: storedSession

        activeDeadline = if (source.isNotEmpty()) storedDeadline else deadline
        activeSession = if (storedSession > 0L) storedSession else session

        // Always enter foreground before inspecting expiration so Android 8-16 never throws.
        val notification = buildNotification(activeDeadline, source, label)
        startForegroundCompat(notification)

        if (source.isEmpty() || activeSession <= 0L) {
            stopForegroundCompat()
            stopSelf()
            return START_NOT_STICKY
        }

        if (source.startsWith("geofence:") && activeDeadline <= 0L) {
            handler.removeCallbacks(ticker)
            return START_STICKY
        }

        if (activeDeadline <= 0L) {
            stopForegroundCompat()
            stopSelf()
            return START_NOT_STICKY
        }

        val remaining = activeDeadline - System.currentTimeMillis()
        if (remaining <= 0L) {
            if (source.startsWith("schedule:")) {
                AutomationManager.evaluateSchedulesAndReschedule(this)
            } else {
                SilentTimerManager.completeIfDue(this, activeSession)
            }
            if (SilentTimerManager.getActiveSource(this).isEmpty()) {
                stopForegroundCompat()
                stopSelf()
            }
            return START_NOT_STICKY
        }

        handler.removeCallbacks(ticker)
        handler.postDelayed(ticker, remaining.coerceAtMost(CHECK_INTERVAL_MS))
        return START_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        super.onTaskRemoved(rootIntent)
        if (SilentTimerManager.getActiveSource(this).isNotEmpty()) {
            SilentTimerManager.syncStateOnBoot(this)
        }
    }

    override fun onDestroy() {
        handler.removeCallbacks(ticker)
        super.onDestroy()
    }

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (manager.getNotificationChannel(CHANNEL_ID) == null) {
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    "Active Silent Timer",
                    NotificationManager.IMPORTANCE_LOW
                ).apply {
                    description = "Keeps the silent countdown running in the background"
                    setShowBadge(false)
                }
                manager.createNotificationChannel(channel)
            }
        }
    }

    private fun receiverActionIntent(action: String, requestCode: Int): PendingIntent {
        val intent = Intent(this, RestoreSoundReceiver::class.java).apply {
            this.action = action
        }
        return PendingIntent.getBroadcast(
            this,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun buildNotification(deadline: Long, source: String, label: String): Notification {
        val openAppIntent = PendingIntent.getActivity(
            this,
            7110,
            Intent(this, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val stopAction = Notification.Action.Builder(
            Icon.createWithResource(this, android.R.drawable.ic_media_pause),
            "Stop",
            receiverActionIntent(SilentTimerManager.ACTION_STOP_TIMER, 7111)
        ).build()

        val modeLabel = if (SilentTimerManager.getTargetMode(this) == "silent") "Silent" else "Vibration"
        val isGeofence = source.startsWith("geofence:") && deadline <= 0L
        val title = when {
            isGeofence -> "Location quiet: ${label.ifBlank { "Active" }}"
            source.startsWith("schedule:") -> "Schedule: ${label.ifBlank { "Active" }}"
            else -> "Silent Timer active"
        }

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this).setPriority(Notification.PRIORITY_LOW)
        }

        builder
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle(title)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(openAppIntent)
            .addAction(stopAction)

        if (isGeofence) {
            builder
                .setContentText("$modeLabel on until you leave")
                .setShowWhen(false)
        } else {
            val safeDeadline = if (deadline > 0L) deadline else System.currentTimeMillis()
            val endTimeText = DateFormat.getTimeFormat(this).format(Date(safeDeadline))
            builder
                .setContentText("$modeLabel on until $endTimeText")
                .setWhen(safeDeadline)
                .setShowWhen(true)
                .setUsesChronometer(true)
                .setChronometerCountDown(true)
                .addAction(
                    Notification.Action.Builder(
                        Icon.createWithResource(this, android.R.drawable.ic_input_add),
                        "+5m",
                        receiverActionIntent(SilentTimerManager.ACTION_EXTEND_5, 7114)
                    ).build()
                )
                .addAction(
                    Notification.Action.Builder(
                        Icon.createWithResource(this, android.R.drawable.ic_input_add),
                        "+10m",
                        receiverActionIntent(SilentTimerManager.ACTION_EXTEND_10, 7115)
                    ).build()
                )
        }

        return builder.build()
    }

    private fun startForegroundCompat(notification: Notification) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun stopForegroundCompat() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
    }
}
