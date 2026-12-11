package com.broski105.snapreminder

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/** Home screen widget: quote of the day, urgent count and next memo. */
class MemoWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { id ->
            val views = RemoteViews(context.packageName, R.layout.memo_widget).apply {
                setTextViewText(R.id.widget_quote, widgetData.getString("quote", "") ?: "")
                val urgent = widgetData.getInt("urgent", 0)
                setTextViewText(R.id.widget_urgent, urgent.toString())
                setTextViewText(R.id.widget_next, widgetData.getString("next", "") ?: "")
                val open = HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java)
                setOnClickPendingIntent(R.id.widget_root, open)
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
