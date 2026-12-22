package com.otlbx.laqta

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/**
 * يقرأ نفس ملف packs.json اللي التطبيق بيكتبه، عشان الـContentProvider
 * يقدّم الستيكرات لواتساب من غير نسخة تانية من البيانات.
 */
object PackStore {
    private const val PREFS = "laqta_prefs"
    private const val KEY_ROOT = "root"

    fun setRoot(ctx: Context, path: String) {
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY_ROOT, path).apply()
    }

    fun root(ctx: Context): File? {
        val p = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY_ROOT, null) ?: return null
        return File(p)
    }

    fun packs(ctx: Context): JSONArray {
        val r = root(ctx) ?: return JSONArray()
        val f = File(r, "packs.json")
        if (!f.exists()) return JSONArray()
        return try {
            JSONArray(f.readText())
        } catch (e: Exception) {
            JSONArray()
        }
    }

    fun pack(ctx: Context, id: String): JSONObject? {
        val arr = packs(ctx)
        for (i in 0 until arr.length()) {
            val o = arr.getJSONObject(i)
            if (o.optString("id") == id) return o
        }
        return null
    }

    fun packDir(ctx: Context, id: String): File? {
        val r = root(ctx) ?: return null
        return File(r, id)
    }
}
