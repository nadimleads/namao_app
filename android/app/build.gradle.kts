import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.file.Files
import java.nio.file.StandardCopyOption
import java.util.Properties
import java.util.zip.Inflater
import java.util.zip.ZipFile

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Our own release key (step 6). android/key.properties and the .jks file are git-ignored;
// without them the build falls back to the debug key, which is fine for dev builds only.
val keyProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}
val hasReleaseKey = keyProperties.getProperty("storeFile") != null

android {
    namespace = "co.nadim.videodownloader"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "co.nadim.videodownloader"
        // youtubedl-android needs Android 7.0 (API 24) or newer.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // CPU type: build with `flutter build apk --split-per-abi --target-platform android-arm64`
        // to get a 64-bit-ARM-only APK (Flutter ignores ndk.abiFilters set here).
    }

    androidResources {
        // The app is in English only. This drops the other languages' texts that come along
        // with the AndroidX libraries.
        localeFilters += listOf("en")
    }

    packaging {
        jniLibs {
            // yt-dlp's Python, ffmpeg and QuickJS are shipped as .so files that the
            // library unzips and runs, so they must be extracted on install.
            useLegacyPackaging = true
            // These are zip archives named .so; there is nothing to strip.
            keepDebugSymbols += listOf("**/libpython.zip.so", "**/libffmpeg.zip.so")
        }
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                storeFile = rootProject.file(keyProperties.getProperty("storeFile"))
                storePassword = keyProperties.getProperty("storePassword")
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = keyProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (hasReleaseKey) "release" else "debug")
            // R8 removes unused code and resources (about 2.5 MB). youtubedl-android ships no
            // keep rules, and without ours in proguard-rules.pro the app crashes on start
            // (ExceptionInInitializerError, v1). Flutter's Gradle plugin adds that file and its
            // own rules to the release build by itself.
            isMinifyEnabled = true
            isShrinkResources = true
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    val ytdlVersion = "0.18.1"
    implementation("io.github.junkfood02.youtubedl-android:library:$ytdlVersion")
    implementation("io.github.junkfood02.youtubedl-android:ffmpeg:$ytdlVersion")
    // Notifications and the foreground service (step 3).
    implementation("androidx.core:core-ktx:1.13.1")
}

flutter {
    source = "../.."
}

// --- A smaller engine -----------------------------------------------------------------
//
// Right after Android's build has gathered the native libraries, drop the files in the
// engine's two bundles that nothing on a phone can use (about 7 MB of the APK). The same
// happens in debug builds, so what is tested every day is what ships.
tasks.named { it.startsWith("merge") && it.endsWith("NativeLibs") }.configureEach {
    doLast {
        outputs.files.forEach { EngineSlimmer.slimTree(it) { line -> logger.lifecycle(line) } }
    }
}

/**
 * youtubedl-android ships Python and ffmpeg as zip files named libpython.zip.so and
 * libffmpeg.zip.so, which it unpacks on the phone. They hold complete Termux packages, so a
 * good part is dead weight:
 *  - ffmpeg bundle: libraries that neither the ffmpeg nor the ffprobe program can load. This is
 *    worked out from the list of needed libraries stored in each program and library, so it
 *    stays right when the engine is updated. Also files that are only for C compilers.
 *  - Python bundle: the fixed list in [pythonDead].
 *
 * The zips are rewritten without those entries. Everything kept is copied byte for byte, so
 * links and file permissions stay as they were. If anything looks unexpected, or a kept
 * library needs a dropped one, the zip is left exactly as it was: the APK is then bigger,
 * never broken. (The library unpacks a bundle again whenever its size changes.)
 */
object EngineSlimmer {
    private const val PYTHON_ZIP = "libpython.zip.so"
    private const val FFMPEG_ZIP = "libffmpeg.zip.so"
    private val ffmpegPrograms = listOf("libffmpeg.so", "libffprobe.so")
    private const val LIB = "usr/lib/"

    private val pythonDead = listOf(
        // QuickJS as a library for C compilers. The app runs the libqjs.so program instead.
        """usr/lib/quickjs/.*""",
        // Python's own self-test helpers, and the 2to3 code converter.
        """usr/lib/python3\.\d+/lib-dynload/(_test\w*|_ctypes_test|_xxtestfuzz|xxlimited\w*|xxsubtype)\..*""",
        """usr/lib/python3\.\d+/lib2to3/.*""",
        // Terminal screens, line editing and gdbm databases. Python on Windows has none of
        // these, so yt-dlp can't depend on them.
        """usr/lib/lib(ncurses|ncursesw|curses|tinfo|tic|termcap|form|formw|menu|menuw|panel|panelw|readline|history|gdbm|gdbm_compat)\.so.*""",
        """usr/lib/python3\.\d+/lib-dynload/(_curses|_curses_panel|readline|_gdbm|_dbm)\..*""",
        """usr/lib/python3\.\d+/curses/.*""",
        """usr/etc/inputrc""",
        // SQLite. yt-dlp only uses it to read a desktop browser's cookies, and is written to
        // work without it.
        """usr/lib/libsqlite3\.so.*""",
        """usr/lib/python3\.\d+/lib-dynload/_sqlite3\..*""",
        """usr/lib/python3\.\d+/sqlite3/.*""",
    ).map(::Regex)

    /** Static libraries, headers and the like: only a C compiler reads these. */
    private val compilerFile = Regex(""".*\.(a|la|h|pc|typelib)""")

    /** [out] is what Android's merge task wrote; it holds one lib/<CPU type>/ folder per CPU type. */
    fun slimTree(out: File, log: (String) -> Unit) {
        val bundles = out.walkTopDown().filter { it.isFile && (it.name == PYTHON_ZIP || it.name == FFMPEG_ZIP) }.toList()
        for (bundle in bundles) {
            val label = "${bundle.parentFile.name}/${bundle.name}"
            try {
                val before = bundle.length()
                val dropped = slim(bundle)
                if (dropped > 0) {
                    log("Slim engine: $label ${mb(before)} -> ${mb(bundle.length())} MB ($dropped unused entries dropped)")
                }
            } catch (e: Exception) {
                log("Slim engine: left $label as it was: ${e.message}")
            }
        }
    }

    private fun mb(bytes: Long) = "%.1f".format(bytes / 1_000_000.0)

    /** Returns how many entries were dropped; 0 when there was nothing to drop (also on a second run). */
    private fun slim(bundle: File): Int {
        val zip = Zip(bundle.readBytes())
        val dead = if (bundle.name == PYTHON_ZIP) {
            zip.entries.filter { e -> pythonDead.any { it.matches(e.name) } }.map { it.name }.toSet()
        } else {
            ffmpegDead(zip, bundle.parentFile)
        }
        if (dead.isEmpty()) return 0
        checkNothingKeptNeeds(zip, dead)

        val slimmed = File(bundle.path + ".slim")
        try {
            slimmed.writeBytes(zip.without(dead))
            checkReadable(slimmed, zip.entries.count { it.name !in dead })
            Files.move(slimmed.toPath(), bundle.toPath(), StandardCopyOption.REPLACE_EXISTING)
        } finally {
            slimmed.delete()
        }
        return dead.size
    }

    /** The entries of the ffmpeg bundle that the two ffmpeg programs can never load. */
    private fun ffmpegDead(zip: Zip, abiDir: File): Set<String> {
        fun inLibDir(e: Entry) = !e.isDir && e.name.startsWith(LIB) && e.name.indexOf('/', LIB.length) < 0

        // What Android's linker can find by name: the files and links directly in usr/lib.
        val findable = HashMap<String, Entry>()
        for (e in zip.entries) if (inLibDir(e)) findable[e.name.substring(LIB.length)] = e
        for (e in zip.entries) {
            if (inLibDir(e) && !e.isLink) zip.elf(e)?.soname?.let { findable.putIfAbsent(it, e) }
        }

        // Start from what the programs ask for, and follow what each library asks for in turn.
        val keep = HashSet<Entry>()
        val queue = ArrayDeque<String>()
        for (name in ffmpegPrograms) {
            val program = File(abiDir, name)
            require(program.isFile) { "$name is missing" }
            queue += requireNotNull(elfInfo(program.readBytes())) { "$name is not a program" }.needed
        }
        // Libraries in sub-folders are plug-ins, loaded by other means. They are always kept,
        // so whatever they ask for is kept too.
        for (e in zip.entries) {
            if (!e.isDir && !e.isLink && !inLibDir(e)) zip.elf(e)?.let { queue += it.needed }
        }
        while (queue.isNotEmpty()) {
            // Not in this bundle: it comes from Python's bundle or from Android itself.
            val found = findable[queue.removeFirst()] ?: continue
            val chain = zip.follow(found)
            val isNew = keep.add(chain.last())
            keep += chain
            if (isNew) zip.elf(chain.last())?.let { queue += it.needed }
        }

        val dead = HashSet<String>()
        for (e in zip.entries) {
            if (e.isDir || e.isLink || e in keep) continue
            if (compilerFile.matches(e.name) || (inLibDir(e) && zip.elf(e) != null)) dead += e.name
        }
        // A link to a dropped file would point at nothing.
        for (e in zip.entries) if (e.isLink && zip.follow(e).last().name in dead) dead += e.name
        return dead
    }

    /** Refuses a drop list that would leave a kept program or library asking for a dropped one. */
    private fun checkNothingKeptNeeds(zip: Zip, dead: Set<String>) {
        for (e in zip.entries) {
            if (e.isDir || e.isLink || e.name in dead) continue
            for (need in zip.elf(e)?.needed.orEmpty()) {
                val found = zip.byName[LIB + need] ?: continue
                val broken = zip.follow(found).firstOrNull { it.name in dead }
                require(broken == null) { "${e.name} needs ${broken?.name}" }
            }
        }
    }

    /** Reads the new zip from start to end the way the phone will, to be sure it is sound. */
    private fun checkReadable(file: File, expectedEntries: Int) {
        ZipFile(file).use { z ->
            val all = z.entries().toList()
            require(all.size == expectedEntries) { "the rewritten zip lists ${all.size} entries, expected $expectedEntries" }
            val buffer = ByteArray(1 shl 16)
            for (e in all) {
                if (e.isDirectory) continue
                var total = 0L
                z.getInputStream(e).use { s ->
                    while (true) {
                        val n = s.read(buffer)
                        if (n < 0) break
                        total += n
                    }
                }
                require(total == e.size) { "${e.name} is damaged in the rewritten zip" }
            }
        }
    }

    // --- Reading programs and libraries (ELF files) -----------------------------------

    class ElfInfo(val soname: String?, val needed: List<String>)

    /** The libraries [b] asks the linker for, and its own name. Null if [b] isn't a program or library. */
    fun elfInfo(b: ByteArray): ElfInfo? {
        if (b.size < 64 || b[0] != 0x7F.toByte() || b[1] != 'E'.code.toByte() || b[2] != 'L'.code.toByte() || b[3] != 'F'.code.toByte()) return null
        if (b[5].toInt() != 1) return null // Every Android CPU is little-endian.
        val wide = b[4].toInt() == 2 // 64-bit
        val buf = ByteBuffer.wrap(b).order(ByteOrder.LITTLE_ENDIAN)
        fun u32(at: Int) = buf.getInt(at).toLong() and 0xFFFFFFFFL
        fun u16(at: Int) = buf.getShort(at).toInt() and 0xFFFF
        fun word(at: Int) = if (wide) buf.getLong(at) else u32(at)
        return try {
            val headers = word(if (wide) 0x20 else 0x1C).toInt()
            val headerSize = u16(if (wide) 0x36 else 0x2A)
            val headerCount = u16(if (wide) 0x38 else 0x2C)
            // Where each part of the file sits in memory, to turn addresses into file positions.
            val loads = ArrayList<LongArray>()
            var dynamic: LongArray? = null
            for (i in 0 until headerCount) {
                val h = headers + i * headerSize
                val type = buf.getInt(h)
                val offset = word(h + if (wide) 8 else 4)
                val address = word(h + if (wide) 16 else 8)
                val size = word(h + if (wide) 32 else 16)
                if (type == 1) loads += longArrayOf(address, offset, size)
                if (type == 2) dynamic = longArrayOf(offset, size)
            }
            if (dynamic == null) return ElfInfo(null, emptyList())
            fun position(address: Long): Int {
                val load = loads.first { address >= it[0] && address < it[0] + it[2] }
                return (address - load[0] + load[1]).toInt()
            }
            val entrySize = if (wide) 16 else 8
            val tags = ArrayList<LongArray>()
            var at = dynamic[0].toInt()
            val end = at + dynamic[1].toInt()
            while (at + entrySize <= end) {
                val tag = if (wide) buf.getLong(at) else buf.getInt(at).toLong()
                if (tag == 0L) break
                tags += longArrayOf(tag, word(at + entrySize / 2))
                at += entrySize
            }
            val strings = position(tags.first { it[0] == 5L }[1])
            fun text(offset: Long): String {
                val start = strings + offset.toInt()
                var stop = start
                while (b[stop].toInt() != 0) stop++
                return String(b, start, stop - start, Charsets.UTF_8)
            }
            ElfInfo(
                soname = tags.firstOrNull { it[0] == 14L }?.let { text(it[1]) },
                needed = tags.filter { it[0] == 1L }.map { text(it[1]) },
            )
        } catch (e: RuntimeException) {
            null // Not something we can read: treated as "not a library", which means it is kept.
        }
    }

    // --- Reading and rewriting a zip without touching what is kept --------------------

    class Entry(
        val name: String,
        /** This entry's record in the list at the end of the zip. */
        val listStart: Int,
        val listLength: Int,
        /** Where the entry's own header and data start. */
        val dataStart: Int,
        val method: Int,
        val packedSize: Int,
        val size: Int,
        val unixMode: Int,
    ) {
        var dataEnd = 0
        val isDir get() = name.endsWith("/")
        val isLink get() = unixMode and 0xF000 == 0xA000
    }

    class Zip(private val bytes: ByteArray) {
        val entries: List<Entry>
        val byName: Map<String, Entry>
        private val tail: Int
        private val elfCache = HashMap<Entry, ElfInfo?>()

        private fun u16(at: Int) = (bytes[at].toInt() and 0xFF) or ((bytes[at + 1].toInt() and 0xFF) shl 8)
        private fun u32(at: Int) = u16(at).toLong() or (u16(at + 2).toLong() shl 16)

        init {
            // The zip ends with a 22-byte record (plus an optional comment) that says where
            // the list of entries is.
            var p = bytes.size - 22
            while (p >= 0 && !(u32(p) == 0x06054b50L && p + 22 + u16(p + 20) == bytes.size)) p--
            require(p >= 0) { "not a zip file" }
            tail = p
            val count = u16(p + 10)
            val listStart = u32(p + 16)
            require(count != 0xFFFF && listStart != 0xFFFFFFFFL) { "zip64 files are not handled" }

            val list = ArrayList<Entry>(count)
            var q = listStart.toInt()
            repeat(count) {
                require(u32(q) == 0x02014b50L) { "unexpected zip layout" }
                val nameLength = u16(q + 28)
                val length = 46 + nameLength + u16(q + 30) + u16(q + 32)
                list += Entry(
                    name = String(bytes, q + 46, nameLength, Charsets.UTF_8),
                    listStart = q,
                    listLength = length,
                    dataStart = u32(q + 42).toInt(),
                    method = u16(q + 10),
                    packedSize = u32(q + 20).toInt(),
                    size = u32(q + 24).toInt(),
                    unixMode = (u32(q + 38) ushr 16).toInt(),
                )
                q += length
            }
            require(q == tail) { "unexpected zip layout" }

            // Each entry's bytes run up to where the next one starts.
            val inOrder = list.sortedBy { it.dataStart }
            require(inOrder.isEmpty() || inOrder.first().dataStart == 0) { "unexpected zip layout" }
            for (i in inOrder.indices) {
                val e = inOrder[i]
                e.dataEnd = if (i + 1 < inOrder.size) inOrder[i + 1].dataStart else listStart.toInt()
                require(e.dataEnd > e.dataStart && u32(e.dataStart) == 0x04034b50L) { "unexpected zip layout" }
            }
            entries = list
            byName = list.associateBy { it.name }
        }

        fun read(e: Entry): ByteArray {
            val start = e.dataStart + 30 + u16(e.dataStart + 26) + u16(e.dataStart + 28)
            if (e.method == 0) return bytes.copyOfRange(start, start + e.size)
            require(e.method == 8) { "${e.name} is packed in an unknown way" }
            val inflater = Inflater(true)
            try {
                inflater.setInput(bytes, start, minOf(e.packedSize + 1, bytes.size - start))
                val out = ByteArray(e.size)
                var done = 0
                while (done < out.size) {
                    val n = inflater.inflate(out, done, out.size - done)
                    if (n == 0 && (inflater.finished() || inflater.needsInput())) break
                    done += n
                }
                require(done == out.size) { "${e.name} could not be read" }
                return out
            } finally {
                inflater.end()
            }
        }

        fun elf(e: Entry): ElfInfo? = elfCache.getOrPut(e) { elfInfo(read(e)) }

        /** [e], then what it links to, and so on. Ends at a real file, or at a link that leads out of the zip. */
        fun follow(e: Entry): List<Entry> {
            val chain = ArrayList<Entry>()
            var current: Entry? = e
            while (current != null && current !in chain && chain.size < 16) {
                chain += current
                if (!current.isLink) break
                val target = String(read(current), Charsets.UTF_8)
                current = if (target.startsWith("/")) null else byName[resolve(current.name, target)]
            }
            return chain
        }

        /** "usr/lib/libz.so" + "libz.so.1.3.1" = "usr/lib/libz.so.1.3.1"; also handles "..". */
        private fun resolve(link: String, target: String): String {
            val parts = ArrayList(link.split('/').dropLast(1))
            for (part in target.split('/')) {
                when (part) {
                    "", "." -> {}
                    ".." -> if (parts.isNotEmpty()) parts.removeAt(parts.size - 1)
                    else -> parts += part
                }
            }
            return parts.joinToString("/")
        }

        /** The same zip without the entries named in [dead]. */
        fun without(dead: Set<String>): ByteArray {
            val kept = entries.filter { it.name !in dead }
            val out = ByteArrayOutputStream(bytes.size)
            val movedTo = HashMap<Entry, Int>()
            for (e in kept.sortedBy { it.dataStart }) {
                movedTo[e] = out.size()
                out.write(bytes, e.dataStart, e.dataEnd - e.dataStart)
            }
            val listStart = out.size()
            for (e in kept) {
                val record = bytes.copyOfRange(e.listStart, e.listStart + e.listLength)
                put32(record, 42, movedTo.getValue(e))
                out.write(record)
            }
            val end = bytes.copyOfRange(tail, bytes.size)
            put16(end, 8, kept.size)
            put16(end, 10, kept.size)
            put32(end, 12, out.size() - listStart)
            put32(end, 16, listStart)
            out.write(end)
            return out.toByteArray()
        }

        private fun put16(b: ByteArray, at: Int, value: Int) {
            b[at] = value.toByte()
            b[at + 1] = (value ushr 8).toByte()
        }

        private fun put32(b: ByteArray, at: Int, value: Int) {
            put16(b, at, value and 0xFFFF)
            put16(b, at + 2, value ushr 16)
        }
    }
}
