package com.manik.silenttimer.silent_timer

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews

class SilentWidgetProvider : AppWidgetProvider() {

    companion object {
        private const val WIDGET_OPEN_REQ = 7301
        private const val WIDGET_START_REQ = 7302
        private const val WIDGET_STOP_REQ = 7303

        fun requestRefresh(context: Context) {
            val appContext = context.applicationContext
            val manager = AppWidgetManager.getInstance(appContext)
            val ids = manager.getAppWidgetIds(
                ComponentName(appContext, SilentWidgetProvider::class.java)
            )
            if (ids.isNotEmpty()) {
                updateAllWidgets(appContext, manager, ids)
            }
        }

        private fun shortLabel(minutes: Int): String =
            if (minutes < 60) "${minutes}m"
            else if (minutes % 60 == 0) "${minutes / 60}h"
            else "${minutes}m"

        private fun updateAllWidgets(
            context: Context,
            manager: AppWidgetManager,
            appWidgetIds: IntArray,
        ) {
            val remainingMs = SilentTimerManager.getRemainingTime(context)
            val source = SilentTimerManager.getActiveSource(context)
            val label = SilentTimerManager.getActiveLabel(context)
            val reason = AutomationManager.getActiveAutomationReason(context)
            val targetMode = SilentTimerManager.getTargetMode(context)
            val quickMin = SilentTimerManager.getWidgetPresetMinutes(context)

            val openIntent = PendingIntent.getActivity(
                context,
                WIDGET_OPEN_REQ,
                Intent(context, MainActivity::class.java).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                },
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val startIntent = PendingIntent.getBroadcast(
                context,
                WIDGET_START_REQ,
                Intent(context, RestoreSoundReceiver::class.java).apply {
                    action = SilentTimerManager.ACTION_WIDGET_START
                },
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val stopIntent = PendingIntent.getBroadcast(
                context,
                WIDGET_STOP_REQ,
                Intent(context, RestoreSoundReceiver::class.java).apply {
                    action = SilentTimerManager.ACTION_STOP_TIMER
                },
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            for (appWidgetId in appWidgetIds) {
                val views = RemoteViews(context.packageName, R.layout.silent_widget)
                views.setOnClickPendingIntent(R.id.widget_info_area, openIntent)

                if (remainingMs > 0L) {
                    views.setTextViewText(
                        R.id.widget_title,
                        if (source.startsWith("schedule:") && label.isNotEmpty()) label else "Silent Timer"
                    )
                    views.setViewVisibility(R.id.widget_subtitle, View.GONE)
                    views.setViewVisibility(R.id.widget_chronometer, View.VISIBLE)
                    views.setChronometer(
                        R.id.widget_chronometer,
                        SystemClock.elapsedRealtime() + remainingMs,
                        null,
                        true
                    )
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                        views.setChronometerCountDown(R.id.widget_chronometer, true)
                    }
                    views.setTextViewText(R.id.widget_action_btn, "Stop")
                    views.setInt(R.id.widget_action_btn, "setBackgroundResource", R.drawable.widget_btn_stop)
                    views.setTextColor(R.id.widget_action_btn, 0xFFFF453A.toInt())
                    views.setOnClickPendingIntent(R.id.widget_action_btn, stopIntent)
                } else if (source.startsWith("geofence:")) {
                    views.setTextViewText(R.id.widget_title, label.ifBlank { "Location Mute" })
                    views.setViewVisibility(R.id.widget_chronometer, View.GONE)
                    views.setViewVisibility(R.id.widget_subtitle, View.VISIBLE)
                    views.setTextViewText(R.id.widget_subtitle, "Location rule active")
                    views.setTextViewText(R.id.widget_action_btn, "Stop")
                    views.setInt(R.id.widget_action_btn, "setBackgroundResource", R.drawable.widget_btn_stop)
                    views.setTextColor(R.id.widget_action_btn, 0xFFFF453A.toInt())
                    views.setOnClickPendingIntent(R.id.widget_action_btn, stopIntent)
                } else {
                    views.setTextViewText(R.id.widget_title, "Silent Timer")
                    views.setViewVisibility(R.id.widget_chronometer, View.GONE)
                    views.setViewVisibility(R.id.widget_subtitle, View.VISIBLE)
                    views.setTextViewText(
                        R.id.widget_subtitle,
                        if (reason != null) "Rule: $reason"
                        else if (targetMode == "silent") "Ready · Silent"
                        else "Ready · Vibration"
                    )
                    views.setTextViewText(R.id.widget_action_btn, shortLabel(quickMin))
                    views.setInt(R.id.widget_action_btn, "setBackgroundResource", R.drawable.widget_btn_primary)
                    views.setTextColor(R.id.widget_action_btn, 0xFFFFFFFF.toInt())
                    views.setOnClickPendingIntent(R.id.widget_action_btn, startIntent)
                }

                manager.updateAppWidget(appWidgetId, views)
            }
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        updateAllWidgets(context, appWidgetManager, appWidgetIds)
    }
}
