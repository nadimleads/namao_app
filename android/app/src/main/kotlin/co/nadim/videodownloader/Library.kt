package co.nadim.videodownloader

import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.content.ActivityNotFoundException
import android.provider.DocumentsContract
import android.provider.MediaStore
import android.provider.Settings
import androidx.core.content.FileProvider
import androidx.core.content.pm.PackageInfoCompat
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL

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

    /** Download/Video Downloader/[folder] ("" for the main folder) as a document address. */
    private fun folderUri(folder: String): Uri {
        val path = "${Environment.DIRECTORY_DOWNLOADS}/${FileSaver.FOLDER_NAME}" +
            (if (folder.isNotEmpty()) "/$folder" else "")
        return DocumentsContract.buildDocumentUri("com.android.externalstorage.documents", "primary:$path")
    }

    /**
     * Opens the phone's file manager at Download/Video Downloader/[folder] ("" for the main folder).
     * Android has no single way to do this; Google's Files app understands a folder's document
     * address, and some phone makers' file managers understand "resource/folder". Throws
     * ActivityNotFoundException when neither works (then [browseIntent] is the way; it did on a
     * moto g57, 2026-11-30).
     */
    fun showFolder(context: Context, folder: String) {
        val uri = folderUri(folder)
        for (type in listOf(DocumentsContract.Document.MIME_TYPE_DIR, "resource/folder")) {
            val view = Intent(Intent.ACTION_VIEW)
                .setDataAndType(uri, type)
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            try {
                context.startActivity(view)
                return
            } catch (e: ActivityNotFoundException) {
                // Try the next way.
            }
        }
        throw ActivityNotFoundException("No file manager can open the folder")
    }

    /**
     * Android's own file browser (the screen apps use to pick a file, on every phone), opened at
     * [folder]. The person sees the files there; one they tap comes back to the app, which plays it.
     */
    fun browseIntent(folder: String): Intent =
        Intent(Intent.ACTION_OPEN_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType("*/*")
            .putExtra(DocumentsContract.EXTRA_INITIAL_URI, folderUri(folder))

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

/** Something about an app update, said in plain words for the screen. */
class UpdateProblem(message: String) : Exception(message)

/**
 * Updates of the app itself, from the GitHub Releases of the public repo. (The Engine has its
 * own updates; see Engine.)
 *
 * 1. Android 8+ lets an app install apps only after the person switched on "Allow from this
 *    source" for it, once. The bridge asks for that BEFORE downloading ([canInstall]).
 * 2. The new APK is downloaded into cache/update/ and checked ([problem]).
 * 3. Android's own installer opens ([installIntent]); the person taps Install (or Update).
 *
 * Not done on purpose: installing without that last tap (Android 12's
 * UPDATE_PACKAGES_WITHOUT_USER_ACTION with the PackageInstaller). Tried on 2026-11-30: Google Play
 * Protect then blocked the update as "Harmful app blocked", which would stop every friend's update.
 *
 * An update only installs over an app signed with the same key, and with a version code at least as high.
 */
object AppUpdate {

    /** True while an update is being downloaded, so the app-start clean-up leaves it alone. */
    @Volatile private var downloading = false

    /**
     * The newest release of [repo] ("owner/name") with an APK attached:
     * {"tag", "notes", "apk" (its download link), "size" (bytes), "page" (the release's web page)},
     * or null when there is none. A private repo answers like one with no releases.
     */
    fun latest(repo: String): Map<String, Any?>? {
        val c = URL("https://api.github.com/repos/$repo/releases/latest").openConnection() as HttpURLConnection
        c.connectTimeout = 10_000
        c.readTimeout = 10_000
        c.setRequestProperty("Accept", "application/vnd.github+json")
        c.setRequestProperty("User-Agent", "Namao")
        try {
            if (c.responseCode == HttpURLConnection.HTTP_NOT_FOUND) return null
            if (c.responseCode !in 200..299) throw IOException("GitHub answered ${c.responseCode}")
            val json = JSONObject(c.inputStream.bufferedReader().use { it.readText() })
            val assets = json.optJSONArray("assets") ?: return null
            val apk = List(assets.length()) { assets.getJSONObject(it) }
                .firstOrNull { it.optString("name").endsWith(".apk", ignoreCase = true) } ?: return null
            return mapOf(
                "tag" to json.optString("tag_name"),
                "notes" to if (json.isNull("body")) "" else json.optString("body"),
                "apk" to apk.optString("browser_download_url"),
                "size" to apk.optLong("size"),
                "page" to json.optString("html_url"),
            )
        } finally {
            c.disconnect()
        }
    }

    /** Downloads the APK at [url] into cache/update/, telling [progress] 0-100 (-1: unknown) as it goes. */
    fun download(context: Context, url: String, progress: (Int) -> Unit): File {
        val dir = File(context.cacheDir, "update")
        downloading = true
        try {
            dir.deleteRecursively()
            dir.mkdirs()
            val apk = File(dir, "Namao-update.apk")
            // GitHub answers with a redirect to its file server, which this follows by itself.
            val c = URL(url).openConnection() as HttpURLConnection
            c.connectTimeout = 15_000
            c.readTimeout = 30_000
            c.setRequestProperty("User-Agent", "Namao")
            try {
                if (c.responseCode !in 200..299) throw IOException("The download answered ${c.responseCode}")
                val total = c.contentLengthLong
                val needMb = total / (1024 * 1024) + 50
                if (total > 0 && context.cacheDir.usableSpace / (1024 * 1024) < needMb) {
                    throw UpdateProblem("Not enough free storage for the update (about $needMb MB). Free up some space and try again.")
                }
                c.inputStream.use { from ->
                    apk.outputStream().use { to ->
                        val buffer = ByteArray(1 shl 16)
                        var done = 0L
                        var shown = -2
                        while (true) {
                            val n = from.read(buffer)
                            if (n < 0) break
                            to.write(buffer, 0, n)
                            done += n
                            val percent = if (total > 0) (done * 100 / total).toInt() else -1
                            if (percent != shown) {
                                shown = percent
                                progress(percent)
                            }
                        }
                    }
                }
            } finally {
                c.disconnect()
            }
            return apk
        } catch (e: Exception) {
            dir.deleteRecursively()
            throw e
        } finally {
            downloading = false
        }
    }

    /**
     * Why [apk] can't be installed over this app, in plain words, or null when it can (as far
     * as Android lets us tell). Without this, Android's installer only says "App not installed".
     */
    fun problem(context: Context, apk: File): String? {
        val pm = context.packageManager
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) PackageManager.GET_SIGNING_CERTIFICATES else 0
        val update = pm.getPackageArchiveInfo(apk.path, flags) ?: return "The downloaded update is damaged. Try again."
        if (update.packageName != context.packageName) return "The downloaded file isn't Namao."
        val installed = pm.getPackageInfo(context.packageName, flags)
        if (PackageInfoCompat.getLongVersionCode(update) < PackageInfoCompat.getLongVersionCode(installed)) {
            return "This phone already has a newer Namao than that update."
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val updateKey = update.signingInfo?.apkContentsSigners?.map { it.toCharsString() }?.toSet()
            val installedKey = installed.signingInfo?.apkContentsSigners?.map { it.toCharsString() }?.toSet()
            if (updateKey != null && installedKey != null && updateKey != installedKey) {
                return "This update was signed differently from the Namao on this phone, so Android can't install " +
                    "it over it. Uninstall Namao, then install the new version from the release page."
            }
        }
        return null
    }

    /** Android's installer for [apk]; the person taps Install there. */
    fun installIntent(context: Context, apk: File): Intent =
        Intent(Intent.ACTION_VIEW)
            .setDataAndType(
                FileProvider.getUriForFile(context, "${context.packageName}.share", apk),
                "application/vnd.android.package-archive",
            )
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)

    /** At app start: a downloaded update isn't kept (installed or not), unless one is downloading right now. */
    fun cleanUp(context: Context) {
        if (!downloading) File(context.cacheDir, "update").deleteRecursively()
    }

    // ---- 1. "Allow from this source" ----

    /** Whether Android lets Namao install apps. Before Android 8 that is a phone-wide setting. */
    fun canInstall(context: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.O || context.packageManager.canRequestPackageInstalls()

    /** Android's page with Namao's "Allow from this source" switch. */
    fun permissionIntent(context: Context): Intent =
        Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:${context.packageName}"))
}
