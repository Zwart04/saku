package id.zwart.saku

import android.app.Notification
import android.content.Context
import org.json.JSONObject
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.os.Handler
import android.os.Looper
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class SakuNotificationListener : NotificationListenerService() {
    private val prefs by lazy { getSharedPreferences("saku_native", MODE_PRIVATE) }

    override fun onListenerConnected() {
        super.onListenerConnected()
        connected = true
        SakuNotifBridge.start(applicationContext)
        SakuStatus.refresh(this)
    }

    override fun onListenerDisconnected() {
        connected = false
        SakuStatus.refresh(this)
        super.onListenerDisconnected()
    }

    override fun onDestroy() {
        connected = false
        SakuStatus.refresh(this)
        super.onDestroy()
    }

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
        SakuNotifBridge.emit(this, mapOf(
            "package" to pkg,
            "key" to sbn.key,
            "title" to title,
            "text" to text,
            "timestamp" to sbn.postTime,
            "isTest" to test
        ))
    }

    companion object {
        var connected = false
            private set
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
    private const val MAX_PENDING = 128
    private const val TTL_MS = 48L * 60 * 60 * 1000
    private fun inbox(context: Context) = context.getSharedPreferences("saku_inbox", Context.MODE_PRIVATE)
    private fun folder(context: Context) = context.getSharedPreferences("saku_native", Context.MODE_PRIVATE)
        .getString(MainActivity.KEY_TREE, "").orEmpty()

    // Keep unacknowledged events across engine/process restarts, never exported to SAF.
    fun emit(context: Context, event: Map<String, Any>) {
        if (event["isTest"] == true) {
            sink?.success(event)
            return
        }
        val id = "${event["timestamp"]}:${event["key"]}"
        val prefs = inbox(context)
        if (prefs.contains(id)) return
        val edit = prefs.edit()
        val keys = prefs.all.keys
        if (keys.size >= MAX_PENDING) edit.remove(keys.minOrNull())
        val data = JSONObject(event).put("folder", folder(context))
        edit.putString(id, data.toString()).apply()
        sink?.success(event + ("receipt" to id)) ?: start(context.applicationContext)
    }

    fun complete(context: Context, call: MethodCall, result: MethodChannel.Result) {
        val id = if (call.method == "ack") call.arguments as String else call.argument<String>("id")!!
        val prefs = inbox(context)
        if (prefs.contains(id)) {
            prefs.edit().remove(id).apply()
            if (call.method == "receipt") SakuStatus.receipt(context, id,
                call.argument<String>("package")!!, call.argument<Number>("amount")!!.toLong(),
                call.argument<String>("merchant")!!, call.argument<String>("category")!!,
                call.argument<Boolean>("direct")!!)
        }
        result.success(null)
    }

    fun sync(context: Context, allowed: Set<String>, replay: Boolean,
             send: (Map<String, Any>) -> Unit = { sink?.success(it) }) {
        val prefs = inbox(context)
        val edit = prefs.edit()
        val cutoff = System.currentTimeMillis() - TTL_MS
        val tree = folder(context)
        for ((id, raw) in prefs.all.toSortedMap()) {
            val data = JSONObject(raw as String)
            val pkg = data.getString("package")
            if (data.getLong("timestamp") < cutoff || ("*" !in allowed && pkg !in allowed)) {
                edit.remove(id)
                continue
            }
            val original = data.getString("folder")
            if (!replay || tree.isEmpty() || (original.isNotEmpty() && original != tree)) continue
            if (original.isEmpty()) edit.putString(id, data.put("folder", tree).toString())
            send(mapOf("receipt" to id, "package" to pkg, "key" to data.getString("key"),
                "timestamp" to data.getLong("timestamp"), "title" to data.getString("title"),
                "text" to data.getString("text")))
        }
        edit.apply()
    }

    fun listen(events: EventChannel.EventSink?) { sink = events }

    fun shortcut(action: String?): Boolean {
        val active = sink ?: return false
        active.success(when (action) {
            SakuStatus.ACTION_ADD -> mapOf("quickAdd" to true)
            SakuStatus.ACTION_REPORT -> mapOf("tab" to 1)
            SakuStatus.ACTION_REVIEW -> mapOf("tab" to 3)
            else -> return false
        })
        return true
    }

    // SAF calls run synchronously on the platform thread. Hand over to the UI
    // before it reads anything; unacknowledged writes replay with stable IDs.
    private var attached = false
    private var worker: FlutterEngine? = null
    private val handler = Handler(Looper.getMainLooper())
    private val stop = Runnable {
        worker?.destroy()
        worker = null
    }

    fun attach() {
        attached = true
        handler.removeCallbacks(stop)
        stop.run()
    }

    fun detach(context: Context) {
        attached = false
        sink = null
        start(context)
    }

    fun start(context: Context) {
        if (attached || worker != null || !SakuNotificationListener.connected ||
            folder(context).isEmpty() || inbox(context).all.isEmpty()) return
        val engine = FlutterEngine(context, null, false)
        worker = engine
        val files = SakuFiles(context)
        val messenger = engine.dartExecutor.binaryMessenger
        files.registerWidget(messenger)
        MethodChannel(messenger, MainActivity.CHANNEL_FOLDER).setMethodCallHandler(files::handle)
        val seen = mutableSetOf<String>()
        MethodChannel(messenger, MainActivity.CHANNEL_APPS).setMethodCallHandler { call, result ->
            when (call.method) {
                "ack", "receipt" -> complete(context, call, result)
                "pull" -> {
                    val allowed = context.getSharedPreferences("saku_native", Context.MODE_PRIVATE)
                        .getStringSet(MainActivity.KEY_WHITELIST, null).orEmpty()
                    val events = mutableListOf<Map<String, Any>>()
                    if (SakuNotificationListener.connected) sync(context, allowed, true) {
                        if (seen.add(it["receipt"] as String)) events.add(it)
                    }
                    if (events.isEmpty()) {
                        handler.removeCallbacks(stop)
                        stop.run()
                        return@setMethodCallHandler
                    }
                    val auto = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                        .getBoolean("flutter.auto_add", false)
                    result.success(mapOf("events" to events, "apps" to allowed.toList(), "auto" to auto))
                }
                else -> result.notImplemented()
            }
        }
        handler.postDelayed(stop, 30000)
        val bundle = FlutterInjector.instance().flutterLoader().findAppBundlePath()
        engine.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint(bundle, "processInbox"))
    }
}
