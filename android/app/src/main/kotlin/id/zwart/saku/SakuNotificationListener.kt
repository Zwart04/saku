package id.zwart.saku

import android.app.Notification
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import io.flutter.plugin.common.EventChannel

class SakuNotificationListener : NotificationListenerService() {
    private val prefs by lazy { getSharedPreferences("saku_native", MODE_PRIVATE) }

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        val pkg = sbn.packageName
        val test = pkg == packageName && sbn.id == MainActivity.TEST_ID
        val allowed = prefs.getStringSet(MainActivity.KEY_WHITELIST, null).orEmpty()
        if (!test && (pkg == packageName || ("*" !in allowed && pkg !in allowed))) return
        val notification = sbn.notification ?: return
        if (notification.flags and Notification.FLAG_GROUP_SUMMARY != 0) return
        val extras = notification.extras ?: return
        fun field(key: String) = extras.getCharSequence(key)?.toString().orEmpty().trim()
        val title = field(Notification.EXTRA_TITLE)
        val short = field(Notification.EXTRA_TEXT)
        val big = field(Notification.EXTRA_BIG_TEXT).ifEmpty {
            extras.getCharSequenceArray(Notification.EXTRA_TEXT_LINES)?.lastOrNull()?.toString().orEmpty()
        }
        if (title.length > 256 || short.length > 2048 || big.length > 2048) return
        val sub = field(Notification.EXTRA_SUB_TEXT)
        if (sensitive.containsMatchIn(title) || sensitive.containsMatchIn(short) ||
            sensitive.containsMatchIn(big) || sensitive.containsMatchIn(sub)) return
        val text = when {
            big.contains(short) -> big
            short.contains(big) -> short
            else -> "$short $big"
        }
        if (!currency.containsMatchIn(title) && !currency.containsMatchIn(text)) return
        SakuNotifBridge.emit(mapOf(
            "package" to pkg,
            "key" to sbn.key,
            "title" to title,
            "text" to text,
            "timestamp" to sbn.postTime,
            "isTest" to test
        ))
    }

    companion object {
        private val currency = Regex("""\b(?:rp\.?|idr)[\s\p{Zs}:\-]*\d""", RegexOption.IGNORE_CASE)
        private val sensitive = Regex(
            """\b(?:otp|pin|cvv|cvc|password|passcode|one[ -]?time|verification code|security code|kode (?:akses|rahasia|verifikasi|keamanan|autentikasi)|jangan (?:pernah )?(?:bagikan|berikan))(?!\p{L})""",
            RegexOption.IGNORE_CASE
        )
    }
}

// Android 8+ memanggil listener dan EventChannel di thread utama.
object SakuNotifBridge {
    private var sink: EventChannel.EventSink? = null
    private val buffer = ArrayDeque<Map<String, Any>>()
    private const val MAX_BUFFER = 40

    fun emit(event: Map<String, Any>) {
        val active = sink
        if (active != null) {
            active.success(event)
        } else if (event["isTest"] != true) {
            if (buffer.size >= MAX_BUFFER) buffer.removeFirst()
            buffer.addLast(event)
        }
    }

    fun keepOnly(allowed: Set<String>) {
        if ("*" !in allowed) buffer.removeAll { it["package"] as String !in allowed }
    }

    fun listen(events: EventChannel.EventSink?) {
        sink = events
        if (events == null) return
        while (buffer.isNotEmpty()) events.success(buffer.removeFirst())
    }
}
