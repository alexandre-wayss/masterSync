package com.nexus.mastersync.ui.sculpture

import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.FloatBuffer

/**
 * The geometry of the sculpture, byte for byte the same file as the macOS app (escultura.mesh): two little-endian
 * vertex counts, then [counts] vertices of seven floats each (position, normal, path from 0 to 1 along the piece).
 * The first piece is the blade on the left, the second on the right. The geometry is never changed here.
 */
class SculptureMesh private constructor(val vertices: FloatBuffer, val counts: IntArray, val guide: Array<FloatArray>) {
    val total get() = counts[0] + counts[1]

    companion object {
        const val STRIDE = 7
        const val GUIDE_POINTS = 65

        fun parse(bytes: ByteArray): SculptureMesh {
            require(bytes.size > 8) { "malha vazia" }
            val buffer = ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN)
            val counts = intArrayOf(buffer.getInt(0), buffer.getInt(4))
            require(counts.all { it > 0 && it % 3 == 0 }) { "contagem de vértices inválida" }
            require(bytes.size == 8 + counts.sum() * STRIDE * 4) { "tamanho da malha não confere" }
            val floats = ByteBuffer.allocateDirect(counts.sum() * STRIDE * 4).order(ByteOrder.nativeOrder()).asFloatBuffer()
            val source = ByteBuffer.wrap(bytes, 8, bytes.size - 8).slice().order(ByteOrder.LITTLE_ENDIAN).asFloatBuffer()
            floats.put(source)
            floats.position(0)
            // One guide point per band, taken from the real vertices, so particles follow the blade and never leave it.
            val guide = Array(2) { FloatArray(GUIDE_POINTS * 3) }
            val filled = Array(2) { BooleanArray(GUIDE_POINTS) }
            for (v in 0 until counts.sum()) {
                val base = v * STRIDE
                val index = (floats.get(base + 6) * (GUIDE_POINTS - 1)).let { Math.round(it) }.coerceIn(0, GUIDE_POINTS - 1)
                val side = if (v < counts[0]) 0 else 1
                if (filled[side][index]) continue
                filled[side][index] = true
                for (k in 0..2) guide[side][index * 3 + k] = floats.get(base + k)
            }
            return SculptureMesh(floats, counts, guide)
        }
    }
}
