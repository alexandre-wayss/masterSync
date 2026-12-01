package com.nexus.mastersync.ui.pairing

import android.content.Context
import android.graphics.Canvas
import android.graphics.CornerPathEffect
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.Shader
import android.os.SystemClock
import android.provider.Settings
import android.util.AttributeSet
import com.journeyapps.barcodescanner.ViewfinderView
import kotlin.math.abs

/**
 * The frame around the QR code: a dark veil with a clear window, four white rounded corners and one thin line
 * that sweeps the window. White on black only, no colored laser, no result dots. The line stops when the system
 * "Remove animations" setting is on. Scanning itself is untouched: the window is the library's framing rect.
 */
class MonoViewfinderView(context: Context, attrs: AttributeSet?) : ViewfinderView(context, attrs) {
    private val density = resources.displayMetrics.density
    private val veil = Paint().apply { color = 0xCC000000.toInt() }
    private val corner = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE; strokeWidth = 4f * density; strokeCap = Paint.Cap.ROUND
        strokeJoin = Paint.Join.ROUND; color = 0xFFFFFFFF.toInt(); pathEffect = CornerPathEffect(18f * density)
    }
    private val sweep = Paint(Paint.ANTI_ALIAS_FLAG).apply { strokeWidth = 2f * density }
    private val path = Path()
    private val still = Settings.Global.getFloat(context.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f

    override fun onDraw(canvas: Canvas) {
        refreshSizes()
        val frame = framingRect ?: return
        if (previewSize == null) return
        val w = width.toFloat(); val h = height.toFloat()
        canvas.drawRect(0f, 0f, w, frame.top.toFloat(), veil)
        canvas.drawRect(0f, frame.top.toFloat(), frame.left.toFloat(), frame.bottom.toFloat(), veil)
        canvas.drawRect(frame.right.toFloat(), frame.top.toFloat(), w, frame.bottom.toFloat(), veil)
        canvas.drawRect(0f, frame.bottom.toFloat(), w, h, veil)

        val l = frame.left.toFloat(); val t = frame.top.toFloat(); val r = frame.right.toFloat(); val b = frame.bottom.toFloat()
        val arm = 34f * density
        path.reset()
        path.moveTo(l, t + arm); path.lineTo(l, t); path.lineTo(l + arm, t)
        path.moveTo(r - arm, t); path.lineTo(r, t); path.lineTo(r, t + arm)
        path.moveTo(r, b - arm); path.lineTo(r, b); path.lineTo(r - arm, b)
        path.moveTo(l + arm, b); path.lineTo(l, b); path.lineTo(l, b - arm)
        canvas.drawPath(path, corner)

        if (!still) {
            val phase = (SystemClock.uptimeMillis() % 2600L) / 2600f
            val y = t + (b - t) * (1f - abs(2f * phase - 1f))
            val inset = 14f * density
            sweep.shader = LinearGradient(l + inset, 0f, r - inset, 0f,
                intArrayOf(0x00FFFFFF, 0xE6FFFFFF.toInt(), 0x00FFFFFF), floatArrayOf(0f, 0.5f, 1f), Shader.TileMode.CLAMP)
            canvas.drawLine(l + inset, y, r - inset, y, sweep)
            postInvalidateOnAnimation()
        }
    }
}
