package co.nadim.videodownloader

import android.annotation.SuppressLint
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.net.wifi.WifiManager
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.os.SystemClock
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat

/**
 * Foreground service that keeps the app alive while DownloadRunner works, so a download
 * goes on with the app closed or the screen off. It owns the progress notification
 * (with a Cancel button) and holds a wake lock + Wi-Fi lock while running.
 *
 * Service calls happen on the main thread; DownloadRunner calls the companion helpers
 * from its worker thread.
 */
class DownloadService : Service() {

    private var wakeLock: PowerManager.WakeLock? = null
    private var wifiLock: WifiManager.WifiLock? = null
    private var lastStartId = 0

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        lastStartId = startId
        // Must always come first: Android crashes the app if startForegroundService()
        // isn't followed by startForeground(), even when there's nothing left to do.
        val job = DownloadRunner.current
        ServiceCompat.startForeground(
            this,
            ID_PROGRESS,
            progressNotification(this, job),
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC else 0,
        )
        instance = this
        if (job == null) {
            // The download already ended before the service got going.
            stopNow()
        } else {
            acquireLocks()
        }
        return START_NOT_STICKY
    }

    /** Android 15+: dataSync services get 6 hours a day; stop cleanly when that runs out. */
    override fun onTimeout(startId: Int, fgsType: Int) {
        DownloadRunner.cancel(this, null)
        stopNow(force = true)
    }

    private fun stopNow(force: Boolean = false) {
        // A new download may have started right after the last one ended.
        if (!force && DownloadRunner.current != null) return
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        // Only stops if no newer start came in (a new download right after the last one).
        stopSelfResult(lastStartId)
    }

    @SuppressLint("WakelockTimeout")
    private fun acquireLocks() {
        if (wakeLock == null) {
            wakeLock = (getSystemService(POWER_SERVICE) as PowerManager)
                .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "VideoDownloader:download")
                .apply { setReferenceCounted(false); acquire(6 * 60 * 60 * 1000L) }
        }
        if (wifiLock == null) {
            @Suppress("DEPRECATION")
            wifiLock = (applicationContext.getSystemService(WIFI_SERVICE) as WifiManager)
                .createWifiLock(WifiManager.WIFI_MODE_FULL_HIGH_PERF, "VideoDownloader:download")
                .apply { setReferenceCounted(false); acquire() }
        }
    }

    override fun onDestroy() {
        if (instance === this) instance = null
        wakeLock?.takeIf { it.isHeld }?.release()
        wifiLock?.takeIf { it.isHeld }?.release()
        wakeLock = null
        wifiLock = null
        super.onDestroy()
    }

    /** The notification's Cancel button. */
    class CancelReceiver : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            DownloadRunner.cancel(context, null)
        }
    }

    companion object {
        private const val CHANNEL_PROGRESS = "downloads"
        private const val CHANNEL_DONE = "finished"
        private const val ID_PROGRESS = 1

        @Volatile private var instance: DownloadService? = null
        @Volatile private var lastUpdate = 0L

        fun start(context: Context) {
            createChannels(context)
            lastUpdate = 0L
            ContextCompat.startForegroundService(context, Intent(context, DownloadService::class.java))
        }

        /** Refreshes the progress notification, at most once a second unless [force]. */
        fun update(context: Context, job: DownloadRunner.Job, force: Boolean = false) {
            val now = SystemClock.elapsedRealtime()
            if (!force && now - lastUpdate < 1000) return
            lastUpdate = now
            val service = instance ?: return
            if (DownloadRunner.current !== job) return
            notify(context, ID_PROGRESS, progressNotification(service, job))
        }

        /** Stops the service and, when the app isn't on screen, says how the download ended. */
        fun finish(context: Context, job: DownloadRunner.Job, result: Map<String, Any?>, notify: Boolean) {
            ContextCompat.getMainExecutor(context).execute { instance?.stopNow() }
            if (notify) notify(context, job.id.hashCode(), doneNotification(context, job, result))
        }

        @SuppressLint("MissingPermission") // Checked by areNotificationsEnabled().
        private fun notify(context: Context, id: Int, notification: Notification) {
            val nm = NotificationManagerCompat.from(context)
            if (nm.areNotificationsEnabled()) nm.notify(id, notification)
        }

        private fun createChannels(context: Context) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
            val nm = context.getSystemService(NotificationManager::class.java)
            nm.createNotificationChannel(
                NotificationChannel(CHANNEL_PROGRESS, "Downloads in progress", NotificationManager.IMPORTANCE_LOW)
                    .apply { setShowBadge(false) },
            )
            nm.createNotificationChannel(
                NotificationChannel(CHANNEL_DONE, "Finished downloads", NotificationManager.IMPORTANCE_DEFAULT),
            )
        }

        private fun openAppIntent(context: Context): PendingIntent? {
            val launch = context.packageManager.getLaunchIntentForPackage(context.packageName) ?: return null
            return PendingIntent.getActivity(
                context, 0, launch,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
        }

        private fun progressNotification(context: Context, job: DownloadRunner.Job?): Notification {
            val b = NotificationCompat.Builder(context, CHANNEL_PROGRESS)
                .setSmallIcon(android.R.drawable.stat_sys_download)
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setSilent(true)
                .setCategory(NotificationCompat.CATEGORY_PROGRESS)
                .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
                .setContentIntent(openAppIntent(context))
            if (job == null) return b.setContentTitle("Finishing…").build()

            val title = when {
                job.cancelling -> "Cancelling…"
                job.note.isNotEmpty() -> job.note
                job.title.isNotEmpty() -> job.title
                else -> "Starting download…"
            }
            val parts = buildList {
                if (job.itemCount > 0) add("Video ${job.item} of ${job.itemCount}")
                if (job.percent >= 0) add("${job.percent.toInt()}%")
                if (job.eta > 0) add("${formatEta(job.eta)} left")
            }
            val cancel = PendingIntent.getBroadcast(
                context, 0, Intent(context, CancelReceiver::class.java),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            b.setContentTitle(title)
                .setContentText(parts.joinToString("  ·  "))
                .setProgress(100, job.percent.coerceIn(0f, 100f).toInt(), job.percent < 0 || job.cancelling)
            if (!job.cancelling) b.addAction(0, "Cancel", cancel)
            return b.build()
        }

        private fun doneNotification(context: Context, job: DownloadRunner.Job, result: Map<String, Any?>): Notification {
            val files = (result["files"] as? List<*>).orEmpty().map { it.toString() }
            val error = result["error"] as String?
            val canceled = result["canceled"] == true
            val saved = when (files.size) {
                0 -> ""
                1 -> files[0].substringAfterLast('/')
                else -> "${files.size} files"
            }
            val (title, text) = when {
                canceled && files.isEmpty() -> "Download cancelled" to job.title
                canceled -> "Cancelled — kept $saved" to "In Download/${FileSaver.FOLDER_NAME}"
                error != null && files.isEmpty() -> "Download failed" to error
                error != null -> "Saved $saved, some failed" to error
                else -> "Saved" to saved
            }
            return NotificationCompat.Builder(context, CHANNEL_DONE)
                .setSmallIcon(if (error == null && !canceled) android.R.drawable.stat_sys_download_done else android.R.drawable.stat_notify_error)
                .setContentTitle(title)
                .setContentText(text)
                .setStyle(NotificationCompat.BigTextStyle().bigText(text))
                .setAutoCancel(true)
                .setContentIntent(openAppIntent(context))
                .build()
        }

        private fun formatEta(seconds: Long): String {
            val h = seconds / 3600
            val m = (seconds % 3600) / 60
            val s = seconds % 60
            return if (h > 0) "%d:%02d:%02d".format(h, m, s) else "%d:%02d".format(m, s)
        }
    }
}
