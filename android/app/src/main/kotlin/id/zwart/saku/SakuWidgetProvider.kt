package id.zwart.saku

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.widget.RemoteViews

/**
 * Widget "Saku hari ini": total pengeluaran hari ini + tombol catat.
 */
class SakuWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        val prefs = context.getSharedPreferences("saku_native", Context.MODE_PRIVATE)
        val total = if (prefs.getString("widget_day", null) == java.time.LocalDate.now().toString())
            prefs.getLong(MainActivity.KEY_WIDGET_TOTAL, -1L) else -1L
        appWidgetManager.updateAppWidget(appWidgetIds, buildViews(context, total))
    }

    companion object {
        private fun buildViews(context: Context, total: Long): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.saku_widget)
            views.setTextViewText(
                R.id.widget_total,
                if (total < 0) "Buka Saku" else "Rp${format(total)}"
            )
            views.setOnClickPendingIntent(R.id.widget_root, SakuStatus.openApp(context))
            views.setOnClickPendingIntent(R.id.widget_add, SakuStatus.openApp(context, add = true))
            return views
        }

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, SakuWidgetProvider::class.java))
            if (ids.isNotEmpty()) SakuWidgetProvider().onUpdate(context, manager, ids)
        }

        private fun format(n: Long): String {
            val s = n.toString()
            val sb = StringBuilder()
            for (i in s.indices) {
                sb.append(s[i])
                val remain = s.length - 1 - i
                if (remain > 0 && remain % 3 == 0) sb.append('.')
            }
            return sb.toString()
        }
    }
}
