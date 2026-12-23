package com.otlbx.laqta

import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val channelName = "laqta/whatsapp"
    private val shareChannelName = "laqta/share"
    private var pending: MethodChannel.Result? = null
    private var shareChannel: MethodChannel? = null
    private var pendingShare: Map<String, String>? = null

    private val authority: String get() = "$packageName${StickerContentProvider.AUTHORITY_SUFFIX}"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        shareChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, shareChannelName)
        shareChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitial" -> {
                    val v = pendingShare
                    pendingShare = null
                    result.success(v)
                }
                else -> result.notImplemented()
            }
        }
        handleShareIntent(intent)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setRoot" -> {
                        val path = call.argument<String>("path")
                        if (path != null) PackStore.setRoot(this, path)
                        result.success(true)
                    }
                    "installed" -> result.success(installedKind())
                    "isWhitelisted" -> {
                        val id = call.argument<String>("id") ?: ""
                        result.success(isWhitelisted(id))
                    }
                    "addPack" -> {
                        val id = call.argument<String>("id") ?: ""
                        val name = call.argument<String>("name") ?: ""
                        addPack(id, name, result)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /** 0 = مش موجود، 1 = واتساب، 2 = واتساب بزنس */
    private fun installedKind(): Int {
        val pm = packageManager
        return try {
            pm.getPackageInfo("com.whatsapp", 0)
            1
        } catch (e: PackageManager.NameNotFoundException) {
            try {
                pm.getPackageInfo("com.whatsapp.w4b", 0)
                2
            } catch (e2: PackageManager.NameNotFoundException) {
                0
            }
        }
    }

    private fun addPack(id: String, name: String, result: MethodChannel.Result) {
        val kind = installedKind()
        if (kind == 0) {
            result.error("no_whatsapp", "WhatsApp is not installed", null)
            return
        }
        val pkg = if (kind == 2) "com.whatsapp.w4b" else "com.whatsapp"
        val intent = Intent("com.whatsapp.intent.action.ENABLE_STICKER_PACK")
        intent.setPackage(pkg)
        intent.putExtra("sticker_pack_id", id)
        intent.putExtra("sticker_pack_authority", authority)
        intent.putExtra("sticker_pack_name", name)
        pending = result
        try {
            startActivityForResult(intent, ADD_PACK)
        } catch (e: Exception) {
            pending = null
            result.error("no_whatsapp", "WhatsApp did not accept the intent", null)
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleShareIntent(intent)
    }

    /// مشاركة واردة من تطبيق تاني: نص فيه رابط، ملف فيديو، أو حزمة لقطة (ملف .laqta).
    private fun handleShareIntent(intent: Intent?) {
        if (intent == null) return
        // فتح ملف .laqta من مدير ملفات أو من شير شيت (ACTION_VIEW).
        if (intent.action == Intent.ACTION_VIEW) {
            val uri: android.net.Uri? = intent.data
            if (uri != null) {
                val path = copyToCache(uri, "pack")
                if (path != null) {
                    emitShare(mapOf("type" to "pack", "path" to path))
                }
            }
            return
        }
        if (intent.action != Intent.ACTION_SEND) return
        val type = intent.type ?: ""
        // حزمة لقطة: نوعنا المخصص، أو zip/أي ملف اسمه .laqta.
        val streamUri: android.net.Uri? = intent.getParcelableExtra(Intent.EXTRA_STREAM)
        val looksLikePack = type == PACK_MIME || (streamUri != null && isPackUri(streamUri))
        if (looksLikePack && streamUri != null) {
            val path = copyToCache(streamUri, "pack")
            if (path != null) {
                emitShare(mapOf("type" to "pack", "path" to path))
                return
            }
        }
        val data: Map<String, String> = if (type.startsWith("video/")) {
            val uri: android.net.Uri? = intent.getParcelableExtra(Intent.EXTRA_STREAM)
            val path = uri?.let { copyToCache(it) } ?: ""
            mapOf("type" to "video", "path" to path)
        } else {
            mapOf("type" to "text", "text" to (intent.getStringExtra(Intent.EXTRA_TEXT) ?: ""))
        }
        emitShare(data)
    }

    private fun emitShare(data: Map<String, String>) {
        val ch = shareChannel
        if (ch == null) pendingShare = data else ch.invokeMethod("shared", data)
    }

    /** الملف ده حزمة لقطة؟ بالاسم (.laqta) أو بالنوع المخصص. */
    private fun isPackUri(uri: android.net.Uri): Boolean {
        val name = queryDisplayName(uri) ?: uri.lastPathSegment ?: ""
        return name.endsWith(PACK_EXT, ignoreCase = true) ||
            contentResolver.getType(uri) == PACK_MIME
    }

    private fun queryDisplayName(uri: android.net.Uri): String? = try {
        contentResolver.query(uri, null, null, null, null)?.use { c ->
            val idx = c.getColumnIndex(android.provider.OpenableColumns.DISPLAY_NAME)
            if (idx >= 0 && c.moveToFirst()) c.getString(idx) else null
        }
    } catch (e: Exception) {
        null
    }

    private fun copyToCache(uri: android.net.Uri, kind: String = "video"): String? {
        return try {
            val ext = if (kind == "pack") PACK_EXT else ".mp4"
            val name = "shared_${System.currentTimeMillis()}$ext"
            val out = java.io.File(cacheDir, name)
            contentResolver.openInputStream(uri)?.use { input ->
                out.outputStream().use { output -> input.copyTo(output) }
            }
            out.absolutePath
        } catch (e: Exception) {
            null
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == ADD_PACK) {
            val r = pending
            pending = null
            r?.success(resultCode == RESULT_OK)
        }
    }

    private fun isWhitelisted(id: String): Boolean {
        val kind = installedKind()
        if (kind == 0) return false
        val auth = if (kind == 2) "com.whatsapp.w4b.provider.sticker_whitelist_check"
        else "com.whatsapp.provider.sticker_whitelist_check"
        val uri = Uri.parse("content://$auth/is_whitelisted")
            .buildUpon()
            .appendQueryParameter("authority", authority)
            .appendQueryParameter("identifier", id)
            .build()
        return try {
            contentResolver.query(uri, null, null, null, null)?.use { c ->
                if (!c.moveToFirst()) return false
                val idx = c.getColumnIndex("result")
                if (idx < 0) false else c.getInt(idx) == 1
            } ?: false
        } catch (e: Exception) {
            false
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // أي حزمة بتتعدّل لازم الـprovider يقرأ من نفس المسار بعد أي إعادة تشغيل.
    }

    companion object {
        private const val ADD_PACK = 200
        private const val PACK_MIME = "application/x-laqta-pack"
        private const val PACK_EXT = ".laqta"
    }
}
