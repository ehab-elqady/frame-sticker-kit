package com.otlbx.laqta

import android.content.ContentProvider
import android.content.ContentValues
import android.content.UriMatcher
import android.content.res.AssetFileDescriptor
import android.database.Cursor
import android.database.MatrixCursor
import android.net.Uri
import android.os.ParcelFileDescriptor
import org.json.JSONObject
import java.io.File

/**
 * عقد واتساب لأندرويد: metadata / metadata/<id> / stickers/<id> / stickers_asset/<id>/<file>.
 * أسماء الأعمدة من مستندات واتساب الرسمية.
 */
class StickerContentProvider : ContentProvider() {

    companion object {
        const val AUTHORITY_SUFFIX = ".stickercontentprovider"

        private const val PACK_ID = "sticker_pack_identifier"
        private const val PACK_NAME = "sticker_pack_name"
        private const val PACK_PUBLISHER = "sticker_pack_publisher"
        private const val PACK_ICON = "sticker_pack_icon"
        private const val PACK_IMAGE_DATA_VERSION = "image_data_version"
        private const val PACK_ANIMATED = "animated_sticker_pack"

        private const val STICKER_FILE_NAME = "sticker_file_name"
        private const val STICKER_EMOJI = "sticker_emoji"
        private const val STICKER_SOUND_FILE_NAME = "sticker_sound_file_name"

        private const val METADATA = 1
        private const val METADATA_SINGLE = 2
        private const val STICKERS = 3
        private const val STICKERS_ASSET = 4
    }

    private lateinit var matcher: UriMatcher
    private lateinit var authority: String

    override fun onCreate(): Boolean {
        authority = (context!!.packageName) + AUTHORITY_SUFFIX
        matcher = UriMatcher(UriMatcher.NO_MATCH)
        matcher.addURI(authority, "metadata", METADATA)
        matcher.addURI(authority, "metadata/*", METADATA_SINGLE)
        matcher.addURI(authority, "stickers/*", STICKERS)
        matcher.addURI(authority, "stickers_asset/*/*", STICKERS_ASSET)
        return true
    }

    override fun query(
        uri: Uri,
        projection: Array<out String>?,
        selection: String?,
        selectionArgs: Array<out String>?,
        sortOrder: String?
    ): Cursor? {
        val ctx = context ?: return null
        return when (matcher.match(uri)) {
            METADATA -> {
                val cols = arrayOf(PACK_ID, PACK_NAME, PACK_PUBLISHER, PACK_ICON, PACK_IMAGE_DATA_VERSION, PACK_ANIMATED)
                val c = MatrixCursor(cols)
                val arr = PackStore.packs(ctx)
                for (i in 0 until arr.length()) {
                    c.addRow(row(arr.getJSONObject(i)))
                }
                c
            }
            METADATA_SINGLE -> {
                val cols = arrayOf(PACK_ID, PACK_NAME, PACK_PUBLISHER, PACK_ICON, PACK_IMAGE_DATA_VERSION, PACK_ANIMATED)
                val c = MatrixCursor(cols)
                val p = PackStore.pack(ctx, uri.lastPathSegment ?: "")
                if (p != null) c.addRow(row(p))
                c
            }
            STICKERS -> {
                val c = MatrixCursor(arrayOf(STICKER_FILE_NAME, STICKER_EMOJI, STICKER_SOUND_FILE_NAME))
                val p = PackStore.pack(ctx, uri.lastPathSegment ?: "")
                if (p != null) {
                    val st = p.optJSONArray("stickers") ?: return c
                    for (i in 0 until st.length()) {
                        val s = st.getJSONObject(i)
                        val sound = s.optString("opus", "")
                        c.addRow(arrayOf(s.optString("webp"), s.optString("emoji", "\uD83D\uDE00"), if (sound.isEmpty()) null else sound))
                    }
                }
                c
            }
            else -> null
        }
    }

    private fun row(p: JSONObject): Array<Any?> = arrayOf(
        p.optString("id"),
        p.optString("name"),
        p.optString("author", "لقطة"),
        "tray.webp",
        p.optInt("imageDataVersion", 1).toString(),
        1
    )

    override fun openAssetFile(uri: Uri, mode: String): AssetFileDescriptor? {
        val ctx = context ?: return null
        if (matcher.match(uri) != STICKERS_ASSET) return null
        val segs = uri.pathSegments
        if (segs.size < 3) return null
        val fileName = segs[2]
        if (fileName.contains("..") || fileName.contains("/")) return null
        val dir = PackStore.packDir(ctx, segs[1]) ?: return null
        val f = File(dir, fileName)
        if (!f.exists()) return null
        val pfd = ParcelFileDescriptor.open(f, ParcelFileDescriptor.MODE_READ_ONLY)
        return AssetFileDescriptor(pfd, 0, f.length())
    }

    override fun getType(uri: Uri): String? = when (matcher.match(uri)) {
        METADATA, METADATA_SINGLE, STICKERS -> "vnd.android.cursor.dir/vnd.$authority.metadata"
        STICKERS_ASSET -> if (uri.lastPathSegment?.endsWith(".opus") == true) "audio/ogg" else "image/webp"
        else -> null
    }

    override fun insert(uri: Uri, values: ContentValues?): Uri? = null
    override fun delete(uri: Uri, selection: String?, selectionArgs: Array<out String>?): Int = 0
    override fun update(uri: Uri, values: ContentValues?, selection: String?, selectionArgs: Array<out String>?): Int = 0
}
