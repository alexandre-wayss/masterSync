package com.nexus.mastersync.services

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.os.Handler
import android.os.Looper
import android.os.SystemClock

/**
 * Notices a copy made while masterSync is in the background, the way KDE Connect does. Android refuses the clipboard to
 * apps without focus and writes that refusal to the system log; with READ_LOGS (granted once over ADB, from the Mac) the
 * app reads that line and can briefly bring up an invisible window to read the clipboard.
 *
 * Since Android 13 the system asks the user before an app reads the log, and only while the app is on screen, so the
 * reader starts when masterSync comes to the front and then keeps running in the background.
 */
class ClipboardLogWatcher(private val context: Context, private val denied: () -> Unit) {
    private val main = Handler(Looper.getMainLooper())
    @Volatile private var process: Process? = null
    private var lastSignal = 0L

    val permitted: Boolean
        get() = context.checkSelfPermission(Manifest.permission.READ_LOGS) == PackageManager.PERMISSION_GRANTED

    val running: Boolean get() = process?.isAlive == true

    /** Starts reading the log if allowed and not already reading. */
    fun ensureRunning() {
        if (running || !permitted) return
        val started = runCatching {
            // Only the clipboard service's errors, from now on.
            ProcessBuilder("logcat", "-T", "1", "-v", "brief", "ClipboardService:E", "*:S")
                .redirectErrorStream(true).start()
        }.getOrNull() ?: return
        process = started
        Thread({ read(started) }, "nexus-clipboard-log").apply { isDaemon = true }.start()
    }

    fun stop() {
        process?.destroy()
        process = null
    }

    private fun read(started: Process) {
        val marker = deniedLine(context.packageName)
        // "-T 1" repeats the newest old line first: skip what was already in the log when reading began.
        val since = SystemClock.elapsedRealtime() + 300
        runCatching {
            started.inputStream.bufferedReader().useLines { lines ->
                for (line in lines) {
                    if (process !== started) break
                    if (!line.contains(marker) || SystemClock.elapsedRealtime() < since) continue
                    main.post {
                        val now = SystemClock.elapsedRealtime()
                        // One copy wakes every listener at once; react once.
                        if (now - lastSignal > 700) {
                            lastSignal = now
                            denied()
                        }
                    }
                }
            }
        }
        if (process === started) process = null
    }

    companion object {
        /** The comma keeps "com.nexus.mastersync" from matching "com.nexus.mastersync.direct". */
        fun deniedLine(packageName: String) = "Denying clipboard access to $packageName,"
    }
}
