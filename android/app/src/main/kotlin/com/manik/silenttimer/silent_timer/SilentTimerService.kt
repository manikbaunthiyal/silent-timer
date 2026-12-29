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
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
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
        private const val EXTRA_DISPATCHED = "dispatched"
        private const val FAST_CHECK_INTERVAL_MS = 15_000L
        private const val SLOW_CHECK_INTERVAL_MS = 30_000L

        private fun startForegroundServiceCompat(context: Context, intent: Intent) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun start(context: Context, deadline: Long, session: Long) {
            val intent = Intent(context, SilentTimerService::class.java).apply {
                putExtra(EXTRA_DEADLINE, deadline)
                putExtra(SilentTimerManager.EXTRA_SESSION, session)
            }
            try {
                startForegroundServiceCompat(context, intent)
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

        /** Runs background ringer/automation transitions inside an active specialUse FGS (Android 17 audio guard). */
        fun dispatchAction(context: Context, sourceIntent: Intent) {
            val appContext = context.applicationContext
            val svcIntent = Intent(appContext, SilentTimerService::class.java).apply {
                action = sourceIntent.action ?: SilentTimerManager.ACTION_TIMER_EXPIRED
                sourceIntent.extras?.let { putExtras(it) }
                putExtra(EXTRA_DISPATCHED, true)
            }
            try {
                startForegroundServiceCompat(appContext, svcIntent)
            } catch (e: Exception) {
                Log.w(TAG, "FGS dispatch unavailable for action=${svcIntent.action}; falling back directly", e)
                executeAction(appContext, svcIntent, fromService = false)
            }
        }

        internal fun executeAction(context: Context, intent: Intent, fromService: Boolean) {
            when (intent.action) {
                SilentTimerManager.ACTION_STOP_TIMER ->
                    SilentTimerManager.stop(context, fromService = fromService)
                SilentTimerManager.ACTION_EXTEND_5 ->
                    SilentTimerManager.extend(context, 5, fromService = fromService)
                SilentTimerManager.ACTION_EXTEND_10 ->
                    SilentTimerManager.extend(context, 10, fromService = fromService)
                SilentTimerManager.ACTION_WIDGET_START -> {
                    val minutes = SilentTimerManager.getWidgetPresetMinutes(context)
                    SilentTimerManager.start(context, minutes, fromService = fromService)
                }
                SilentTimerManager.ACTION_AUTOMATION_ALARM ->
                    AutomationManager.evaluateSchedulesAndReschedule(context, fromService = fromService)
                SilentTimerManager.ACTION_GEOFENCE_EVENT -> {
                    val id = intent.getStringExtra(AutomationManager.EXTRA_GEOFENCE_ID)
                    if (!id.isNullOrBlank()) {
                        val entering = intent.getBooleanExtra(LocationManager.KEY_PROXIMITY_ENTERING, false)
                        AutomationManager.handleGeofenceTransition(context, id, entering, fromService = fromService)
                    }
                }
                SilentTimerManager.ACTION_GEOFENCE_EXIT_DWELL -> {
                    val id = intent.getStringExtra(AutomationManager.EXTRA_GEOFENCE_ID)
                    if (!id.isNullOrBlank()) {
                        AutomationManager.confirmGeofenceExit(context, id, fromService = fromService)
                    }
                }
                SilentTimerManager.ACTION_SYNC_BOOT ->
                    SilentTimerManager.syncStateOnBoot(context, fromService = fromService)
                SilentTimerManager.ACTION_TIMER_EXPIRED -> {
                    val session = intent.getLongExtra(SilentTimerManager.EXTRA_SESSION, -1L)
                    if (session == -1L) {
                        Log.w(TAG, "Missing session ID in alarm broadcast")
                        return
                    }
                    SilentTimerManager.completeIfDue(context, session, vibrateOnEnd = true, fromService = fromService)
                }
            }
        }
    }

    private val handler = Handler(Looper.getMainLooper())
    private var activeDeadline: Long = 0L
    private var activeSession: Long = -1L
    private var lastNotifiedChip: String = ""
    private var lastNotifiedProgress: Int = -1
    private var loggedLiveUpdateSession: Long = -1L

    private fun refreshIntervalFor(remainingMs: Long): Long =
        if (remainingMs <= 5 * 60_000L) FAST_CHECK_INTERVAL_MS else SLOW_CHECK_INTERVAL_MS

    private val ticker = object : Runnable {
        override fun run() {
            val source = SilentTimerManager.getActiveSource(this@SilentTimerService)
            val label = SilentTimerManager.getActiveLabel(this@SilentTimerService)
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
                    AutomationManager.evaluateSchedulesAndReschedule(this@SilentTimerService, fromService = true)
                } else {
                    SilentTimerManager.completeIfDue(this@SilentTimerService, session, fromService = true)
                }
                val nextSource = SilentTimerManager.getActiveSource(this@SilentTimerService)
                if (nextSource.isEmpty()) {
                    stopForegroundCompat()
                    stopSelf()
                } else {
                    val nextDeadline = SilentTimerManager.getActiveDeadline(this@SilentTimerService)
                    val nextLabel = SilentTimerManager.getActiveLabel(this@SilentTimerService)
                    activeDeadline = nextDeadline
                    activeSession = SilentTimerManager.getActiveSession(this@SilentTimerService)
                    startForegroundCompat(buildNotification(nextDeadline, nextSource, nextLabel))
                    if (nextDeadline > 0L) {
                        val nextRem = (nextDeadline - System.currentTimeMillis()).coerceAtLeast(1000L)
                        handler.postDelayed(this, nextRem.coerceAtMost(refreshIntervalFor(nextRem)))
                    }
                }
                return
            }

            val chip = formatShortChip(remaining)
            val pct = computeProgressPct(remaining)
            if (chip != lastNotifiedChip || kotlin.math.abs(pct - lastNotifiedProgress) >= 2) {
                val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                nm.notify(NOTIFICATION_ID, buildNotification(deadline, source, label))
            }

            handler.postDelayed(this, remaining.coerceAtMost(refreshIntervalFor(remaining)))
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        ensureNotificationChannel()

        val initialSource = SilentTimerManager.getActiveSource(this)
        val initialLabel = SilentTimerManager.getActiveLabel(this)
        val initialDeadline = SilentTimerManager.getActiveDeadline(this)
        val initialSession = SilentTimerManager.getActiveSession(this)
        val fallbackDeadline = intent?.getLongExtra(EXTRA_DEADLINE, initialDeadline) ?: initialDeadline
        val fallbackSession = intent?.getLongExtra(SilentTimerManager.EXTRA_SESSION, initialSession) ?: initialSession

        val preDeadline = if (initialSource.isNotEmpty()) initialDeadline else fallbackDeadline
        // Enter foreground immediately before any AudioManager/state call so Android 8-17 contracts hold.
        startForegroundCompat(buildNotification(preDeadline, initialSource, initialLabel))

        if (intent?.getBooleanExtra(EXTRA_DISPATCHED, false) == true) {
            executeAction(this, intent, fromService = true)
        }

        val source = SilentTimerManager.getActiveSource(this)
        val label = SilentTimerManager.getActiveLabel(this)
        activeDeadline = SilentTimerManager.getActiveDeadline(this)
        activeSession = SilentTimerManager.getActiveSession(this)
        if (activeSession <= 0L) activeSession = fallbackSession

        if (source.isEmpty() || activeSession <= 0L) {
            handler.removeCallbacks(ticker)
            stopForegroundCompat()
            stopSelf()
            return START_NOT_STICKY
        }

        val activeNotification = buildNotification(activeDeadline, source, label)
        startForegroundCompat(activeNotification)
        logLiveUpdateOnce(activeNotification, activeSession)

        if (source.startsWith("geofence:") && activeDeadline <= 0L) {
            handler.removeCallbacks(ticker)
            return START_STICKY
        }

        if (activeDeadline <= 0L) {
            handler.removeCallbacks(ticker)
            stopForegroundCompat()
            stopSelf()
            return START_NOT_STICKY
        }

        val remaining = activeDeadline - System.currentTimeMillis()
        if (remaining <= 0L) {
            if (source.startsWith("schedule:")) {
                AutomationManager.evaluateSchedulesAndReschedule(this, fromService = true)
            } else {
                SilentTimerManager.completeIfDue(this, activeSession, fromService = true)
            }
            val afterSource = SilentTimerManager.getActiveSource(this)
            if (afterSource.isEmpty()) {
                handler.removeCallbacks(ticker)
                stopForegroundCompat()
                stopSelf()
                return START_NOT_STICKY
            }
            val afterDeadline = SilentTimerManager.getActiveDeadline(this)
            val afterLabel = SilentTimerManager.getActiveLabel(this)
            activeDeadline = afterDeadline
            activeSession = SilentTimerManager.getActiveSession(this)
            startForegroundCompat(buildNotification(afterDeadline, afterSource, afterLabel))
            if (afterDeadline <= 0L) {
                handler.removeCallbacks(ticker)
                return START_STICKY
            }
        }

        val finalRemaining = (activeDeadline - System.currentTimeMillis()).coerceAtLeast(1000L)
        handler.removeCallbacks(ticker)
        handler.postDelayed(ticker, finalRemaining.coerceAtMost(refreshIntervalFor(finalRemaining)))
        return START_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        super.onTaskRemoved(rootIntent)
        if (SilentTimerManager.getActiveSource(this).isNotEmpty()) {
            SilentTimerManager.syncStateOnBoot(this, fromService = true)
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

    private fun formatShortChip(remainingMs: Long): String {
        val totalSec = ((remainingMs + 999L) / 1000L).coerceAtLeast(0L)
        if (totalSec < 60L) return "${totalSec}s"
        val mins = ((remainingMs + 59_999L) / 60_000L).coerceAtLeast(1L)
        if (mins < 60L) return "${mins}m"
        val hours = mins / 60L
        val remMin = mins % 60L
        return if (remMin == 0L) "${hours}h" else "${hours}h${remMin}m"
    }

    private fun computeProgressPct(remainingMs: Long): Int {
        val totalMs = SilentTimerManager.getTotalDurationMs(this)
        if (totalMs <= 0L) return 0
        return (((totalMs - remainingMs).coerceIn(0L, totalMs) * 100L) / totalMs).toInt().coerceIn(0, 100)
    }

    private fun logLiveUpdateOnce(notification: Notification, session: Long) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.BAKLAVA || loggedLiveUpdateSession == session) {
            return
        }
        loggedLiveUpdateSession = session
        try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val canPromote = nm.canPostPromotedNotifications()
            val promotable = notification.hasPromotableCharacteristics()
            val promoted = (notification.flags and Notification.FLAG_PROMOTED_ONGOING) != 0
            Log.i(TAG, "LIVE_UPDATE: canPostPromoted=$canPromote, promotable=$promotable, flagPromoted=$promoted")
        } catch (e: Exception) {
            Log.w(TAG, "Live Update check failed", e)
        }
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
            .setCategory(Notification.CATEGORY_PROGRESS)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(openAppIntent)
            .addAction(stopAction)

        if (isGeofence) {
            lastNotifiedChip = "Quiet"
            lastNotifiedProgress = -1
            builder
                .setContentText("$modeLabel on until you leave")
                .setShowWhen(false)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.BAKLAVA) {
                builder.setShortCriticalText("Quiet")
            }
        } else {
            val now = System.currentTimeMillis()
            val safeDeadline = if (deadline > 0L) deadline else now
            val remainingMs = (safeDeadline - now).coerceAtLeast(0L)
            val endTimeText = DateFormat.getTimeFormat(this).format(Date(safeDeadline))
            val chipText = formatShortChip(remainingMs)
            val progressPct = computeProgressPct(remainingMs)
            lastNotifiedChip = chipText
            lastNotifiedProgress = progressPct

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

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.BAKLAVA) {
                builder.setShortCriticalText(chipText)
                builder.setStyle(
                    Notification.ProgressStyle()
                        .setStyledByProgress(true)
                        .addProgressSegment(Notification.ProgressStyle.Segment(100))
                        .setProgress(progressPct)
                )
            }
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.BAKLAVA) {
            builder.addExtras(Bundle().apply { putBoolean("android.requestPromotedOngoing", true) })
            // Invoke platform setRequestPromotedOngoing(true) on Android 16 QPR1+/17+ when exposed at runtime.
            try {
                builder.javaClass
                    .getMethod("setRequestPromotedOngoing", Boolean::class.javaPrimitiveType)
                    .invoke(builder, true)
            } catch (_: Exception) {}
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
