package com.nexus.mastersync.ui.sculpture

import kotlin.math.abs
import kotlin.math.exp
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

/** How much the sculpture moves. Same three levels as the macOS app. */
enum class SculptureAnimation(val key: String, val label: String, val amplitude: Float) {
    Full("full", "Completa", 1f), Gentle("gentle", "Suave", 0.36f), Off("off", "Desativada", 0f);

    /** Frames per second while the sculpture is doing something, and while it only drifts. Off draws once. */
    fun frameRate(active: Boolean): Int = when (this) {
        Full -> if (active) 60 else 30
        Gentle -> if (active) 30 else 20
        Off -> 0
    }

    fun respecting(reduceMotion: Boolean) = if (reduceMotion) Off else this

    /** Reduced motion wins; with the battery saver on, the full animation is toned down to the gentle one. */
    fun respecting(reduceMotion: Boolean, powerSave: Boolean) = when {
        reduceMotion -> Off
        powerSave && this == Full -> Gentle
        else -> this
    }

    companion object {
        const val PREFERENCE = "sculpture-animation"
        fun from(key: String?) = entries.firstOrNull { it.key == key } ?: Full
    }
}

/** What the connection is doing right now. Decides how far apart the two pieces rest. */
enum class SculptureState(val gap: Float) {
    Disconnected(0.29f),
    /** Pairing over the local network: the pieces start to close in. */
    Pairing(0.17f),
    /** Waiting for the person to allow this phone on the Mac: nearly together, not yet aligned. */
    Confirming(0.08f),
    Connected(0.025f), Error(0.29f);

    val isPairing get() = this == Pairing || this == Confirming
}

/**
 * Real events only. [id] picks the light pattern in the shader. Light is neutral for everyday events and takes a
 * functional color only when it states something: green connected, blue data, red error.
 */
enum class SculptureEvent(val id: Int, val priority: Int, val duration: Double, val light: Float, val color: FloatArray) {
    Notice(0, 0, 0.68, 0.50f, floatArrayOf(1f, 1f, 1f)),
    Clipboard(1, 1, 0.76, 0.39f, floatArrayOf(1f, 1f, 1f)),
    Sms(2, 2, 0.76, 0.56f, floatArrayOf(1f, 1f, 1f)),
    Connected(3, 4, 0.88, 0.68f, floatArrayOf(0.29f, 0.87f, 0.50f)),
    TransferComplete(4, 5, 0.92, 0.76f, floatArrayOf(0.43f, 0.66f, 1f)),
    Error(5, 7, 1.05, -0.32f, floatArrayOf(1f, 0.42f, 0.39f))
}

/** A frame of the sculpture, in the units the shader wants. */
class SculpturePose(
    val pitch: Float, val yaw: Float, val roll: Float, val drift: Float, val twist: Float, val gap: Float,
    val fit: Float, val eventId: Int, val eventLight: Float, val eventPhase: Float, val sheen: Float,
    val transferProgress: Float, val particles: Float, val particlePhase: Float, val orbit: Float,
    val orbitHead: Float, val eventColor: FloatArray, val active: Boolean
)

/**
 * The motion of the sculpture, ported from SculptureMotion.swift. Three layers: an entrance (pieces close in while
 * the whole turns into place), a continuous drift (never a spinner: small independent sines on pitch, yaw, roll
 * and twist), and reactive events that light the metal and then hand back to the drift. Pure and clock-driven,
 * so it is tested without a device.
 */
class SculptureMotion {
    private class Accent(val kind: SculptureEvent, val start: Double, var interrupted: Double? = null)

    private var elapsed = 0.0
    private var lastFrame: Double? = null
    private var entrance = false
    private var accent: Accent? = null
    private var nextAccent: SculptureEvent? = null
    private var gap = SculptureState.Disconnected.gap
    private var pointerX = 0f
    private var pointerY = 0f
    private var tiltX = 0f
    private var tiltY = 0f
    private var progress = 0f
    private var particles = 0f
    private var connecting = 0f
    private var orbit = 0f
    private val lastSeen = HashMap<SculptureEvent, Double>()

    fun begin(entrance: Boolean) { this.entrance = entrance; if (entrance) elapsed = 0.0 }

    fun suspend() { lastFrame = null; pointerX = 0f; pointerY = 0f; accent = null; nextAccent = null }

    fun setPointer(x: Float, y: Float) { pointerX = x.coerceIn(-1f, 1f); pointerY = y.coerceIn(-1f, 1f) }

    /** Repeated events collapse: the same kind inside [REPEAT_WINDOW] seconds is dropped, and a lower priority yields. */
    fun receive(kind: SculptureEvent) {
        lastSeen[kind]?.let { if (elapsed - it < REPEAT_WINDOW) return }
        lastSeen[kind] = elapsed
        val current = accent
        if (current == null) { accent = Accent(kind, elapsed); return }
        if (!(kind.priority > current.kind.priority || (kind.priority == current.kind.priority && kind != current.kind))) return
        val pending = nextAccent
        if (pending != null && (pending.priority > kind.priority || pending == kind)) return
        if (current.interrupted == null) current.interrupted = elapsed
        nextAccent = kind
    }

    fun sample(time: Double, mode: SculptureAnimation, targetGap: Float, isConnecting: Boolean, fraction: Float,
               transferring: Boolean, reconnecting: Boolean = false): SculpturePose {
        if (mode == SculptureAnimation.Off) {
            gap = SculptureState.Connected.gap; entrance = false; suspend()
            return SculpturePose(0f, 0f, 0f, 0f, 0f, SculptureState.Connected.gap, FIT, 0, 0f, 0f, 0f, 0f, 0f, 0f, 0f, 0f,
                ZERO3, false)
        }
        val dt = lastFrame?.let { min(0.10, max(0.0, time - it)) } ?: 0.0
        lastFrame = time
        elapsed += dt
        val follow = 1f - exp(-dt / 0.16).toFloat()
        val settle = 1f - exp(-dt / 0.24).toFloat()
        gap += (targetGap - gap) * settle
        tiltX += (pointerX - tiltX) * follow
        tiltY += (pointerY - tiltY) * follow
        if (transferring) progress += (fraction - progress) * follow else if (progress != 0f && particles < 0.01f) progress = 0f
        val orbitTarget = if (transferring || reconnecting) 1f else 0f
        orbit += (orbitTarget - orbit) * settle
        if (orbitTarget == 0f && orbit < 0.01f) orbit = 0f
        particles += ((if (transferring) 1f else 0f) - particles) * (1f - exp(-dt / 0.055).toFloat())
        if (!transferring && particles < 0.01f) particles = 0f
        connecting += ((if (isConnecting) 1f else 0f) - connecting) * settle

        accent?.let { current ->
            val finished = elapsed - current.start >= current.kind.duration
            val faded = current.interrupted?.let { elapsed - it >= 0.12 } ?: false
            if (finished || faded) { accent = nextAccent?.let { Accent(it, elapsed) }; nextAccent = null }
        }
        val event = accent?.kind
        val phase = accent?.let { ((elapsed - it.start) / it.kind.duration).toFloat() } ?: 0f
        val fade = accent?.interrupted?.let { 1f - ease(((elapsed - it) / 0.12).toFloat()) } ?: 1f
        val strength = ease(phase / 0.18f) * (1f - ease((phase - 0.32f) / 0.68f)) * fade
        val error = if (event == SculptureEvent.Error) strength else 0f

        val amp = mode.amplitude
        val entry = if (entrance) (elapsed / ENTRANCE).toFloat() else 1f
        val assembly = 1f - ease(entry)
        val idle = ease(entry / 0.85f) * amp * (1f - 0.5f * error)
        val t = elapsed.toFloat()
        val pitch = idle * 0.064f * sin(t * 0.68f)
        val yaw = idle * (0.085f * sin(t * 0.49f) + 0.035f * connecting * sin(t * 1.9f))
        val speed = (pointerX - tiltX) * (pointerX - tiltX) + (pointerY - tiltY) * (pointerY - tiltY)
        val busy = entry < 1f || event != null || transferring || particles > 0f || reconnecting || speed > 0.0004f ||
            abs(targetGap - gap) > 0.003f
        val headCycle = ((t * if (reconnecting) 0.32f else 0.9f) % 1f)
        return SculpturePose(
            pitch = pitch + tiltY * 0.14f * amp + 0.32f * assembly * amp,
            yaw = yaw + tiltX * 0.22f * amp - 0.52f * assembly * amp,
            roll = idle * 0.043f * sin(t * 0.85f) - 0.20f * assembly * amp,
            drift = idle * 0.044f * sin(t * 0.91f),
            twist = idle * (0.055f * sin(t * 0.81f) + connecting * 0.055f) + 0.34f * assembly * amp,
            gap = gap + (0.43f * assembly + 0.12f * error) * amp,
            fit = FIT - amp * (0.058f * assembly + 0.022f * error),
            eventId = event?.id ?: 0, eventLight = (event?.light ?: 0f) * strength * amp, eventPhase = phase,
            sheen = idle * 0.017f * sin(t * 0.77f),
            transferProgress = progress,
            particles = particles * amp * (0.38f + 0.62f * progress) * (1f - 0.7f * error),
            particlePhase = (t * 0.9f) % 1f, orbit = orbit * amp,
            orbitHead = if (transferring) progress else headCycle,
            eventColor = event?.color ?: ZERO3, active = busy
        )
    }

    companion object {
        const val ENTRANCE = 1.75
        const val REPEAT_WINDOW = 0.45
        /** The scale of the pieces in the frame; the same as the macOS app, so the silhouette matches. */
        const val FIT = 0.40f
        private val ZERO3 = floatArrayOf(0f, 0f, 0f)

        fun ease(value: Float): Float { val t = value.coerceIn(0f, 1f); return t * t * (3f - 2f * t) }
    }
}
