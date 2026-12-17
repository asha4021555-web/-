package com.nooralislam

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.ContentValues
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.provider.MediaStore
import java.io.BufferedInputStream
import java.io.InputStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicBoolean

class LiveStreamRecorderService : Service() {
    companion object {
        const val ACTION_START = "com.nooralislam.RECORD_START"
        const val ACTION_STOP = "com.nooralislam.RECORD_STOP"
        const val ACTION_STOP_ALL = "com.nooralislam.RECORD_STOP_ALL"
        private const val CHANNEL_ID = "noor_live_recordings"
        private const val NOTIFICATION_ID = 7401
        fun start(context: android.content.Context, id: String, title: String, url: String, isVideo: Boolean) {
            val intent = Intent(context, LiveStreamRecorderService::class.java).apply {
                action = ACTION_START
                putExtra("id", id)
                putExtra("title", title)
                putExtra("url", url)
                putExtra("isVideo", isVideo)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) context.startForegroundService(intent)
            else context.startService(intent)
        }
        fun stop(context: android.content.Context, id: String) {
            context.startService(Intent(context, LiveStreamRecorderService::class.java).apply {
                action = ACTION_STOP
                putExtra("id", id)
            })
        }
    }

    private data class Job(val stop: AtomicBoolean, val title: String, val thread: Thread)
    private val jobs = ConcurrentHashMap<String, Job>()
    private var wakeLock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(NotificationChannel(CHANNEL_ID, "تسجيلات البث المباشر", NotificationManager.IMPORTANCE_LOW))
        }
        val power = getSystemService(POWER_SERVICE) as PowerManager
        wakeLock = power.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "NoorAlIslam:LiveRecorder").apply { setReferenceCounted(false) }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START -> {
                val id = intent.getStringExtra("id") ?: return START_NOT_STICKY
                val title = intent.getStringExtra("title") ?: id
                val url = intent.getStringExtra("url") ?: return START_NOT_STICKY
                val isVideo = intent.getBooleanExtra("isVideo", false)
                if (!jobs.containsKey(id)) {
                    startForeground(NOTIFICATION_ID, notification())
                    if (jobs.isEmpty()) wakeLock?.acquire()
                    val stop = AtomicBoolean(false)
                    val thread = Thread {
                        try { record(url, title, isVideo, stop) }
                        catch (error: Exception) { android.util.Log.e("NoorRecorder", "Recording failed: $title", error) }
                        finally {
                            jobs.remove(id)
                            updateNotification()
                            if (jobs.isEmpty()) {
                                try { wakeLock?.release() } catch (_: Exception) {}
                                stopForeground(STOP_FOREGROUND_REMOVE)
                                stopSelf()
                            }
                        }
                    }
                    jobs[id] = Job(stop, title, thread)
                    thread.start()
                    updateNotification()
                }
            }
            ACTION_STOP -> {
                val id = intent.getStringExtra("id")
                if (id != null) jobs[id]?.stop?.set(true)
            }
            ACTION_STOP_ALL -> jobs.values.forEach { it.stop.set(true) }
        }
        return START_NOT_STICKY
    }

    private fun notification(): Notification {
        val stopIntent = PendingIntent.getService(this, 7402,
            Intent(this, LiveStreamRecorderService::class.java).setAction(ACTION_STOP_ALL),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
            Notification.Builder(this, CHANNEL_ID) else Notification.Builder(this)
        return builder.setSmallIcon(applicationInfo.icon)
            .setContentTitle("نور الإسلام — التسجيل يعمل")
            .setContentText(if (jobs.isEmpty()) "جارٍ تجهيز التسجيل" else "عدد التسجيلات النشطة: ${jobs.size}")
            .setOngoing(true)
            .addAction(android.R.drawable.ic_media_pause, "إيقاف كل التسجيلات", stopIntent)
            .build()
    }

    private fun updateNotification() {
        val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        manager.notify(NOTIFICATION_ID, notification())
    }

    private fun connection(url: String): HttpURLConnection {
        return (URL(url).openConnection() as HttpURLConnection).apply {
            connectTimeout = 20000
            readTimeout = 30000
            setRequestProperty("User-Agent", "NoorAlIslam/1.0")
            setRequestProperty("Icy-MetaData", "0")
            instanceFollowRedirects = true
        }
    }

    private fun readText(url: String): String {
        val c = connection(url)
        try {
            c.connect()
            if (c.responseCode !in 200..299) throw IllegalStateException("HTTP ${c.responseCode}")
            return c.inputStream.bufferedReader().use { it.readText() }
        } finally { c.disconnect() }
    }

    private fun resolve(base: String, path: String): String = java.net.URI(base).resolve(path).toString()

    private fun chooseMediaPlaylist(url: String): String {
        val text = readText(url)
        if (!text.contains("#EXT-X-STREAM-INF")) return url
        val lines = text.lines()
        var bestBandwidth = -1L
        var best = ""
        for (i in lines.indices) {
            if (lines[i].startsWith("#EXT-X-STREAM-INF")) {
                val bandwidth = Regex("BANDWIDTH=(\\d+)").find(lines[i])?.groupValues?.get(1)?.toLongOrNull() ?: 0L
                val candidate = lines.drop(i + 1).firstOrNull { it.isNotBlank() && !it.startsWith("#") } ?: continue
                if (bandwidth > bestBandwidth) {
                    bestBandwidth = bandwidth
                    best = resolve(url, candidate.trim())
                }
            }
        }
        if (best.isBlank()) throw IllegalStateException("No media playlist in HLS master")
        return best
    }

    private fun createOutput(title: String, isVideo: Boolean, extension: String, mime: String): Pair<java.io.OutputStream, Uri> {
        val safe = title.replace(Regex("[^\\p{L}\\p{N} _-]"), "").trim().ifBlank { "تسجيل بث" }
        val stamp = java.text.SimpleDateFormat("yyyy-MM-dd_HH-mm-ss", java.util.Locale.US).format(java.util.Date())
        val name = "${safe}_${stamp}.${extension}"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, name)
                put(MediaStore.MediaColumns.MIME_TYPE, mime)
                put(MediaStore.MediaColumns.RELATIVE_PATH, "Download/Noor Al-Islam")
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
            val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: throw IllegalStateException("Cannot create output file")
            val stream = contentResolver.openOutputStream(uri) ?: throw IllegalStateException("Cannot open output file")
            return Pair(stream, uri)
        }
        val dir = getExternalFilesDir(android.os.Environment.DIRECTORY_DOWNLOADS) ?: filesDir
        dir.mkdirs()
        val file = java.io.File(dir, name)
        return Pair(file.outputStream(), Uri.fromFile(file))
    }

    private fun finishOutput(uri: Uri) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            contentResolver.update(uri, ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }, null, null)
        }
    }

    private fun downloadTo(url: String, output: java.io.OutputStream) {
        val c = connection(url)
        try {
            c.connect()
            if (c.responseCode !in 200..299) throw IllegalStateException("Segment HTTP " + c.responseCode)
            c.inputStream.use { it.copyTo(output) }
        } finally { c.disconnect() }
    }

    private fun record(url: String, title: String, isVideo: Boolean, stop: AtomicBoolean) {
        var current = url
        var first = connection(current)
        first.connect()
        val type = (first.contentType ?: "").lowercase()
        val isHls = type.contains("mpegurl") || current.contains(".m3u8", true) || first.inputStream.let { input ->
            val bytes = ByteArray(7)
            val n = input.read(bytes)
            first.disconnect()
            n >= 7 && String(bytes, 0, n).startsWith("#EXTM3U")
        }
        if (isHls) {
            first.disconnect()
            current = chooseMediaPlaylist(url)
            val initial = readText(current)
            if (initial.contains("#EXT-X-KEY") && !initial.contains("METHOD=NONE")) throw IllegalStateException("Encrypted HLS stream is not supported for direct recording")
            val fragmentedMp4 = initial.contains("#EXT-X-MAP")
            val extension = if (fragmentedMp4) "mp4" else "ts"
            val mime = if (fragmentedMp4) "video/mp4" else "video/mp2t"
            val (output, uri) = createOutput(title, isVideo, extension, mime)
            output.use { out ->
                val seen = LinkedHashSet<String>()
                var mapWritten = false
                var playlist = initial
                while (!stop.get()) {
                    if (!mapWritten) {
                        val mapLine = playlist.lines().firstOrNull { it.startsWith("#EXT-X-MAP:") }
                        if (mapLine != null) {
                            val mapUri = Regex("URI=\"([^\"]+)\"").find(mapLine)?.groupValues?.get(1)
                                ?: throw IllegalStateException("Invalid HLS initialization segment")
                            downloadTo(resolve(current, mapUri), out)
                        }
                        mapWritten = true
                    }
                    var mediaSequence = 0L
                    for (line in playlist.lines()) {
                        if (line.startsWith("#EXT-X-MEDIA-SEQUENCE:")) mediaSequence = line.substringAfter(":").trim().toLongOrNull() ?: 0L
                    }
                    var index = 0L
                    for (line in playlist.lines()) {
                        val item = line.trim()
                        if (item.isEmpty() || item.startsWith("#")) continue
                        val segment = resolve(current, item)
                        val key = "${mediaSequence + index}:${segment}"
                        if (seen.add(key)) {
                            downloadTo(segment, out)
                            out.flush()
                        }
                        index++
                    }
                    if (stop.get()) break
                    try { Thread.sleep(2500) } catch (_: InterruptedException) { break }
                    playlist = readText(current)
                    if (playlist.contains("#EXT-X-KEY") && !playlist.contains("METHOD=NONE")) throw IllegalStateException("Encrypted HLS stream is not supported")
                }
            }
            finishOutput(uri)
        } else {
            val mime = type.substringBefore(";").ifBlank { "audio/mpeg" }
            val extension = when {
                mime.contains("aac") -> "aac"
                mime.contains("ogg") -> "ogg"
                mime.contains("mp4") -> if (isVideo) "mp4" else "m4a"
                mime.contains("mpeg") || mime.contains("mp3") -> "mp3"
                else -> if (isVideo) "mp4" else "audio"
            }
            val (output, uri) = createOutput(title, isVideo, extension, mime)
            output.use { out ->
                val c = connection(url)
                try {
                    c.connect()
                    if (c.responseCode !in 200..299) throw IllegalStateException("Stream HTTP ${c.responseCode}")
                    val input: InputStream = BufferedInputStream(c.inputStream)
                    val buffer = ByteArray(32768)
                    while (!stop.get()) {
                        val count = input.read(buffer)
                        if (count < 0) break
                        out.write(buffer, 0, count)
                    }
                    out.flush()
                } finally { c.disconnect() }
            }
            finishOutput(uri)
        }
    }

    override fun onDestroy() {
        jobs.values.forEach { it.stop.set(true); it.thread.interrupt() }
        try { wakeLock?.release() } catch (_: Exception) {}
        super.onDestroy()
    }
}
