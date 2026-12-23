package id.zwart.saku

import android.content.Context
import android.net.Uri
import android.provider.DocumentsContract
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import id.zwart.saku.MainActivity.Companion.KEY_TREE
import id.zwart.saku.MainActivity.Companion.KEY_WIDGET_TOTAL

class SakuFiles(private val context: Context) {
    private val nativePrefs = context.getSharedPreferences("saku_native", Context.MODE_PRIVATE)
    private val contentResolver get() = context.contentResolver

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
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

    fun registerWidget(messenger: BinaryMessenger) {
        MethodChannel(messenger, MainActivity.CHANNEL_WIDGET).setMethodCallHandler { call, result ->
            when (call.method) {
                "update" -> {
                    val total = call.argument<Number>("totalToday")?.toLong() ?: 0L
                    nativePrefs.edit().putLong(KEY_WIDGET_TOTAL, total)
                        .putString("widget_day", java.time.LocalDate.now().toString()).apply()
                    SakuWidgetProvider.updateAll(context)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    fun treeUri(): Uri? = nativePrefs.getString(KEY_TREE, null)?.let { Uri.parse(it) }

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

    fun ensureDefaultFiles(tree: Uri? = treeUri()): Boolean {
        val root = tree?.let { rootDoc(it) } ?: return false
        val files = childFiles(root)
        return listOf("expenses.json", "pending.json", "dashboard.json").all { name ->
            files.any { it.first == name } || writeFile(name, "[]", tree)
        }
    }
}
