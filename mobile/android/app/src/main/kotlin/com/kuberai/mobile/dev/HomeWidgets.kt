package com.kuberai.mobile.dev

import android.app.AlarmManager
import android.app.PendingIntent
import android.app.job.JobInfo
import android.app.job.JobScheduler
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.BitmapFactory
import android.os.Bundle
import android.widget.RemoteViews
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

class DailyWidget : KuberWidget()
class AnalyticsWidget : KuberWidget()
class LoansWidget : KuberWidget()
class EntryWidget : KuberWidget()

abstract class KuberWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        HomeWidgets.schedule(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context, manager: AppWidgetManager, id: Int, options: Bundle
    ) = HomeWidgets.schedule(context)

    override fun onDisabled(context: Context) {
        if (!HomeWidgets.enabled(context)) HomeWidgets.stop(context)
    }
}

class WidgetReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = HomeWidgets.schedule(context)
}

class WidgetJob : LedgerJob("widgetJob") {
    override fun enabled() = HomeWidgets.enabled(this)
    override fun generation() = HomeWidgets.generation
    override fun targets() = HomeWidgets.targets(this)
    override fun applySnapshot(data: Any?) = HomeWidgets.publish(this, data as Map<*, *>)
}

object HomeWidgets {
    private const val ID = 7202
    private const val PREFIX = "com.kuberai.mobile.dev.widget."
    private const val FLAGS = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
    private val providers = mapOf(
        DailyWidget::class.java to "today",
        AnalyticsWidget::class.java to "analytics",
        LoansWidget::class.java to "loans",
        EntryWidget::class.java to "entry"
    )

    // All requests are ordered on the main looper. A late job must never
    // replace a newer snapshot after a save or a backup restore.
    var generation = 0L
        private set

    private fun ids(context: Context, provider: Class<*>) =
        AppWidgetManager.getInstance(context).getAppWidgetIds(ComponentName(context, provider))

    fun enabled(context: Context) = providers.keys.any { ids(context, it).isNotEmpty() }

    fun targets(context: Context): List<Map<String, Any>> {
        val manager = AppWidgetManager.getInstance(context)
        val landscape = context.resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE
        val width = if (landscape) AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH
            else AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH
        val height = if (landscape) AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT
            else AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT
        return providers.flatMap { (provider, kind) ->
            ids(context, provider).map { id ->
                val options = manager.getAppWidgetOptions(id)
                mapOf("id" to id, "kind" to kind, "width" to options.getInt(width),
                    "height" to options.getInt(height), "density" to context.resources.displayMetrics.density)
            }
        }
    }

    fun begin(context: Context): Map<String, Any>? {
        val installed = targets(context)
        if (installed.none { it["kind"] != "entry" }) return null
        return mapOf("generation" to ++generation, "targets" to installed)
    }

    private fun alarm(context: Context) = PendingIntent.getBroadcast(
        context, ID, Intent(context, WidgetReceiver::class.java), FLAGS
    )

    fun stop(context: Context) {
        generation++
        context.getSystemService(AlarmManager::class.java).cancel(alarm(context))
        context.getSystemService(JobScheduler::class.java).cancel(ID)
    }

    fun schedule(context: Context) {
        if (!enabled(context)) return
        generation++
        val job = JobInfo.Builder(ID, ComponentName(context, WidgetJob::class.java))
            .setOverrideDeadline(0).build()
        context.getSystemService(JobScheduler::class.java).schedule(job)
    }

    fun publish(context: Context, data: Map<*, *>) {
        val now = Calendar.getInstance()
        if (data["date"] != date(now)) {
            schedule(context)
            return
        }
        generation++
        val manager = AppWidgetManager.getInstance(context)
        for (card in data["cards"] as List<Map<*, *>>) {
            val id = card["id"] as Int
            val provider = manager.getAppWidgetInfo(id)?.provider ?: continue
            val kind = providers.entries.firstOrNull { it.key.name == provider.className }?.value ?: continue
            val bytes = card["image"] as ByteArray
            val bitmap = BitmapFactory.decodeByteArray(bytes, 0, bytes.size) ?: continue
            val layout = if (kind == "entry") R.layout.widget_entry else R.layout.widget_card
            val views = RemoteViews(context.packageName, layout)
            views.setImageViewBitmap(R.id.widget_card, bitmap)
            if (kind == "entry") {
                (card["expenseLabel"] as? String)?.let { views.setContentDescription(R.id.add_expense, it) }
                (card["billLabel"] as? String)?.let { views.setContentDescription(R.id.add_bill, it) }
                views.setOnClickPendingIntent(R.id.add_bill, link(context, "bill"))
                views.setOnClickPendingIntent(R.id.add_expense, link(context, "expense"))
            } else {
                views.setContentDescription(R.id.widget_card, card["description"] as String)
                views.setOnClickPendingIntent(R.id.widget_card, link(context, kind))
            }
            manager.updateAppWidget(id, views)
        }
        now.add(Calendar.DAY_OF_MONTH, 1)
        now.set(Calendar.HOUR_OF_DAY, 0)
        now.set(Calendar.MINUTE, 0)
        now.set(Calendar.SECOND, 0)
        now.set(Calendar.MILLISECOND, 0)
        context.getSystemService(AlarmManager::class.java)
            .set(AlarmManager.RTC, now.timeInMillis, alarm(context))
    }

    private fun date(now: Calendar) =
        SimpleDateFormat("dd-MM-yyyy", Locale.ROOT).format(now.time)

    fun action(intent: Intent): String? {
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return null
        val value = intent.action ?: return null
        if (!value.startsWith(PREFIX)) return null
        return value.removePrefix(PREFIX).takeIf {
            it in setOf("today", "analytics", "loans", "bill", "expense")
        }
    }

    private fun link(context: Context, action: String): PendingIntent {
        val intent = Intent(context, MainActivity::class.java)
            .setAction(PREFIX + action)
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        return PendingIntent.getActivity(context, 0, intent, FLAGS)
    }
}
