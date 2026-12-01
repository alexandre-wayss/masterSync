package com.nexus.mastersync.ui.sculpture

import android.content.Context
import android.graphics.SurfaceTexture
import android.opengl.EGL14
import android.opengl.EGLConfig
import android.opengl.EGLContext
import android.opengl.EGLDisplay
import android.opengl.EGLSurface
import android.util.Log
import android.view.TextureView
import java.util.concurrent.ConcurrentLinkedQueue

/** What the sculpture should be doing. Written from the UI thread, read by the render thread. */
class SculptureInput(
    val dark: Boolean, val animation: SculptureAnimation, val state: SculptureState,
    val transferring: Boolean = false, val transferFraction: Float = 0f, val sending: Boolean = true,
    val reconnecting: Boolean = false
)

/**
 * A TextureView (so Compose can place text over the metal and the sculpture scrolls and clips like any view) that
 * owns one EGL context and one render thread. The thread draws only while the surface exists, the view is
 * [active] (on screen and the app in the foreground) and there is something to show: with animation off it draws a
 * single frame and sleeps. Nothing renders while hidden, so a sculpture scrolled away or an app in the background
 * costs no GPU and no battery.
 */
class SculptureTextureView(context: Context, private val mesh: SculptureMesh) : TextureView(context),
    TextureView.SurfaceTextureListener {
    private val lock = Object()
    private val events = ConcurrentLinkedQueue<SculptureEvent>()
    @Volatile private var input = SculptureInput(false, SculptureAnimation.Full, SculptureState.Disconnected)
    @Volatile private var active = false
    @Volatile private var pointerX = 0f
    @Volatile private var pointerY = 0f
    @Volatile private var dirty = true
    @Volatile private var entrance = false
    private var thread: RenderThread? = null

    init {
        isOpaque = false
        surfaceTextureListener = this
    }

    fun update(next: SculptureInput) {
        val previous = input
        input = next
        if (previous.dark != next.dark || previous.animation != next.animation || previous.state != next.state) wake(redraw = true)
    }

    fun setActive(value: Boolean) { if (active != value) { active = value; wake(redraw = true) } }
    fun setEntrance(value: Boolean) { entrance = value }
    fun post(event: SculptureEvent) { events.add(event); wake(redraw = false) }
    fun setPointer(x: Float, y: Float) { pointerX = x; pointerY = y; wake(redraw = false) }

    private fun wake(redraw: Boolean) { synchronized(lock) { if (redraw) dirty = true; lock.notifyAll() } }

    override fun onSurfaceTextureAvailable(surface: SurfaceTexture, width: Int, height: Int) {
        thread?.quit()
        thread = RenderThread(surface, width, height).also { it.start() }
    }

    override fun onSurfaceTextureSizeChanged(surface: SurfaceTexture, width: Int, height: Int) {
        thread?.resize(width, height); wake(redraw = true)
    }

    override fun onSurfaceTextureDestroyed(surface: SurfaceTexture): Boolean {
        thread?.quit(); thread = null
        return true
    }

    override fun onSurfaceTextureUpdated(surface: SurfaceTexture) = Unit

    private inner class RenderThread(private val texture: SurfaceTexture, @Volatile private var width: Int,
                                     @Volatile private var height: Int) : Thread("sculpture-gl") {
        @Volatile private var quit = false
        @Volatile private var resized = true
        private var display: EGLDisplay = EGL14.EGL_NO_DISPLAY
        private var eglContext: EGLContext = EGL14.EGL_NO_CONTEXT
        private var eglSurface: EGLSurface = EGL14.EGL_NO_SURFACE

        fun quit() { quit = true; wake(redraw = false); runCatching { join(800) } }
        fun resize(w: Int, h: Int) { width = w; height = h; resized = true }

        override fun run() {
            val renderer = SculptureRenderer(mesh, resources.displayMetrics.density)
            try {
                setUpEgl()
                renderer.create()
                loop(renderer)
            } catch (error: Throwable) {
                Log.w("Sculpture", "A escultura não pôde ser desenhada neste aparelho", error)
            } finally {
                runCatching { renderer.release() }
                tearDownEgl()
            }
        }

        private fun loop(renderer: SculptureRenderer) {
            val motion = SculptureMotion()
            motion.begin(entrance)
            var drewOnce = false
            var wasActive = false
            while (!quit) {
                val current = input
                val mode = current.animation
                val shouldDraw = active && width > 0 && height > 0 && (mode != SculptureAnimation.Off || dirty || !drewOnce)
                if (!shouldDraw) {
                    if (wasActive) { motion.suspend(); wasActive = false }
                    synchronized(lock) { if (!quit && !(active && dirty)) lock.wait(500) }
                    continue
                }
                wasActive = true
                dirty = false
                while (true) motion.receive(events.poll() ?: break)
                motion.setPointer(pointerX, pointerY)
                val now = System.nanoTime() / 1e9
                val pose = motion.sample(now, mode, current.state.gap, current.state.isPairing,
                    current.transferFraction, current.transferring, current.reconnecting)
                if (resized) { resized = false }
                renderer.draw(width, height, current.dark, pose, current.sending)
                if (!EGL14.eglSwapBuffers(display, eglSurface)) break
                drewOnce = true
                val fps = mode.frameRate(pose.active)
                if (fps == 0) continue
                val frameNanos = 1_000_000_000L / fps
                val spent = System.nanoTime() - (now * 1e9).toLong()
                val sleep = (frameNanos - spent) / 1_000_000L
                if (sleep > 1) synchronized(lock) { if (!quit) lock.wait(sleep) }
            }
        }

        private fun setUpEgl() {
            display = EGL14.eglGetDisplay(EGL14.EGL_DEFAULT_DISPLAY)
            val version = IntArray(2)
            check(EGL14.eglInitialize(display, version, 0, version, 1)) { "EGL" }
            val config = chooseConfig(4) ?: chooseConfig(0) ?: error("sem configuração EGL")
            eglContext = EGL14.eglCreateContext(display, config, EGL14.EGL_NO_CONTEXT,
                intArrayOf(EGL14.EGL_CONTEXT_CLIENT_VERSION, 2, EGL14.EGL_NONE), 0)
            eglSurface = EGL14.eglCreateWindowSurface(display, config, texture, intArrayOf(EGL14.EGL_NONE), 0)
            check(EGL14.eglMakeCurrent(display, eglSurface, eglSurface, eglContext)) { "EGL current" }
            EGL14.eglSwapInterval(display, 1)
        }

        private fun chooseConfig(samples: Int): EGLConfig? {
            val attributes = mutableListOf(EGL14.EGL_RENDERABLE_TYPE, EGL14.EGL_OPENGL_ES2_BIT, EGL14.EGL_RED_SIZE, 8,
                EGL14.EGL_GREEN_SIZE, 8, EGL14.EGL_BLUE_SIZE, 8, EGL14.EGL_ALPHA_SIZE, 8, EGL14.EGL_DEPTH_SIZE, 16)
            if (samples > 0) { attributes += listOf(EGL14.EGL_SAMPLE_BUFFERS, 1, EGL14.EGL_SAMPLES, samples) }
            attributes += EGL14.EGL_NONE
            val configs = arrayOfNulls<EGLConfig>(1)
            val count = IntArray(1)
            val ok = EGL14.eglChooseConfig(display, attributes.toIntArray(), 0, configs, 0, 1, count, 0)
            return if (ok && count[0] > 0) configs[0] else null
        }

        private fun tearDownEgl() {
            if (display != EGL14.EGL_NO_DISPLAY) {
                EGL14.eglMakeCurrent(display, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_CONTEXT)
                if (eglSurface != EGL14.EGL_NO_SURFACE) EGL14.eglDestroySurface(display, eglSurface)
                if (eglContext != EGL14.EGL_NO_CONTEXT) EGL14.eglDestroyContext(display, eglContext)
                EGL14.eglTerminate(display)
            }
            display = EGL14.EGL_NO_DISPLAY; eglContext = EGL14.EGL_NO_CONTEXT; eglSurface = EGL14.EGL_NO_SURFACE
        }
    }
}
