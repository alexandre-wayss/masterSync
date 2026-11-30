package com.nexus.mastersync.services

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.Ringtone
import android.media.RingtoneManager
import android.os.Handler
import android.os.Looper
import android.os.SystemClock

class DeviceActions(private val context: Context) {
    private val handler = Handler(Looper.getMainLooper())
    private val audio = context.getSystemService(AudioManager::class.java)
    private var ringtone: Ringtone? = null
    private var lastRing: Long? = null
    /** The alarm volume before ringing, put back when the ring stops. */
    private var savedAlarmVolume: Int? = null

    fun ring(): String {
        val now = SystemClock.elapsedRealtime()
        if (lastRing?.let { now - it < 12_000 } == true) return "Já há um toque recente no Android."
        return runCatching {
            stop()
            val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
            val tone = RingtoneManager.getRingtone(context, uri) ?: error("Toque indisponível")
            // The alarm stream plays in silent and vibrate mode; the ring stream is muted there.
            tone.audioAttributes = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ALARM)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            tone.isLooping = true
            loudAlarm()
            ringtone = tone
            lastRing = now
            tone.play()
            handler.postDelayed(::stop, 12_000)
            "Toque iniciado no Android."
        }.getOrElse {
            restoreAlarm()
            "O Android não conseguiu tocar o telefone."
        }
    }

    fun stop() {
        ringtone?.stop()
        ringtone = null
        handler.removeCallbacksAndMessages(null)
        restoreAlarm()
    }

    private fun loudAlarm() {
        val manager = audio ?: return
        runCatching {
            if (savedAlarmVolume == null) savedAlarmVolume = manager.getStreamVolume(AudioManager.STREAM_ALARM)
            manager.setStreamVolume(AudioManager.STREAM_ALARM, manager.getStreamMaxVolume(AudioManager.STREAM_ALARM), 0)
        }
    }

    private fun restoreAlarm() {
        val volume = savedAlarmVolume ?: return
        savedAlarmVolume = null
        runCatching { audio?.setStreamVolume(AudioManager.STREAM_ALARM, volume, 0) }
    }
}
