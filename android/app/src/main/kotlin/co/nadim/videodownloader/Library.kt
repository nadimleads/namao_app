package co.nadim.videodownloader

import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.core.content.FileProvider
import java.io.ByteArrayOutputStream
import java.io.File

/**
 * The files in Download/Video Downloader/ (and its playlist folders), read through MediaStore.
 * Without any read permission Android only shows the files this app saved itself, which is
 * exactly the list we want.
 */
object Library {

    private val root = "${Environment.DIRECTORY_DOWNLOADS}/${FileSaver.FOLDER_NAME}/"

    /** Newest first: [{uri, name, folder, size, date (ms), mime}]. */
    fun list(context: Context): List<Map<String, Any?>> {
        val files = MediaStore.Files.getContentUri("external")
        val modern = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q
        val pathColumn = if (modern) MediaStore.MediaColumns.RELATIVE_PATH else MediaStore.MediaColumns.DATA
        val projection = arrayOf(
            MediaStore.MediaColumns._ID,
            MediaStore.MediaColumns.DISPLAY_NAME,
            MediaStore.MediaColumns.SIZE,
            MediaStore.MediaColumns.DATE_ADDED,
            MediaStore.MediaColumns.MIME_TYPE,
            pathColumn,
        )
        val pattern = if (modern) "$root%" else "%/$root%"
        val out = mutableListOf<Map<String, Any?>>()
        context.contentResolver.query(
            files, projection, "$pathColumn LIKE ?", arrayOf(pattern),
            "${MediaStore.MediaColumns.DATE_ADDED} DESC",
        )?.use { c ->
            while (c.moveToNext()) {
                val id = c.getLong(0)
                val name = c.getString(1) ?: continue
                val mime = c.getString(4) ?: ""
                val path = c.getString(5) ?: ""
                // Playlist folder inside Video Downloader/, or "" for single downloads.
                val folder = path.substringAfter(root, "")
                    .let { if (modern) it else it.substringBeforeLast('/', "") }
                    .trimEnd('/')
                out += mapOf(
                    "uri" to uriFor(id, mime).toString(),
                    "name" to name,
                    "folder" to folder,
                    "size" to c.getLong(2),
                    "date" to c.getLong(3) * 1000,
                    "mime" to mime,
                )
            }
        }
        return out
    }

    /** Video and audio get their own MediaStore address, which players understand best. */
    private fun uriFor(id: Long, mime: String): Uri {
        val base = when {
            mime.startsWith("video/") -> MediaStore.Video.Media.EXTERNAL_CONTENT_URI
            mime.startsWith("audio/") -> MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
            else -> MediaStore.Files.getContentUri("external")
        }
        return ContentUris.withAppendedId(base, id)
    }

    /** A small JPEG (video frame or MP3 cover art) and the length: {"image": ByteArray?, "duration": ms}. */
    fun preview(context: Context, uri: Uri): Map<String, Any?> {
        val r = MediaMetadataRetriever()
        try {
            r.setDataSource(context, uri)
            val duration = r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull() ?: 0L
            val art = r.embeddedPicture?.let { BitmapFactory.decodeByteArray(it, 0, it.size) }
            val frame = art ?: if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                r.getScaledFrameAtTime(1_000_000, MediaMetadataRetriever.OPTION_CLOSEST_SYNC, 320, 320)
            } else {
                r.getFrameAtTime(1_000_000)
            }
            return mapOf("image" to frame?.let(::smallJpeg), "duration" to duration)
        } catch (e: Exception) {
            return mapOf("image" to null, "duration" to 0L)
        } finally {
            r.release()
        }
    }

    private fun smallJpeg(b: Bitmap): ByteArray {
        val scale = 320f / maxOf(b.width, b.height)
        val small = if (scale < 1f) {
            Bitmap.createScaledBitmap(b, (b.width * scale).toInt(), (b.height * scale).toInt(), true)
        } else {
            b
        }
        return ByteArrayOutputStream().use { out ->
            small.compress(Bitmap.CompressFormat.JPEG, 80, out)
            out.toByteArray()
        }
    }

    /** Opens the file in the phone's player (or asks which app to use). */
    fun open(context: Context, uri: Uri, mime: String) {
        val view = Intent(Intent.ACTION_VIEW)
            .setDataAndType(uri, mime.ifEmpty { "*/*" })
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        context.startActivity(view)
    }

    /** Copies the installed APK to cache/share/Namao-<version>.apk and returns a share sheet for it. */
    fun shareAppIntent(context: Context): Intent {
        val info = context.packageManager.getPackageInfo(context.packageName, 0)
        val dir = File(context.cacheDir, "share").apply { deleteRecursively(); mkdirs() }
        val apk = File(dir, "Namao-${info.versionName}.apk")
        File(context.applicationInfo.sourceDir).copyTo(apk, overwrite = true)
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.share", apk)
        val send = Intent(Intent.ACTION_SEND)
            .setType("application/vnd.android.package-archive")
            .putExtra(Intent.EXTRA_STREAM, uri)
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        return Intent.createChooser(send, "Share Namao").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    }

    fun share(context: Context, uri: Uri, mime: String) {
        val send = Intent(Intent.ACTION_SEND)
            .setType(mime.ifEmpty { "*/*" })
            .putExtra(Intent.EXTRA_STREAM, uri)
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        context.startActivity(Intent.createChooser(send, null).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    }
}
