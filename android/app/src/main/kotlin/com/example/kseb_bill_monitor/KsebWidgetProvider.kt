package com.example.kseb_bill_monitor

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin

class KsebWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (appWidgetId in appWidgetIds) {
            // Get the data from the plugin
            val widgetData = HomeWidgetPlugin.getData(context)
            val views = RemoteViews(context.packageName, R.layout.kseb_widget_layout).apply {
                val billAmountAny = widgetData.getAll()["bill_rs"]
                val billAmount: Double = when (billAmountAny) {
                    is String -> billAmountAny.toDoubleOrNull() ?: 0.0
                    is Long -> Double.fromBits(billAmountAny) // Correctly convert from Long bits
                    is Double -> billAmountAny
                    is Float -> billAmountAny.toDouble()
                    else -> 0.0
                }
                val loadStatus = widgetData.getString("load", "IDLE")
                val lastUpdated = widgetData.getString("last_updated", "Never")

                // Set Text
                setTextViewText(R.id.widget_bill_amount, String.format("₹%.2f", billAmount))
                setTextViewText(R.id.widget_load_status, "$loadStatus")
                setTextViewText(R.id.widget_last_updated, "Last updated: $lastUpdated")

                // Set background color based on load
                val backgroundColor = when (loadStatus) {
                    "HIGH" -> R.drawable.widget_background_high
                    "MEDIUM" -> R.drawable.widget_background_medium
                    else -> R.drawable.widget_background_default
                }
                setInt(R.id.widget_root, "setBackgroundResource", backgroundColor)
            }

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
