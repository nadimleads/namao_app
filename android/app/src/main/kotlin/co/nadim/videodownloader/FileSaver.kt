package co.nadim.videodownloader

import android.content.ContentValues
import android.content.Context
import android.media.MediaScannerConnection
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.webkit.MimeTypeMap
import java.io.File
import java.io.IOException

/**
 * "Cuts" finished downloads from the app's private temp folder into the public
 * Download/Video Downloader/ folder: copy, then delete the original right away.
 */
object FileSaver {
    const val FOLDER_NAME = "Video Downloader"

    /**
     * Moves [file] to Download/Video Downloader/[subDir] (subDir is e.g. a playlist's folder)
     * and returns the path it was saved as, relative to Download/Video Downloader/.
     */
    @Throws(IOException::class)
    fun moveToDownloads(context: Context, file: File, subDir: String? = null): String {
        val folder = if (subDir.isNullOrBlank()) FOLDER_NAME else "$FOLDER_NAME/$subDir"
        val savedName = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            moveWithMediaStore(context, file, folder)
        } else {
            moveLegacy(context, file, folder)
        }
        file.delete()
        return if (subDir.isNullOrBlank()) savedName else "$subDir/$savedName"
    }

    private fun mimeTypeOf(file: File): String =
        MimeTypeMap.getSingleton().getMimeTypeFromExtension(file.extension.lowercase())
            ?: "application/octet-stream"

    // Android 10+: no storage permission needed.
    private fun moveWithMediaStore(context: Context, file: File, folder: String): String {
        val resolver = context.contentResolver
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, file.name)
            put(MediaStore.MediaColumns.MIME_TYPE, mimeTypeOf(file))
            put(
                MediaStore.MediaColumns.RELATIVE_PATH,
                "${Environment.DIRECTORY_DOWNLOADS}/$folder",
            )
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        }
        val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
            ?: throw IOException("Could not create the file in Download/")
        try {
            val out = resolver.openOutputStream(uri)
                ?: throw IOException("Could not write to Download/")
            out.use { o -> file.inputStream().use { it.copyTo(o, 1 shl 20) } }
            values.clear()
            values.put(MediaStore.MediaColumns.IS_PENDING, 0)
            resolver.update(uri, values, null, null)
        } catch (e: Exception) {
            resolver.delete(uri, null, null)
            throw if (e is IOException) e else IOException(e)
        }
        // MediaStore adds " (1)" etc. itself when the name is taken; read back the real name.
        resolver.query(uri, arrayOf(MediaStore.MediaColumns.DISPLAY_NAME), null, null, null)
            ?.use { c -> if (c.moveToFirst()) return c.getString(0) }
        return file.name
    }

    // Android 7-9: plain file copy (needs WRITE_EXTERNAL_STORAGE, asked for before downloading).
    @Suppress("DEPRECATION")
    private fun moveLegacy(context: Context, file: File, folder: String): String {
        val dir = File(
            Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS),
            folder,
        )
        if (!dir.exists() && !dir.mkdirs()) throw IOException("Could not create $dir")
        var target = File(dir, file.name)
        var n = 1
        while (target.exists()) {
            target = File(dir, "${file.nameWithoutExtension} ($n).${file.extension}")
            n++
        }
        try {
            file.copyTo(target)
        } catch (e: Exception) {
            target.delete()
            throw if (e is IOException) e else IOException(e)
        }
        MediaScannerConnection.scanFile(context, arrayOf(target.absolutePath), null, null)
        return target.name
    }
}
