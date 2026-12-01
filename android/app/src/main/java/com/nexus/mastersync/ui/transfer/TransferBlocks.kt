package com.nexus.mastersync.ui.transfer

import com.nexus.mastersync.protocol.Wire
import kotlin.math.ceil

/**
 * The arithmetic of "O fio": a file travels in blocks of [Wire.CHUNK] bytes, and the thread draws them as small
 * cells. One cell is one real block while the file fits the width; when there are more blocks than room, each
 * cell stands for a run of blocks, so the thread always shows true progress and never a loop.
 */
object TransferBlocks {
    /** A thread of fewer cells than this reads as a stray dot, so a small file is drawn as this many equal portions. */
    const val MIN_CELLS = 6

    /**
     * Cells to draw for a file of [size] bytes: one per block, but never fewer than [MIN_CELLS] (a small file is then
     * shown in equal portions, still true to its real progress) and never more than [max].
     */
    fun cells(size: Long, max: Int, chunk: Int = Wire.CHUNK): Int {
        val blocks = if (size <= 0L) 1 else ceil(size.toDouble() / chunk).toInt()
        val ceiling = max.coerceAtLeast(1)
        return blocks.coerceAtLeast(minOf(MIN_CELLS, ceiling)).coerceAtMost(ceiling)
    }

    /** How many cells are fully landed, and how full the one still in flight is (0 to 1). */
    fun landed(offset: Long, size: Long, cells: Int): Pair<Int, Float> {
        if (size <= 0L) return 0 to 0f
        val position = (offset.coerceIn(0L, size).toDouble() / size) * cells
        val whole = position.toInt().coerceAtMost(cells)
        return whole to if (whole >= cells) 0f else (position - whole).toFloat()
    }
}
