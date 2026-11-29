package co.nadim.videodownloader

import android.content.Context
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Handler
import android.os.Looper
import com.yausername.ffmpeg.FFmpeg
import com.yausername.youtubedl_android.YoutubeDL
import com.yausername.youtubedl_android.YoutubeDLException
import com.yausername.youtubedl_android.YoutubeDLRequest
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

/** Python + yt-dlp + ffmpeg, set up once per app process. */
object Engine {
    @Volatile private var initialized = false

    /** yt-dlp writes here first; finished files are then moved to Download/. */
    fun tempRoot(context: Context) = File(context.applicationContext.cacheDir, "downloads")

    @Synchronized
    fun ensureInit(context: Context) {
        if (initialized) return
        val app = context.applicationContext
        // First run unpacks Python and ffmpeg (~50 MB), which takes a few seconds.
        YoutubeDL.init(app)
        FFmpeg.init(app)
        // Leftovers from a download that was interrupted (phone died, app killed).
        // Safe here: this runs once per process, before any download in it.
        tempRoot(app).deleteRecursively()
        // The APK copy made by "Share app", and a downloaded app update.
        File(app.cacheDir, "share").deleteRecursively()
        AppUpdate.cleanUp(app)
        initialized = true
    }

    // --- Updates -------------------------------------------------------------------------
    //
    // yt-dlp has two kinds of releases: "stable" (every few weeks) and "nightly" (every day,
    // so a fix for a site that changed arrives much sooner, but it is less tested).
    // The app stays on stable. Only when a site refuses a download and stable doesn't help
    // does DownloadRunner fetch the nightly one. From then on the regular update keeps to
    // nightly, until a newer stable than the one that failed comes out.

    private const val PREFS = "settings"
    private const val NIGHTLY_SINCE = "engine_nightly_since_stable"

    /** "2026.10.26" (the library sometimes says "yt-dlp 2026.10.26"). */
    fun version(context: Context): String? =
        YoutubeDL.versionName(context.applicationContext)?.removePrefix("yt-dlp")?.trim()

    /** The update on app start and from Settings. Returns true when something new was installed. */
    fun update(context: Context): Boolean {
        val app = context.applicationContext
        val prefs = app.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val failedStable = prefs.getString(NIGHTLY_SINCE, null)
        if (failedStable != null) {
            val latestStable = latestStableVersion()
            // No answer (offline): stay as we are. Same stable as the one that failed: stay on nightly.
            if (latestStable == null || latestStable == failedStable) return update(app, YoutubeDL.UpdateChannel.NIGHTLY)
            prefs.edit().remove(NIGHTLY_SINCE).apply()
        }
        return update(app, YoutubeDL.UpdateChannel.STABLE)
    }

    fun updateStable(context: Context) = update(context.applicationContext, YoutubeDL.UpdateChannel.STABLE)

    fun updateNightly(context: Context) = update(context.applicationContext, YoutubeDL.UpdateChannel.NIGHTLY)

    /** Call when the nightly engine got a download through that [failedStable] could not. */
    fun keepNightly(context: Context, failedStable: String) {
        context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putString(NIGHTLY_SINCE, failedStable).apply()
    }

    private fun update(app: Context, channel: YoutubeDL.UpdateChannel): Boolean = synchronized(swapLock) {
        YoutubeDL.updateYoutubeDL(app, channel) == YoutubeDL.UpdateStatus.DONE
    }

    /** An update replaces yt-dlp's files, so reading a playlist waits for it, and the other way round. */
    private val swapLock = Any()

    /** The newest stable yt-dlp, asked from GitHub; null when it can't be reached. */
    private fun latestStableVersion(): String? = try {
        val connection = URL("https://api.github.com/repos/yt-dlp/yt-dlp/releases/latest")
            .openConnection() as HttpURLConnection
        connection.connectTimeout = 10_000
        connection.readTimeout = 10_000
        try {
            JSONObject(connection.inputStream.bufferedReader().use { it.readText() })
                .optString("tag_name").ifBlank { null }
        } finally {
            connection.disconnect()
        }
    } catch (e: Exception) {
        null
    }

    // --- A playlist's videos ---------------------------------------------------------------

    /**
     * The videos of the playlist at [url], for ticking the ones to save. Only the list is read
     * (yt-dlp's --flat-playlist): no video is opened or downloaded, so even a long playlist
     * takes only a few seconds. An entry's place in the list is its position in the playlist,
     * the number --playlist-items counts with. A link that turns out to be one video gives a
     * list of one.
     *
     *   {"title": String, "entries": [{"title": String, "duration": seconds or null}]}
     */
    fun playlist(context: Context, url: String): Map<String, Any?> {
        ensureInit(context)
        val request = YoutubeDLRequest(url).apply {
            addOption("--flat-playlist")
            // A link to a video in a playlist means the playlist here, as it does for the download.
            addOption("--yes-playlist")
            addOption("--dump-single-json")
        }
        val out = synchronized(swapLock) { YoutubeDL.execute(request).out }
        val json = JSONObject(out.substring(out.indexOf('{').coerceAtLeast(0)))
        val entries = json.optJSONArray("entries")
        val list = if (entries == null) {
            listOf(entry(json))
        } else {
            // An entry yt-dlp couldn't read still takes its place, so the numbers stay right.
            List(entries.length()) { i -> entry(entries.optJSONObject(i) ?: JSONObject()) }
        }
        return mapOf("title" to json.text("title"), "entries" to list)
    }

    private fun entry(e: JSONObject): Map<String, Any?> = mapOf(
        "title" to e.text("title"),
        "duration" to e.optDouble("duration").takeIf { !it.isNaN() && it > 0 },
    )

    /** Android's optString turns a JSON null into the word "null"; this gives "" instead. */
    private fun JSONObject.text(name: String) = if (isNull(name)) "" else optString(name)
}

/**
 * Runs one download at a time, independent of the screen. The screen (YtdlBridge) can
 * close and reopen while a download runs; DownloadService keeps the process alive and
 * shows the notification.
 *
 * Events sent to [listener] (on the main thread):
 *   {"type": "progress", "id", "title", "item", "itemCount" (0 = not a playlist),
 *    "progress" (0-100 or -1), "eta" (seconds or -1), "line"}
 *   {"type": "done", "id", "files": [String], "error": String?, "canceled": Boolean,
 *    "retried": Boolean (the engine was updated and the download tried again),
 *    "version": String? (the engine's version, when it changed during the download)}
 *
 * A progress "line" starting with "[app] " is a note from this class, not from yt-dlp
 * (e.g. "[app] Updating the Engine and trying again…"); the screen shows it as it is.
 */
object DownloadRunner {

    class Job(
        val id: String,
        val url: String,
        val options: List<String>,
        val output: String,
        val keepFinished: Boolean,
        /** Opaque data from Flutter (the chosen options), handed back when the app reopens. */
        val meta: Map<String, Any?>,
        /**
         * Set for "convert a video from the phone to audio": the video the user picked.
         * [url] is then its file name, and nothing is downloaded.
         */
        val source: Uri? = null,
    ) {
        @Volatile var title = ""
        @Volatile var percent = -1f
        @Volatile var eta = -1L
        @Volatile var item = 0
        @Volatile var itemCount = 0
        @Volatile var cancelling = false

        /** A note from the app itself, shown instead of the title ("Updating the Engine…"). */
        @Volatile var note = ""

        /** yt-dlp's latest line, so a reopened app can show what it's doing. */
        @Volatile var lastLine = ""

        /** The state the screen and the notification show. This is the only place it's worked out. */
        fun progressEvent(): Map<String, Any?> = mapOf(
            "type" to "progress",
            "id" to id,
            "title" to title,
            "item" to item,
            "itemCount" to itemCount,
            "progress" to percent.toDouble(),
            "eta" to eta,
            "line" to lastLine,
        )
    }

    fun interface Listener {
        fun onEvent(event: Map<String, Any?>)
    }

    private val executor = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    @Volatile var current: Job? = null
        private set

    /** The last result, kept until the screen has shown it (it may finish while the app is closed). */
    @Volatile private var finished: Map<String, Any?>? = null

    /** True while the app is on screen; then no "finished" notification is needed. */
    @Volatile var uiVisible = false

    /** The screen's bridge; only touched on the main thread. */
    var listener: Listener? = null

    fun start(context: Context, job: Job): Boolean {
        synchronized(this) {
            if (current != null) return false
            current = job
            finished = null
        }
        val app = context.applicationContext
        DownloadService.start(app)
        executor.execute { run(app, job) }
        return true
    }

    /** Cancels the running download ([id] null = whatever is running). */
    fun cancel(context: Context, id: String?): Boolean {
        val job = current ?: return false
        if (id != null && id != job.id) return false
        job.cancelling = true
        DownloadService.update(context.applicationContext, job, force = true)
        // A conversion runs ffmpeg directly; a download runs inside the library.
        converter?.let {
            stop(it)
            return true
        }
        return YoutubeDL.destroyProcessById(job.id)
    }

    /** What the screen needs when it (re)opens: the running job and/or an unseen result. */
    fun snapshot(): Map<String, Any?> {
        val j = current
        return mapOf(
            "job" to j?.let {
                it.progressEvent() + mapOf("url" to it.url, "meta" to it.meta, "cancelling" to it.cancelling)
            },
            "finished" to finished,
        )
    }

    fun clearFinished(id: String) {
        synchronized(this) { if (finished?.get("id") == id) finished = null }
    }

    private fun run(app: Context, job: Job) {
        val result = try {
            if (job.source != null) convert(app, job, job.source) else download(app, job)
        } catch (e: Throwable) {
            mapOf("files" to emptyList<String>(), "error" to describe(e), "canceled" to false)
        }
        val done = result + mapOf("type" to "done", "id" to job.id)
        synchronized(this) {
            finished = done
            current = null
        }
        DownloadService.finish(app, job, done, notify = !uiVisible)
        main.post { listener?.onEvent(done) }
    }

    /**
     * Runs yt-dlp into a private temp folder and cuts the finished files into Download/.
     *
     * A single video is saved when the run ends. A playlist (keepFinished) is saved video by
     * video: each time yt-dlp moves on to the next one, everything finished so far is cut into
     * Download/ right away. So if the phone dies or the app is killed halfway, the videos
     * already done are safe; only the one being worked on is lost.
     */
    private fun download(app: Context, job: Job): Map<String, Any?> {
        Engine.ensureInit(app)
        val tempDir = File(Engine.tempRoot(app), job.id)
        tempDir.deleteRecursively()
        tempDir.mkdirs()

        val saved = mutableListOf<String>()
        var saveError: String? = null
        // Called from yt-dlp's output thread (between playlist videos) and from this one (at the end).
        val saveLock = Any()
        fun saveFinished() = synchronized(saveLock) {
            saveError = null
            try {
                tempDir.walkTopDown()
                    .filter { it.isFile && !isUnfinished(it) }
                    .sortedBy { it.path }
                    .toList()
                    .forEach { saved += FileSaver.moveToDownloads(app, it, it.parentFile?.relativeToOrNull(tempDir)?.path) }
            } catch (e: Exception) {
                // The file stays in the temp folder and is tried again at the next save.
                saveError = "Could not save to Download/: ${describe(e)}"
            }
        }

        try {
            val request = YoutubeDLRequest(job.url).apply {
                addCommands(job.options)
                addOption("-o", "${tempDir.absolutePath}/${job.output}")
                // Give the file today's date, so it shows up at the top of the gallery.
                addOption("--no-mtime")
            }
            var error: String? = null
            var canceled = job.cancelling
            val versionBefore = Engine.version(app)
            var retried = false
            // Set when the nightly engine is tried: the stable version that could not do it.
            var failedStable: String? = null
            var triedNightly = false
            while (!canceled) {
                error = null
                try {
                    YoutubeDL.execute(request, job.id) { progress, eta, line ->
                        // "Downloading item 4 of 9": videos 1 to 3 are done, so save them now.
                        // yt-dlp simply waits for this before it starts on the next video.
                        if (job.keepFinished && !job.cancelling && ITEM.containsMatchIn(line.trim())) saveFinished()
                        onLine(app, job, progress, eta, line)
                    }
                } catch (e: YoutubeDL.CanceledException) {
                    canceled = true
                } catch (e: YoutubeDLException) {
                    if (job.cancelling) canceled = true else error = shortError(e.message)
                } catch (e: Throwable) {
                    // Still report what was already saved.
                    error = describe(e)
                }

                // The site refused, or yt-dlp no longer understands it: a newer engine usually
                // fixes that, so update and try again. First the stable one; if that is already
                // installed or doesn't help either, the nightly one, once.
                val saidNo = error
                if (canceled || saidNo == null || !isRefusal(saidNo) || triedNightly) break
                if (synchronized(saveLock) { saved.isNotEmpty() }) break // part of a playlist is saved; don't start over
                note(app, job, "Updating the Engine and trying again…")
                var updated = false
                if (!retried) updated = runCatching { Engine.updateStable(app) }.getOrDefault(false)
                if (!updated) {
                    triedNightly = true
                    failedStable = Engine.version(app)
                    updated = runCatching { Engine.updateNightly(app) }.getOrDefault(false)
                }
                if (job.cancelling) {
                    canceled = true
                    break
                }
                if (!updated) break // nothing newer to try with
                retried = true
                tempDir.deleteRecursively()
                tempDir.mkdirs()
                note(app, job, "Trying again with the updated Engine…")
            }
            job.note = ""

            val succeeded = error == null && !canceled
            // What is still in the temp folder now:
            //  - success: the single video, or the playlist's last one.
            //  - a playlist where some videos failed: the last one, complete. Save it.
            //  - a cancelled playlist: only the video that was being worked on, which may be
            //    half-made (an MP3 partly converted). Drop it; the earlier ones are saved already.
            if (succeeded || (job.keepFinished && !canceled)) saveFinished()
            val files = synchronized(saveLock) { saved.toList() }
            if (error == null && !canceled) {
                error = saveError ?: if (files.isEmpty()) "The Engine finished but produced no file" else null
            }
            // The nightly engine did what stable couldn't: stay on it until a newer stable is out.
            if (succeeded && triedNightly) failedStable?.let { Engine.keepNightly(app, it) }
            val versionNow = Engine.version(app)
            return mapOf(
                "files" to files,
                "error" to error,
                "canceled" to canceled,
                "retried" to retried,
                "version" to versionNow.takeIf { it != versionBefore },
            )
        } finally {
            // Whatever happened, nothing is left behind in the app's storage.
            tempDir.deleteRecursively()
        }
    }

    // --- Video on the phone -> MP3 ----------------------------------------------------------

    /** The ffmpeg that is converting right now, so Cancel can stop it. */
    @Volatile private var converter: Process? = null

    /**
     * Makes an MP3 from a video the user picked on the phone. Nothing is downloaded: the
     * video is copied into the temp folder (ffmpeg can't read Android's content links),
     * the engine's own ffmpeg pulls the sound out, and the MP3 is cut into Download/.
     */
    private fun convert(app: Context, job: Job, source: Uri): Map<String, Any?> {
        Engine.ensureInit(app)
        val tempDir = File(Engine.tempRoot(app), job.id)
        tempDir.deleteRecursively()
        tempDir.mkdirs()
        fun result(files: List<String>, error: String?, canceled: Boolean) =
            mapOf("files" to files, "error" to error, "canceled" to canceled, "retried" to false, "version" to null)
        try {
            // "My holiday.mp4" -> "My holiday"; nothing a file name can't hold.
            val name = job.url.substringBeforeLast('.').replace(Regex("""[\\/:*?"<>|\p{Cntrl}]"""), " ").trim()
                .take(120).ifBlank { "Audio" }
            job.title = name
            status(app, job, "Getting the video ready…", -1f, -1L)

            val input = File(tempDir, "input." + job.url.substringAfterLast('.', "mp4").filter { it.isLetterOrDigit() }.take(5).ifBlank { "mp4" })
            val opened = app.contentResolver.openInputStream(source)
                ?: return result(emptyList(), "Could not open that video", false)
            opened.use { from ->
                input.outputStream().use { to ->
                    val buffer = ByteArray(1 shl 20)
                    while (true) {
                        if (job.cancelling) return result(emptyList(), null, true)
                        val n = from.read(buffer)
                        if (n < 0) break
                        to.write(buffer, 0, n)
                    }
                }
            }

            var durationMs = 0L
            val info = MediaMetadataRetriever()
            try {
                info.setDataSource(input.absolutePath)
                if (info.extractMetadata(MediaMetadataRetriever.METADATA_KEY_HAS_AUDIO) != "yes") {
                    return result(emptyList(), "This video has no sound", false)
                }
                durationMs = info.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull() ?: 0L
            } catch (e: Exception) {
                // Android can't read it; ffmpeg knows more formats, so let it try.
            } finally {
                runCatching { info.release() }
            }

            val outDir = File(tempDir, "out").apply { mkdirs() }
            val output = File(outDir, "$name.mp3")
            // The same ffmpeg and library folders the engine uses (see the library's YoutubeDL.init).
            val packages = File(app.noBackupFilesDir, "youtubedl-android/packages")
            val process = ProcessBuilder(
                File(app.applicationInfo.nativeLibraryDir, "libffmpeg.so").absolutePath,
                "-hide_banner", "-nostdin", "-y",
                "-i", input.absolutePath,
                "-vn", "-map", "0:a:0",
                "-c:a", "libmp3lame", "-q:a", "0", // the best MP3 quality, as for downloads
                "-map_metadata", "0",
                output.absolutePath,
            ).redirectErrorStream(true).apply {
                environment()["LD_LIBRARY_PATH"] =
                    listOf("python", "ffmpeg", "aria2c").joinToString(":") { File(packages, "$it/usr/lib").absolutePath }
                environment()["TMPDIR"] = tempDir.absolutePath
            }.start()
            converter = process
            status(app, job, "Converting to MP3…", if (durationMs > 0) 0f else -1f, -1L)

            // ffmpeg reports like "size=… time=00:01:23.45 bitrate=… speed=12.3x", several times a second.
            var lastLine = ""
            // Cancel kills ffmpeg, which ends this reading with an error; that is not a failure.
            runCatching { process.inputStream.bufferedReader().forEachLine { line ->
                val text = line.trim()
                if (text.isEmpty()) return@forEachLine
                val time = FFMPEG_TIME.find(text)
                if (time == null) {
                    lastLine = text
                } else if (durationMs > 0) {
                    val (h, m, s) = time.destructured
                    val doneMs = ((h.toLong() * 60 + m.toLong()) * 60 * 1000 + (s.toDouble() * 1000).toLong())
                    val speed = FFMPEG_SPEED.find(text)?.groupValues?.get(1)?.toDoubleOrNull() ?: 0.0
                    val left = if (speed > 0) ((durationMs - doneMs) / 1000.0 / speed).toLong().coerceAtLeast(0) else -1L
                    status(app, job, "Converting to MP3…", (doneMs * 100f / durationMs).coerceIn(0f, 100f), left, force = false)
                }
            } }
            if (job.cancelling) {
                stop(process)
                return result(emptyList(), null, true)
            }
            val exit = process.waitFor()
            converter = null

            if (job.cancelling) return result(emptyList(), null, true)
            if (exit != 0 || !output.isFile || output.length() == 0L) {
                return result(emptyList(), "Could not convert this video: ${lastLine.ifBlank { "ffmpeg stopped ($exit)" }}", false)
            }
            return result(listOf(FileSaver.moveToDownloads(app, output, null)), null, false)
        } finally {
            converter?.let { stop(it) }
            converter = null
            // Whatever happened, nothing is left behind in the app's storage.
            tempDir.deleteRecursively()
        }
    }

    /**
     * Stops ffmpeg for good. A polite stop isn't enough: once nobody reads its output any
     * more, ffmpeg hangs on its next line and never exits (seen on the emulator).
     */
    private fun stop(process: Process) {
        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O) process.destroyForcibly() else process.destroy()
        runCatching { process.inputStream.close() }
    }

    /** A conversion's progress for the screen and the notification. */
    private fun status(app: Context, job: Job, text: String, percent: Float, eta: Long, force: Boolean = true) {
        job.note = if (percent < 0) text else ""
        job.percent = percent
        job.eta = eta
        job.lastLine = "[app] $text"
        DownloadService.update(app, job, force = force)
        val event = job.progressEvent()
        main.post { listener?.onEvent(event) }
    }

    /** Tells the screen and the notification what the app itself is doing between attempts. */
    private fun note(app: Context, job: Job, text: String) {
        job.note = text
        job.title = ""
        job.percent = -1f
        job.eta = -1L
        job.lastLine = "[app] $text"
        DownloadService.update(app, job, force = true)
        val event = job.progressEvent()
        main.post { listener?.onEvent(event) }
    }

    /**
     * Errors that a newer yt-dlp usually fixes: the site turned the request away (403), or
     * yt-dlp could no longer read the page and asks for the latest version.
     */
    private fun isRefusal(error: String) = REFUSAL.containsMatchIn(error)

    private fun onLine(app: Context, job: Job, progress: Float, eta: Long, line: String) {
        val text = line.trim()
        var changed = job.note.isNotEmpty()
        job.note = ""
        val item = ITEM.find(text)
        val destination = DESTINATION.find(text)
        if (item != null) {
            // The next video of a playlist: start its numbers from scratch.
            job.item = item.groupValues[1].toInt()
            job.itemCount = item.groupValues[2].toInt()
            job.title = ""
            job.percent = -1f
            job.eta = -1L
            changed = true
        } else if (destination != null) {
            // A new file starts (a video usually has two: picture, then sound).
            job.title = titleFromPath(destination.groupValues[1])
            job.percent = 0f
            job.eta = -1L
            changed = true
        } else if (PERCENT.containsMatchIn(text)) {
            // The library repeats its last numbers on every line, so only trust
            // them on lines that really carry a percentage.
            if (progress >= 0) job.percent = progress
            if (eta >= 0) job.eta = eta
        }
        job.lastLine = text
        DownloadService.update(app, job, force = changed)
        val event = job.progressEvent()
        main.post { listener?.onEvent(event) }
    }

    /**
     * Pieces yt-dlp leaves while working: partial downloads, the separate video/audio
     * streams before merging (Title.f137.mp4), temp files and thumbnails before embedding.
     */
    private fun isUnfinished(f: File): Boolean {
        val n = f.name.lowercase()
        return n.endsWith(".part") || n.endsWith(".ytdl") || n.contains(".part-frag") ||
            n.contains(".temp.") || UNMERGED.containsMatchIn(n) ||
            n.endsWith(".webp") || n.endsWith(".jpg") || n.endsWith(".png")
    }

    /** ".../123/My Video.f137.mp4" -> "My Video" */
    private fun titleFromPath(path: String): String =
        File(path).nameWithoutExtension
            .replace(Regex("""\.f\d+(-\d+)?$"""), "")
            .replaceFirst(Regex("""^\d{3} - """), "")

    /** yt-dlp's stderr is long; keep the last ERROR line, which is the useful one. */
    fun shortError(stderr: String?): String {
        val lines = stderr.orEmpty().lines().map { it.trim() }.filter { it.isNotEmpty() }
        return lines.lastOrNull { it.startsWith("ERROR:") }?.removePrefix("ERROR:")?.trim()
            ?: lines.lastOrNull()
            ?: "Download failed"
    }

    /** Wrapper errors (e.g. ExceptionInInitializerError) hide the cause; show the innermost one. */
    fun describe(e: Throwable): String {
        var root = e
        while (root.cause != null && root.cause !== root) root = root.cause!!
        val text = "${root.javaClass.simpleName}: ${root.message ?: ""}".trimEnd(' ', ':')
        return if (root === e) text else "${e.javaClass.simpleName} → $text"
    }

    private val UNMERGED = Regex("""\.f\d+(-\d+)?\.\w+$""")
    private val ITEM = Regex("""^\[download\] Downloading (?:item|video) (\d+) of (\d+)""")
    private val PERCENT = Regex("""^\[download\]\s+[\d.]+%""")
    private val FFMPEG_TIME = Regex("""time=(\d+):(\d+):(\d+(?:\.\d+)?)""")
    private val FFMPEG_SPEED = Regex("""speed=\s*([\d.]+)x""")
    private val REFUSAL = Regex(
        """HTTP Error 403|Unable to extract|extraction failed|please report this issue|on the latest version""",
        RegexOption.IGNORE_CASE,
    )
    private val DESTINATION = Regex("""^\[download\] Destination: (.+)$""")
}
