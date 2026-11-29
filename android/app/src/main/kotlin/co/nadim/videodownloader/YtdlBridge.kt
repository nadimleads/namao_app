package co.nadim.videodownloader

import android.Manifest
import android.app.Activity
import android.provider.OpenableColumns
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.MediaStore
import android.os.Build
import android.os.Handler
import android.os.Looper
import com.yausername.youtubedl_android.YoutubeDL
import com.yausername.youtubedl_android.YoutubeDLException
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Connects the Flutter screen to the engine. The download itself runs in DownloadRunner
 * (kept alive by DownloadService), so it survives this screen closing.
 *
 * Methods (channel "co.nadim.videodownloader/ytdl"):
 *   init()                          -> {"version": String?}
 *   update()                        -> {"status": "DONE"|"ALREADY_UP_TO_DATE", "version": String?}
 *   start(id, url, options, output, keepFinished, meta)
 *                                   -> null; the result comes as a "done" event
 *   playlist(url)                   -> {"title", "entries": [{"title", "duration": seconds?}]};
 *                                      the playlist's videos in order, nothing is downloaded
 *   current()                       -> {"job": {...}?, "finished": {done event}?}
 *   clearFinished(id)               -> null; the screen has shown that result
 *   cancel(id)                      -> Boolean
 *   takeShared()                    -> String?; text shared into the app that the screen hasn't seen
 *   getSetting(key)                 -> String?
 *   setSetting(key, value)          -> null
 *   library()                       -> [{uri, name, folder, size, date, mime}], newest first
 *   preview(uri)                    -> {"image": bytes?, "duration": ms}
 *   openFile(uri, mime) / shareFile(uri, mime) -> null
 *   deleteFile(uri)                 -> Boolean (false if the person said no)
 *   openUrl(url)                    -> null; https links only, opens the browser
 *   sendEmail(to, subject, body)    -> null; opens the email app with the message filled in
 *   shareApp()                      -> null; shares this app's APK
 *   latestRelease(repo)             -> {"tag", "notes", "apk", "size", "page"}?; the app's newest GitHub release
 *   installUpdate(url)              -> null once Android's installer is open; sends {"type": "update",
 *                                      "percent"} events while the APK downloads
 *
 * Events (channel "co.nadim.videodownloader/progress"): see DownloadRunner, plus
 *   {"type": "shared", "text"} when another app shares a link while the screen is open.
 */
class YtdlBridge(private val activity: Activity, messenger: BinaryMessenger) {

    private val app = activity.applicationContext
    private val executor = Executors.newCachedThreadPool()
    private val main = Handler(Looper.getMainLooper())
    private val methods = MethodChannel(messenger, "co.nadim.videodownloader/ytdl")
    private val events = EventChannel(messenger, "co.nadim.videodownloader/progress")
    private var sink: EventChannel.EventSink? = null
    private val listener = DownloadRunner.Listener { sink?.success(it) }

    private val settings = app.getSharedPreferences("settings", Context.MODE_PRIVATE)

    private var pendingPermission: ((Boolean) -> Unit)? = null

    /** "convert" waiting for the user to pick a video: its id and where to answer. */
    private var pendingConvert: Pair<String, MethodChannel.Result>? = null

    /** A delete waiting for Android's "Allow Namao to delete?" answer. */
    private var pendingDelete: MethodChannel.Result? = null

    /** Text shared into the app before the screen was ready to take it. */
    private var pendingShare: String? = null

    /** An app update is being downloaded or installed. Main thread only. */
    private var updating = false

    /** "installUpdate" waiting for "Allow from this source" in Android's settings: its link and answer. */
    private var pendingInstall: Pair<String, MethodChannel.Result>? = null

    /** Android's installer for a downloaded update, waiting for the app to be on screen again. */
    private var pendingConfirm: Intent? = null

    init {
        methods.setMethodCallHandler(::onMethodCall)
        events.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink) { sink = events }
            override fun onCancel(arguments: Any?) { sink = null }
        })
        DownloadRunner.listener = listener
    }

    fun dispose() {
        methods.setMethodCallHandler(null)
        events.setStreamHandler(null)
        sink = null
        if (DownloadRunner.listener === listener) DownloadRunner.listener = null
    }

    /** Another app shared [text] (usually a link) into this one. Main thread only. */
    fun share(text: String) {
        val s = sink
        if (s == null) {
            pendingShare = text
        } else {
            s.success(mapOf("type" to "shared", "text" to text))
        }
    }

    private fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "init" -> background(result) {
                Engine.ensureInit(app)
                mapOf("version" to YoutubeDL.versionName(app))
            }

            "update" -> {
                if (DownloadRunner.current != null) {
                    result.error("BUSY", "Wait for the download to finish", null)
                    return
                }
                background(result) {
                    Engine.ensureInit(app)
                    val updated = Engine.update(app)
                    mapOf(
                        "status" to if (updated) "DONE" else "ALREADY_UP_TO_DATE",
                        "version" to YoutubeDL.versionName(app),
                    )
                }
            }

            "start" -> {
                val id = call.argument<String>("id")
                val url = call.argument<String>("url")
                val output = call.argument<String>("output") ?: DEFAULT_OUTPUT
                if (id == null || url.isNullOrBlank() || output.contains("..")) {
                    result.error("BAD_ARGS", "id and url are required", null)
                    return
                }
                val job = DownloadRunner.Job(
                    id = id,
                    url = url,
                    options = call.argument<List<String>>("options") ?: emptyList(),
                    output = output,
                    keepFinished = call.argument<Boolean>("keepFinished") ?: false,
                    meta = call.argument<Map<String, Any?>>("meta") ?: emptyMap(),
                )
                withPermissions { storageOk ->
                    val freeMb = app.cacheDir.usableSpace / (1024 * 1024)
                    when {
                        freeMb < MIN_FREE_MB -> result.error(
                            "STORAGE",
                            "Not enough free storage: only $freeMb MB left. Free up some space and try again.",
                            null,
                        )
                        !storageOk -> result.error("PERMISSION", "Storage permission is needed to save to Download/", null)
                        !DownloadRunner.start(app, job) -> result.error("BUSY", "A download is already running", null)
                        else -> result.success(null)
                    }
                }
            }

            // Pick a video on the phone and make an MP3 from it. Answers {"name": the video's
            // file name} once it has started, or null when the user backed out of the picker.
            "convert" -> {
                val id = call.argument<String>("id")
                if (id == null) {
                    result.error("BAD_ARGS", "id is required", null)
                    return
                }
                if (DownloadRunner.current != null || pendingConvert != null) {
                    result.error("BUSY", "Wait for the download to finish", null)
                    return
                }
                pendingConvert = id to result
                try {
                    // Android's own picker: the app gets just the one video, so no permission is needed.
                    activity.startActivityForResult(
                        Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("video/*"),
                        PICK_VIDEO_REQUEST,
                    )
                } catch (e: Exception) {
                    pendingConvert = null
                    result.error("PICKER", "This phone has no app to pick a video with", null)
                }
            }

            // The videos of a playlist, for ticking the ones to download.
            "playlist" -> {
                val url = call.argument<String>("url")
                if (url.isNullOrBlank()) {
                    result.error("BAD_ARGS", "url is required", null)
                    return
                }
                executor.execute {
                    try {
                        val list = Engine.playlist(app, url)
                        main.post { result.success(list) }
                    } catch (e: YoutubeDLException) {
                        main.post { result.error("YTDLP", DownloadRunner.shortError(e.message), null) }
                    } catch (e: Throwable) {
                        main.post { result.error("ERROR", DownloadRunner.describe(e), null) }
                    }
                }
            }

            "current" -> result.success(DownloadRunner.snapshot())

            "clearFinished" -> {
                DownloadRunner.clearFinished(call.argument<String>("id") ?: "")
                result.success(null)
            }

            "cancel" -> result.success(DownloadRunner.cancel(app, call.argument<String>("id")))

            "takeShared" -> {
                result.success(pendingShare)
                pendingShare = null
            }

            "getSetting" -> result.success(settings.getString(call.argument<String>("key"), null))

            "setSetting" -> {
                settings.edit().putString(call.argument<String>("key"), call.argument<String>("value")).apply()
                result.success(null)
            }

            "library" -> background(result) { Library.list(app) }

            "preview" -> background(result) { Library.preview(app, Uri.parse(call.argument<String>("uri"))) }

            "openFile", "shareFile" -> {
                val uri = Uri.parse(call.argument<String>("uri"))
                val mime = call.argument<String>("mime") ?: ""
                try {
                    if (call.method == "openFile") Library.open(activity, uri, mime) else Library.share(activity, uri, mime)
                    result.success(null)
                } catch (e: ActivityNotFoundException) {
                    result.error("NO_APP", "No app on this phone can open this file", null)
                }
            }

            // The phone's file manager at the file's folder.
            "showInFolder" -> {
                val folder = call.argument<String>("folder") ?: ""
                try {
                    Library.showFolder(activity, folder)
                    result.success(null)
                } catch (e: Exception) {
                    // This phone's file manager can't be opened at a folder: Android's own file browser.
                    try {
                        activity.startActivityForResult(Library.browseIntent(folder), BROWSE_FOLDER_REQUEST)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("NO_APP", "This phone's file manager can't open the folder", null)
                    }
                }
            }

            "openUrl" -> {
                val url = call.argument<String>("url") ?: ""
                if (!url.startsWith("https://")) {
                    result.error("BAD_ARGS", "Only https links", null)
                    return
                }
                try {
                    activity.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
                    result.success(null)
                } catch (e: ActivityNotFoundException) {
                    result.error("NO_APP", "No browser on this phone", null)
                }
            }

            "sendEmail" -> {
                val to = call.argument<String>("to") ?: ""
                val subject = call.argument<String>("subject") ?: ""
                // The phone model and Android version help with bug reports.
                val phone = "Phone: ${Build.MANUFACTURER} ${Build.MODEL}, Android ${Build.VERSION.RELEASE}"
                val body = (call.argument<String>("body") ?: "") + System.lineSeparator() + phone
                val mailto = Uri.parse("mailto:$to?subject=${Uri.encode(subject)}&body=${Uri.encode(body)}")
                val intent = Intent(Intent.ACTION_SENDTO, mailto)
                    .putExtra(Intent.EXTRA_EMAIL, arrayOf(to))
                    .putExtra(Intent.EXTRA_SUBJECT, subject)
                    .putExtra(Intent.EXTRA_TEXT, body)
                try {
                    activity.startActivity(intent)
                    result.success(null)
                } catch (e: ActivityNotFoundException) {
                    result.error("NO_APP", "No email app on this phone. Write to $to", null)
                }
            }

            "shareApp" -> executor.execute {
                try {
                    val intent = Library.shareAppIntent(app)
                    main.post {
                        activity.startActivity(intent)
                        result.success(null)
                    }
                } catch (e: Exception) {
                    main.post { result.error("SHARE", "Couldn't prepare the app to share", null) }
                }
            }

            "deleteFile" -> deleteFile(Uri.parse(call.argument<String>("uri")), result)

            // The newest release of the app itself on GitHub.
            "latestRelease" -> {
                val repo = call.argument<String>("repo") ?: ""
                if (!Regex("[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+").matches(repo)) {
                    result.error("BAD_ARGS", "repo must be owner/name", null)
                    return
                }
                background(result) { AppUpdate.latest(repo) }
            }

            // Download the new version of the app, then open Android's installer (AppUpdate explains the steps).
            "installUpdate" -> {
                val url = call.argument<String>("url") ?: ""
                if (!url.startsWith("https://github.com/")) {
                    result.error("BAD_ARGS", "Only GitHub links", null)
                    return
                }
                // Installing replaces the app, which would end a running download.
                if (DownloadRunner.current != null || updating || pendingInstall != null) {
                    result.error("BUSY", "Wait for the download to finish", null)
                    return
                }
                // First "Allow from this source" (once), so the download isn't wasted.
                if (!AppUpdate.canInstall(app)) {
                    pendingInstall = url to result
                    try {
                        activity.startActivityForResult(AppUpdate.permissionIntent(app), INSTALL_PERMISSION_REQUEST)
                    } catch (e: ActivityNotFoundException) {
                        pendingInstall = null
                        startUpdate(url, result) // This phone has no such page; Android will ask itself.
                    }
                    return
                }
                startUpdate(url, result)
            }

            else -> result.notImplemented()
        }
    }

    /**
     * Files this app saved are deleted straight away. Anything else (e.g. saved by an
     * earlier install) needs the person's OK through Android's own dialog (Android 11+).
     */
    private fun deleteFile(uri: Uri, result: MethodChannel.Result) {
        try {
            result.success(app.contentResolver.delete(uri, null, null) > 0)
        } catch (e: SecurityException) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R || pendingDelete != null) {
                result.error("DELETE", "Android didn't allow deleting this file", null)
                return
            }
            pendingDelete = result
            val request = MediaStore.createDeleteRequest(app.contentResolver, listOf(uri))
            activity.startIntentSenderForResult(request.intentSender, DELETE_REQUEST, null, 0, 0, 0)
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == BROWSE_FOLDER_REQUEST) {
            // A file tapped in Android's file browser: play it.
            val uri = data?.data ?: return
            if (resultCode != Activity.RESULT_OK) return
            try {
                Library.open(activity, uri, app.contentResolver.getType(uri) ?: "")
            } catch (e: ActivityNotFoundException) {
                // Nothing on this phone can play it; the browser simply closed.
            }
            return
        }
        if (requestCode == INSTALL_PERMISSION_REQUEST) {
            val (url, result) = pendingInstall ?: return
            pendingInstall = null
            if (AppUpdate.canInstall(app)) {
                startUpdate(url, result)
            } else {
                result.error(
                    "UPDATE",
                    "To update, Namao has to be allowed to install apps. Tap Update again and switch on " +
                        "\"Allow from this source\".",
                    null,
                )
            }
            return
        }
        if (requestCode == PICK_VIDEO_REQUEST) {
            val (id, result) = pendingConvert ?: return
            pendingConvert = null
            val uri = data?.data
            if (resultCode != Activity.RESULT_OK || uri == null) {
                result.success(null)
                return
            }
            startConvert(id, uri, result)
            return
        }
        if (requestCode != DELETE_REQUEST) return
        pendingDelete?.success(resultCode == Activity.RESULT_OK)
        pendingDelete = null
    }

    /** Starts making an MP3 from the picked video, after the same checks as a download. */
    private fun startConvert(id: String, uri: Uri, result: MethodChannel.Result) {
        var name = "Video.mp4"
        var size = 0L
        runCatching {
            app.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE), null, null, null)
                ?.use { c ->
                    if (c.moveToFirst()) {
                        c.getString(0)?.takeIf { it.isNotBlank() }?.let { name = it }
                        if (!c.isNull(1)) size = c.getLong(1)
                    }
                }
        }
        val job = DownloadRunner.Job(
            id = id,
            url = name,
            options = emptyList(),
            output = "",
            keepFinished = false,
            // What the screen shows under the title: audio, MP3.
            meta = mapOf("audioOnly" to true, "maxHeight" to 0, "subtitles" to false, "playlist" to false),
            source = uri,
        )
        withPermissions { storageOk ->
            // The video is copied in first, and the MP3 is made next to it.
            val needMb = size / (1024 * 1024) + MIN_FREE_MB
            val freeMb = app.cacheDir.usableSpace / (1024 * 1024)
            when {
                freeMb < needMb -> result.error(
                    "STORAGE",
                    "Not enough free storage: this video needs about $needMb MB and only $freeMb MB is left. " +
                        "Free up some space and try again.",
                    null,
                )
                !storageOk -> result.error("PERMISSION", "Storage permission is needed to save to Download/", null)
                !DownloadRunner.start(app, job) -> result.error("BUSY", "A download is already running", null)
                else -> result.success(mapOf("name" to name))
            }
        }
    }

    // --- Permissions: storage (Android 9 and older, required) and notifications (13+, optional) ---

    private fun needsStorage() = Build.VERSION.SDK_INT < Build.VERSION_CODES.Q &&
        activity.checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) != PackageManager.PERMISSION_GRANTED

    private fun needsNotifications() = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
        activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED

    /** Asks for what's missing, then calls [then] with whether saving to Download/ is allowed. */
    private fun withPermissions(then: (storageOk: Boolean) -> Unit) {
        val wanted = buildList {
            if (needsStorage()) add(Manifest.permission.WRITE_EXTERNAL_STORAGE)
            // Without it the download still works, just without a visible notification.
            if (needsNotifications()) add(Manifest.permission.POST_NOTIFICATIONS)
        }
        if (wanted.isEmpty()) {
            then(true)
            return
        }
        pendingPermission = then
        activity.requestPermissions(wanted.toTypedArray(), PERMISSION_REQUEST)
    }

    fun onRequestPermissionsResult(requestCode: Int) {
        if (requestCode != PERMISSION_REQUEST) return
        val action = pendingPermission ?: return
        pendingPermission = null
        action(!needsStorage())
    }

    // --- Threading helper: work off the main thread, reply on it ---

    /** The app is on screen again: show Android's install question if it was waiting for that. */
    fun onResume() {
        val confirm = pendingConfirm ?: return
        pendingConfirm = null
        showConfirm(confirm)
    }

    /** Opens Android's installer now, or as soon as the app is on screen again. */
    private fun showConfirm(intent: Intent) {
        if (!DownloadRunner.uiVisible) {
            pendingConfirm = intent // Android doesn't let an app open screens from the background.
            return
        }
        try {
            activity.startActivity(intent)
        } catch (e: ActivityNotFoundException) {
            sink?.success(mapOf("type" to "update", "percent" to -1))
        }
    }

    /** Downloads the update, checks it, then opens Android's installer (see AppUpdate). */
    private fun startUpdate(url: String, result: MethodChannel.Result) {
        updating = true
        executor.execute {
            try {
                val apk = AppUpdate.download(app, url) { percent ->
                    main.post { sink?.success(mapOf("type" to "update", "percent" to percent)) }
                }
                AppUpdate.problem(app, apk)?.let { throw UpdateProblem(it) }
                main.post {
                    updating = false
                    showConfirm(AppUpdate.installIntent(app, apk))
                    result.success(null)
                }
            } catch (e: UpdateProblem) {
                main.post {
                    updating = false
                    result.error("UPDATE", e.message, null)
                }
            } catch (e: Exception) {
                main.post {
                    updating = false
                    result.error("UPDATE", "Couldn't download the update. Check your internet and try again.", null)
                }
            }
        }
    }

    private fun background(result: MethodChannel.Result, work: () -> Any?) {
        executor.execute {
            try {
                val value = work()
                main.post { result.success(value) }
            } catch (e: Throwable) {
                main.post { result.error("ERROR", DownloadRunner.describe(e), null) }
            }
        }
    }

    companion object {
        private const val PERMISSION_REQUEST = 4201
        private const val DELETE_REQUEST = 4202
        private const val PICK_VIDEO_REQUEST = 4203
        private const val INSTALL_PERMISSION_REQUEST = 4204
        private const val BROWSE_FOLDER_REQUEST = 4205
        // Below this a download would most likely fail halfway (the file is written, then copied to Download/).
        private const val MIN_FREE_MB = 200
        // Title cut to 150 bytes: very long titles break some file systems.
        private const val DEFAULT_OUTPUT = "%(title).150B.%(ext)s"
    }
}
