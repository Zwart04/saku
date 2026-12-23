package id.zwart.saku

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ActivityNotFoundException
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.util.AtomicFile
import java.io.ByteArrayOutputStream
import java.io.IOException
import java.security.MessageDigest
import android.net.Uri
import android.os.Build
import android.provider.DocumentsContract
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {

    private val nativePrefs by lazy { getSharedPreferences("saku_native", Context.MODE_PRIVATE) }
    private val notifications by lazy { getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager }
    private var pendingPick: MethodChannel.Result? = null
    private var pendingTest: MethodChannel.Result? = null

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQUEST_PICK_FOLDER) {
            var ok = false
            val uri = data?.data
            if (resultCode == RESULT_OK && uri != null) {
                try {
                    contentResolver.takePersistableUriPermission(
                        uri,
                        Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                    )
                    ok = ensureDefaultFiles(uri)
                    if (ok) nativePrefs.edit().putString(KEY_TREE, uri.toString()).apply()
                } catch (t: Throwable) {
                    ok = false
                }
            }
            pendingPick?.success(ok)
            pendingPick = null
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        if (Build.VERSION.SDK_INT >= 29) window.isNavigationBarContrastEnforced = false
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, "saku/wallet", io.flutter.plugin.common.StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue()).setMethodCallHandler { call, result ->
            try {
                if (call.method == "icon") {
                    val icon = packageManager.getApplicationIcon(call.arguments as String)
                    val bitmap = Bitmap.createBitmap(144, 144, Bitmap.Config.ARGB_8888)
                    icon.setBounds(0, 0, 144, 144)
                    icon.draw(Canvas(bitmap))
                    val bytes = ByteArrayOutputStream()
                    bitmap.compress(Bitmap.CompressFormat.PNG, 100, bytes)
                    result.success(bytes.toByteArray())
                } else {
                    val tree = treeUri() ?: throw IOException("Pilih folder data")
                    val key = MessageDigest.getInstance("SHA-256").digest(tree.toString().toByteArray())
                        .joinToString("") { "%02x".format(it) }
                    if (call.method == "folder") {
                        result.success(key)
                        return@setMethodCallHandler
                    }
                    if (call.argument<String>("folder") != key) throw IOException("Folder berubah")
                    val file = AtomicFile(File(noBackupFilesDir, "wallet-$key.json"))
                    when (call.method) {
                        "read" -> result.success(if (file.baseFile.exists() || File("${file.baseFile}.bak").exists())
                            file.readFully().toString(Charsets.UTF_8) else "{}")
                        "write" -> {
                            val stream = file.startWrite()
                            try {
                                stream.write(call.argument<String>("content")!!.toByteArray())
                                file.finishWrite(stream)
                            } catch (e: IOException) {
                                file.failWrite(stream)
                                throw e
                            }
                            result.success(true)
                        }
                        else -> result.notImplemented()
                    }
                }
            } catch (_: PackageManager.NameNotFoundException) {
                result.success(null)
            } catch (_: IOException) {
                result.error("wallet_io", "Dompet tidak bisa diakses", null)
            }
        }

        MethodChannel(messenger, "saku/ai").setMethodCallHandler { call, result ->
            when (call.method) {
                "modelPath" -> result.success(File(noBackupFilesDir, "qwen3-0.6b-q4_k_m.gguf").absolutePath)
                "freeBytes" -> result.success(noBackupFilesDir.usableSpace)
                else -> result.notImplemented()
            }
        }

        MethodChannel(messenger, CHANNEL_FOLDER).setMethodCallHandler { call, result ->
            when (call.method) {
                "pick" -> {
                    pendingPick = result
                    try {
                        startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT_TREE), REQUEST_PICK_FOLDER)
                    } catch (t: Throwable) {
                        pendingPick?.success(false)
                        pendingPick = null
                    }
                }
                "name" -> result.success(treeUri()?.let { DocumentsContract.getTreeDocumentId(it) })
                "ready" -> result.success(folderReady())
                "ensure" -> result.success(ensureDefaultFiles())
                "read" -> result.success(readFile(call.argument<String>("name") ?: ""))
                "write" -> result.success(
                    writeFile(
                        call.argument<String>("name") ?: "",
                        call.argument<String>("content") ?: ""
                    )
                )
                else -> result.notImplemented()
            }
        }

        MethodChannel(messenger, CHANNEL_APPS).setMethodCallHandler { call, result ->
            when (call.method) {
                "list" -> kotlin.concurrent.thread(name = "saku-apps") {
                    result.success(listInstalledApps())
                }
                "label" -> try {
                    result.success(packageManager.getApplicationInfo(call.arguments as String, 0).loadLabel(packageManager).toString())
                } catch (_: PackageManager.NameNotFoundException) {
                    result.success(null)
                }
                "notifAccess" -> result.success(notifAccessGranted())
                "openNotifSettings" -> {
                    try {
                        startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
                        result.success(true)
                    } catch (_: ActivityNotFoundException) {
                        result.success(false)
                    }
                }
                "testNotif" -> {
                    when {
                        pendingTest != null || !notifAccessGranted() -> result.success(false)
                        Build.VERSION.SDK_INT >= 33 && ContextCompat.checkSelfPermission(
                            this, android.Manifest.permission.POST_NOTIFICATIONS
                        ) != PackageManager.PERMISSION_GRANTED -> {
                            pendingTest = result
                            ActivityCompat.requestPermissions(
                                this, arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), REQUEST_TEST
                            )
                        }
                        else -> result.success(sendTestNotification())
                    }
                }
                "getWhitelist" -> result.success(getWhitelist().toList())
                "setWhitelist" -> {
                    val packages = call.argument<List<String>>("packages") ?: emptyList()
                    val allowed = packages.toSet() - packageName
                    nativePrefs.edit().putStringSet(KEY_WHITELIST, allowed).apply()
                    SakuNotifBridge.keepOnly(allowed)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(messenger, CHANNEL_WIDGET).setMethodCallHandler { call, result ->
            when (call.method) {
                "update" -> {
                    val total = call.argument<Number>("totalToday")?.toLong() ?: 0L
                    nativePrefs.edit().putLong(KEY_WIDGET_TOTAL, total)
                        .putString("widget_day", java.time.LocalDate.now().toString()).apply()
                    SakuWidgetProvider.updateAll(this)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(messenger, CHANNEL_NOTIFS).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(args: Any?, events: EventChannel.EventSink?) {
                SakuNotifBridge.keepOnly(if (notifAccessGranted()) getWhitelist() else emptySet())
                SakuNotifBridge.listen(events)
            }

            override fun onCancel(args: Any?) {
                SakuNotifBridge.listen(null)
            }
        })
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        SakuNotifBridge.listen(null)
        super.cleanUpFlutterEngine(flutterEngine)
    }

    // ---------- folder SAF ----------

    private fun treeUri(): Uri? = nativePrefs.getString(KEY_TREE, null)?.let { Uri.parse(it) }

    private fun rootDoc(tree: Uri): Uri? = try {
        DocumentsContract.buildDocumentUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree))
    } catch (t: Throwable) {
        null
    }

    private fun childFiles(root: Uri): List<Pair<String, Uri>> {
        val out = ArrayList<Pair<String, Uri>>()
        val rootId = try {
            DocumentsContract.getDocumentId(root)
        } catch (t: Throwable) {
            return out
        }
        val children = DocumentsContract.buildChildDocumentsUriUsingTree(root, rootId)
        val projection = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            DocumentsContract.Document.COLUMN_MIME_TYPE
        )
        return try {
            contentResolver.query(children, projection, null, null, null)?.use { c ->
                while (c.moveToNext()) {
                    val id = c.getString(0) ?: continue
                    val name = c.getString(1) ?: continue
                    val mime = c.getString(2)
                    if (mime != DocumentsContract.Document.MIME_TYPE_DIR) {
                        out.add(name to DocumentsContract.buildDocumentUriUsingTree(root, id))
                    }
                }
            }
            out
        } catch (t: Throwable) {
            out
        }
    }

    private fun folderReady(): Boolean {
        val tree = treeUri() ?: return false
        val root = rootDoc(tree) ?: return false
        return try {
            contentResolver.query(
                root,
                arrayOf(DocumentsContract.Document.COLUMN_DOCUMENT_ID),
                null, null, null
            )?.use { it.moveToFirst() } ?: false
        } catch (t: Throwable) {
            false
        }
    }

    private fun writeFile(name: String, content: String, tree: Uri? = treeUri()): Boolean {
        val root = tree?.let { rootDoc(it) } ?: return false
        val existing = childFiles(root).firstOrNull { it.first == name }?.second
        return try {
            val mime = if (name.endsWith(".csv")) "text/csv" else "application/json"
            val fileUri = existing
                ?: DocumentsContract.createDocument(contentResolver, root, mime, name)
                ?: return false
            contentResolver.openOutputStream(fileUri, "wt")?.use {
                it.write(content.toByteArray(Charsets.UTF_8))
                true
            } ?: false
        } catch (t: Throwable) {
            false
        }
    }

    private fun readFile(name: String): String? {
        val tree = treeUri() ?: return null
        val root = rootDoc(tree) ?: return null
        val fileUri = childFiles(root).firstOrNull { it.first == name }?.second ?: return null
        return try {
            contentResolver.openInputStream(fileUri)?.bufferedReader()?.use { it.readText() }
        } catch (t: Throwable) {
            null
        }
    }

    private fun ensureDefaultFiles(tree: Uri? = treeUri()): Boolean {
        val root = tree?.let { rootDoc(it) } ?: return false
        val files = childFiles(root)
        return listOf("expenses.json", "pending.json", "dashboard.json").all { name ->
            files.any { it.first == name } || writeFile(name, "[]", tree)
        }
    }

    // ---------- apps ----------

    private fun listInstalledApps(): List<Map<String, String>> {
        val pm = packageManager
        val apps = ArrayList<Map<String, String>>()
        val seen = hashSetOf(packageName)
        val main = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val resolved = try {
            pm.queryIntentActivities(main, 0)
        } catch (t: Throwable) {
            emptyList()
        }
        for (info in resolved) {
            val pkg = info.activityInfo?.applicationInfo?.packageName ?: continue
            if (!seen.add(pkg)) continue
            val label = try {
                info.activityInfo.applicationInfo.loadLabel(pm).toString()
            } catch (t: Throwable) {
                pkg
            }
            apps.add(mapOf("package" to pkg, "label" to label))
        }
        return apps
    }

    private fun notifAccessGranted(): Boolean =
        if (Build.VERSION.SDK_INT >= 27) {
            notifications.isNotificationListenerAccessGranted(
                ComponentName(this, SakuNotificationListener::class.java)
            )
        } else {
            NotificationManagerCompat.getEnabledListenerPackages(this).contains(packageName)
        }

    private fun getWhitelist(): Set<String> =
        nativePrefs.getStringSet(KEY_WHITELIST, null).orEmpty() - packageName

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQUEST_TEST) return
        pendingTest?.success(
            grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED && sendTestNotification()
        )
        pendingTest = null
    }

    private fun sendTestNotification(): Boolean {
        val nm = notifications
        if (!nm.areNotificationsEnabled()) return false
        val channelId = "saku_test"
        nm.createNotificationChannel(
            NotificationChannel(channelId, "Saku uji", NotificationManager.IMPORTANCE_DEFAULT)
        )
        if (nm.getNotificationChannel(channelId)?.importance == NotificationManager.IMPORTANCE_NONE) return false
        val intent = Intent(this, MainActivity::class.java)
        val pi = PendingIntent.getActivity(this, 0, intent, PendingIntent.FLAG_IMMUTABLE)
        val notif = NotificationCompat.Builder(this, channelId)
            .setSmallIcon(R.drawable.ic_saku_notification)
            .setContentTitle("Uji Saku")
            .setContentText("Pembayaran QRIS Rp25.000 di Kedai Kopi berhasil. Hanya simulasi.")
            .setContentIntent(pi)
            .setAutoCancel(true)
            .build()
        return try {
            nm.notify(TEST_ID, notif)
            true
        } catch (_: SecurityException) {
            false
        }
    }

    companion object {
        const val CHANNEL_FOLDER = "saku/folder"
        const val CHANNEL_APPS = "saku/apps"
        const val CHANNEL_WIDGET = "saku/widget"
        const val CHANNEL_NOTIFS = "saku/notifs"
        const val KEY_TREE = "tree_uri"
        const val KEY_WHITELIST = "notif_whitelist"
        const val KEY_WIDGET_TOTAL = "widget_total_today"
        const val REQUEST_PICK_FOLDER = 4243
        const val REQUEST_TEST = 4242
        const val TEST_ID = 1901
    }
}
