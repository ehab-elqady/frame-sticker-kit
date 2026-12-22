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
    private var pending: MethodChannel.Result? = null

    private val authority: String get() = "$packageName${StickerContentProvider.AUTHORITY_SUFFIX}"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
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
    }
}
