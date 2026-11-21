package com.k5wvk4n6pt.photopocket.data

import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.provider.MediaStore
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * フォルダの中から撮影するときの保存先づくり。
 * 撮った写真・動画は端末の「DCIM/PhotoPocket」に保存され、ギャラリーにも出る
 */
object CameraCapture {
    /** カメラアプリに渡す保存先を作る。video=true なら動画用 */
    fun newUri(context: Context, video: Boolean): Uri? {
        val stamp = SimpleDateFormat("yyyyMMdd_HHmmss", Locale.US).format(Date())
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, "PhotoPocket_$stamp." + if (video) "mp4" else "jpg")
            put(MediaStore.MediaColumns.MIME_TYPE, if (video) "video/mp4" else "image/jpeg")
            put(MediaStore.MediaColumns.RELATIVE_PATH, "DCIM/PhotoPocket")
        }
        val base = if (video) MediaStore.Video.Media.EXTERNAL_CONTENT_URI
                   else MediaStore.Images.Media.EXTERNAL_CONTENT_URI
        return context.contentResolver.insert(base, values)
    }

    /** 撮影が終わったら呼ぶ。撮れていればフォルダに入れる1つ分を返し、やめたときは保存先を消す */
    suspend fun finish(context: Context, uri: Uri, video: Boolean, success: Boolean): LibMedia? =
        withContext(Dispatchers.IO) {
            val resolver = context.contentResolver
            val size = runCatching {
                resolver.openFileDescriptor(uri, "r")?.use { it.statSize } ?: 0L
            }.getOrDefault(0L)
            if (!success || size <= 0L) {
                runCatching { resolver.delete(uri, null, null) }
                return@withContext null
            }
            val duration = if (video) runCatching {
                MediaMetadataRetriever().run {
                    setDataSource(context, uri)
                    val d = extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull() ?: 0L
                    release(); d
                }
            }.getOrDefault(0L) else 0L
            val now = System.currentTimeMillis()
            LibMedia(
                id = ContentUris.parseId(uri),
                uri = uri,
                isVideo = video,
                durationMs = duration,
                takenAt = now,
                addedAt = now,
            )
        }
}
