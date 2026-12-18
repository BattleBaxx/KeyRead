package com.battlebaxx.keyread

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews

class KeyReadWotdWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (appWidgetId in appWidgetIds) {
            updateAppWidget(context, appWidgetManager, appWidgetId)
        }
    }

    companion object {
        private const val PREFS_NAME = "keyread_widget_prefs"
        private const val KEY_WORD = "widget_word"
        private const val KEY_CHUNKS = "widget_chunks"
        private const val KEY_MEANING = "widget_meaning"
        private const val KEY_STREAK = "widget_streak"
        const val EXTRA_WORD = "extra_word"

        fun saveAndRefresh(
            context: Context,
            word: String,
            chunks: String,
            meaning: String,
            streak: Int,
        ) {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY_WORD, word)
                .putString(KEY_CHUNKS, chunks)
                .putString(KEY_MEANING, meaning)
                .putInt(KEY_STREAK, streak)
                .apply()

            val appWidgetManager = AppWidgetManager.getInstance(context)
            val componentName = ComponentName(context, KeyReadWotdWidgetProvider::class.java)
            val appWidgetIds = appWidgetManager.getAppWidgetIds(componentName)
            for (appWidgetId in appWidgetIds) {
                updateAppWidget(context, appWidgetManager, appWidgetId)
            }
        }

        private fun updateAppWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val word = prefs.getString(KEY_WORD, "") ?: ""
            val chunks = prefs.getString(KEY_CHUNKS, "") ?: ""
            val meaning = prefs.getString(KEY_MEANING, "") ?: ""
            val streak = prefs.getInt(KEY_STREAK, 0)

            val views = RemoteViews(context.packageName, R.layout.keyread_wotd_widget)
            views.setTextViewText(R.id.widget_word, word.ifBlank { "KeyRead" })
            views.setTextViewText(
                R.id.widget_chunks,
                chunks.ifBlank { "Tap to open dictionary" },
            )
            views.setTextViewText(R.id.widget_meaning, meaning)
            views.setViewVisibility(
                R.id.widget_meaning,
                if (meaning.isBlank()) View.GONE else View.VISIBLE,
            )

            if (streak > 0) {
                views.setTextViewText(R.id.widget_streak, "\uD83D\uDD25 $streak")
                views.setViewVisibility(R.id.widget_streak, View.VISIBLE)
            } else {
                views.setViewVisibility(R.id.widget_streak, View.GONE)
            }

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
                if (word.isNotBlank()) {
                    putExtra(EXTRA_WORD, word)
                }
            }
            val pendingIntent = PendingIntent.getActivity(
                context,
                appWidgetId,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
