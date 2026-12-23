package id.zwart.saku

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import java.text.NumberFormat
import java.util.Locale

object SakuStatus {
    const val ACTION_ADD = "id.zwart.saku.local.action.ADD"
    const val ACTION_REVIEW = "id.zwart.saku.local.action.REVIEW"
    const val ACTION_REPORT = "id.zwart.saku.local.action.REPORT"
    private const val CHANNEL = "saku_status"
    private const val RECEIPT_CHANNEL = "saku_receipts"
    private const val STATUS_ID = 1902
    private const val RECEIPT_ID = 1903
    private const val KEY_ENABLED = "status_enabled"
    private const val KEY_RECEIPTS = "receipts_enabled"

    fun pinWidget(context: Context): Boolean = try {
        val manager = AppWidgetManager.getInstance(context)
        manager.isRequestPinAppWidgetSupported && manager.requestPinAppWidget(
            ComponentName(context, SakuWidgetProvider::class.java), null, null
        )
    } catch (_: IllegalStateException) {
        false // Android mengharuskan aplikasi berada di depan.
    } catch (_: SecurityException) {
        false
    }

    internal fun openApp(context: Context, add: Boolean = false): PendingIntent =
        openApp(context, if (add) ACTION_ADD else null)

    private fun openApp(context: Context, action: String?): PendingIntent {
        val intent = Intent(context, MainActivity::class.java)
            .setAction(action)
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        return PendingIntent.getActivity(context, 0, intent, PendingIntent.FLAG_IMMUTABLE)
    }

    private fun prefs(context: Context) = context.getSharedPreferences("saku_native", Context.MODE_PRIVATE)

    private fun manager(context: Context) =
        context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    private fun canPost(context: Context, nm: NotificationManager, channel: String): Boolean =
        (Build.VERSION.SDK_INT < 33 || context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED) && nm.areNotificationsEnabled() &&
            nm.getNotificationChannel(channel)?.importance != NotificationManager.IMPORTANCE_NONE

    fun receiptsEnabled(context: Context): Boolean =
        prefs(context).getBoolean(KEY_RECEIPTS, true) && canPost(context, manager(context), RECEIPT_CHANNEL)

    fun setReceiptsEnabled(context: Context, enabled: Boolean): Boolean {
        if (enabled && !canPost(context, manager(context), RECEIPT_CHANNEL)) return false
        prefs(context).edit().putBoolean(KEY_RECEIPTS, enabled).apply()
        return true
    }

    private fun sourceLabel(context: Context, pkg: String): String = try {
        val pm = context.packageManager
        pm.getApplicationLabel(pm.getApplicationInfo(pkg, 0)).toString()
            .substringBefore('\n').trim().ifBlank { pkg }
    } catch (_: PackageManager.NameNotFoundException) {
        pkg
    }

    fun receipt(
        context: Context, id: String, pkg: String, amount: Long,
        merchant: String, category: String, direct: Boolean
    ) {
        if (!receiptsEnabled(context)) return
        val nm = manager(context)
        nm.createNotificationChannel(
            NotificationChannel(RECEIPT_CHANNEL, "Transaksi", NotificationManager.IMPORTANCE_DEFAULT)
        )
        val status = if (direct) "Tercatat" else "Perlu dicek"
        val rupiah = NumberFormat.getIntegerInstance(Locale.forLanguageTag("id-ID")).format(amount)
        val source = sourceLabel(context, pkg)
        val details = if (merchant.isBlank()) category else "$category · $merchant"
        val redacted = NotificationCompat.Builder(context, RECEIPT_CHANNEL)
            .setSmallIcon(R.drawable.ic_saku_notification)
            .setContentTitle("Transaksi baru")
            .setContentText("Buka Saku untuk melihat detail")
            .build()
        val notification = NotificationCompat.Builder(context, RECEIPT_CHANNEL)
            .setSmallIcon(R.drawable.ic_saku_notification)
            .setContentTitle("$status · Rp$rupiah")
            .setContentText("$source · $details")
            .setStyle(NotificationCompat.BigTextStyle().bigText("Dari $source\n$details"))
            .setContentIntent(openApp(context, if (direct) ACTION_REPORT else ACTION_REVIEW))
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            .setPublicVersion(redacted)
            .setAutoCancel(true)
            .setOnlyAlertOnce(true)
            .build()
        try {
            nm.notify(id, RECEIPT_ID, notification)
        } catch (_: SecurityException) {
            // Izin notifikasi bisa dicabut setelah pemeriksaan.
        }
    }

    fun enabled(context: Context): Boolean =
        prefs(context).getBoolean(KEY_ENABLED, false) && canPost(context, manager(context), CHANNEL)

    fun setEnabled(context: Context, enabled: Boolean): Boolean {
        if (enabled && !post(context)) return false
        prefs(context).edit().putBoolean(KEY_ENABLED, enabled).apply()
        if (!enabled) manager(context).cancel(STATUS_ID)
        return true
    }

    fun refresh(context: Context) {
        if (!prefs(context).getBoolean(KEY_ENABLED, false) || !post(context)) {
            manager(context).cancel(STATUS_ID)
        }
    }

    private fun post(context: Context): Boolean {
        val nm = manager(context)
        nm.createNotificationChannel(NotificationChannel(CHANNEL, "Status Saku", NotificationManager.IMPORTANCE_LOW))
        if (!canPost(context, nm, CHANNEL)) return false
        val prefs = prefs(context)
        val status = when {
            prefs.getString(MainActivity.KEY_TREE, null).isNullOrBlank() -> "Pilih folder data di Saku"
            !SakuNotificationListener.connected -> "Pembaca notifikasi belum terhubung"
            prefs.getStringSet(MainActivity.KEY_WHITELIST, null).isNullOrEmpty() -> "Pilih aplikasi yang ingin dipantau"
            else -> "Pembaca notifikasi terhubung"
        }
        val notification = NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_saku_notification)
            .setContentTitle("Saku")
            .setContentText(status)
            .setContentIntent(openApp(context))
            .addAction(R.drawable.ic_saku_notification, "Catat", openApp(context, add = true))
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .build()
        return try {
            nm.notify(STATUS_ID, notification)
            true
        } catch (_: SecurityException) {
            false
        }
    }
}
