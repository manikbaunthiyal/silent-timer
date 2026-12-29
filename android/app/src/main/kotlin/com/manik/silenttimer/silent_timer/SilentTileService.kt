package com.manik.silenttimer.silent_timer

import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Typeface
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import android.util.Log
import java.util.Locale

class SilentTileService : TileService() {

    companion object {
        private const val TAG = "SilentTimer"
        private const val REQUEST_CODE = 7106
        private const val CHOOSE_DURATION = "com.manik.silenttimer.CHOOSE_DURATION"
        private const val REFRESH_INTERVAL_MS = 1000L
        private const val ICON_SIZE = 256

        fun requestRefresh(context: Context) {
            try {
                requestListeningState(
                    context.applicationContext,
                    ComponentName(context.applicationContext, SilentTileService::class.java)
                )
            } catch (e: Exception) {
                Log.w(TAG, "Unable to refresh QS tile state", e)
            }
        }
    }

    private val handler = Handler(Looper.getMainLooper())
    private var isListening = false

    private val refreshTask = object : Runnable {
        override fun run() {
            updateTileDisplay()
            if (isListening && SilentTimerManager.getRemainingTime(this@SilentTileService) > 0L) {
                handler.postDelayed(this, REFRESH_INTERVAL_MS)
            }
        }
    }

    override fun onStartListening() {
        super.onStartListening()
        isListening = true
        handler.removeCallbacks(refreshTask)
        handler.post(refreshTask)
    }

    override fun onStopListening() {
        isListening = false
        handler.removeCallbacks(refreshTask)
        super.onStopListening()
    }

    private fun formatTime(milliseconds: Long): String {
        val totalSeconds = ((milliseconds + 999L) / 1000L).coerceAtLeast(0L)
        val hours = totalSeconds / 3600L
        val minutes = (totalSeconds % 3600L) / 60L
        val seconds = totalSeconds % 60L
        return if (hours > 0L) {
            String.format(Locale.US, "%d:%02d", hours, minutes)
        } else {
            String.format(Locale.US, "%d:%02d", totalSeconds / 60L, seconds)
        }
    }

    private fun createDigitIcon(text: String): Icon {
        val bitmap = Bitmap.createBitmap(ICON_SIZE, ICON_SIZE, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        canvas.drawColor(Color.TRANSPARENT)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.WHITE
            textAlign = Paint.Align.CENTER
            typeface = Typeface.create("sans-serif-condensed", Typeface.BOLD)
            textSize = when {
                text.length >= 5 -> 88f
                text.length == 4 -> 105f
                else -> 125f
            }
        }
        while (paint.measureText(text) > ICON_SIZE * 0.94f) paint.textSize -= 4f
        val y = ICON_SIZE / 2f - (paint.ascent() + paint.descent()) / 2f
        canvas.drawText(text, ICON_SIZE / 2f, y, paint)
        return Icon.createWithBitmap(bitmap)
    }

    private fun updateTileDisplay() {
        val tile = qsTile ?: return
        val remainingMs = SilentTimerManager.getRemainingTime(this)
        val source = SilentTimerManager.getActiveSource(this)
        val label = SilentTimerManager.getActiveLabel(this)
        val reason = AutomationManager.getActiveAutomationReason(this)
        if (remainingMs > 0L) {
            val minsLeft = ((remainingMs + 59_999L) / 60_000L).coerceAtLeast(1L)
            tile.icon = createDigitIcon(formatTime(remainingMs))
            tile.label = "Silent Timer"
            tile.state = Tile.STATE_ACTIVE
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                tile.subtitle = if (source.startsWith("schedule:") && label.isNotEmpty()) {
                    "$label · ${minsLeft}m left"
                } else {
                    "${minsLeft}m left"
                }
            }
        } else if (source.startsWith("geofence:")) {
            val placeName = label.ifBlank { "Location Mute" }
            tile.icon = createDigitIcon("LOC")
            tile.label = placeName
            tile.state = Tile.STATE_ACTIVE
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) tile.subtitle = placeName
        } else if (reason != null) {
            tile.icon = createDigitIcon("AUTO")
            tile.label = "Silent Timer"
            tile.state = Tile.STATE_ACTIVE
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) tile.subtitle = reason
        } else {
            tile.icon = createDigitIcon("ST")
            tile.label = "Silent Timer"
            tile.state = Tile.STATE_INACTIVE
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) tile.subtitle = "Off"
        }
        tile.updateTile()
    }

    override fun onClick() {
        super.onClick()

        // While a timer or automation rule is running, tapping the tile stops it and restores sound.
        if (SilentTimerManager.getRemainingTime(this) > 0L ||
            SilentTimerManager.getActiveSource(this).isNotEmpty()
        ) {
            SilentTimerManager.stop(this)
            updateTileDisplay()
            return
        }

        val intent = Intent(this, MainActivity::class.java).apply {
            action = CHOOSE_DURATION
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        val pendingIntent = PendingIntent.getActivity(
            this,
            REQUEST_CODE,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                startActivityAndCollapse(pendingIntent)
            } else {
                @Suppress("DEPRECATION")
                startActivityAndCollapse(intent)
            }
        } catch (e: Exception) {
            Log.w(TAG, "Tile launch fallback via startActivity", e)
            try {
                startActivity(intent)
            } catch (inner: Exception) {
                Log.e(TAG, "Unable to open MainActivity from QS tile", inner)
            }
        }
    }
}
