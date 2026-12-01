package com.nexus.mastersync.ui

import com.nexus.mastersync.protocol.Wire
import com.nexus.mastersync.ui.transfer.TransferBlocks
import org.junit.Assert.assertEquals
import org.junit.Test

class TransferBlocksTest {
    private val chunk = Wire.CHUNK

    @Test fun oneCellPerRealBlockOnceTheFileHasEnoughOfThem() {
        assertEquals(7, TransferBlocks.cells(7L * chunk, 24))
        assertEquals(12, TransferBlocks.cells(11L * chunk + 1, 24))
    }

    @Test fun aSmallFileIsShownInEqualPortionsNotAStrayDot() {
        assertEquals(TransferBlocks.MIN_CELLS, TransferBlocks.cells(10, 24))
        assertEquals(TransferBlocks.MIN_CELLS, TransferBlocks.cells(chunk + 1L, 24))
        assertEquals(TransferBlocks.MIN_CELLS, TransferBlocks.cells(0, 24))
    }

    @Test fun neverMoreCellsThanTheWidthAllowsNorLessThanOne() {
        assertEquals(24, TransferBlocks.cells(500L * chunk, 24))
        assertEquals(1, TransferBlocks.cells(5L * chunk, 0))
        assertEquals(4, TransferBlocks.cells(chunk.toLong(), 4))
    }

    @Test fun landedCountsFullCellsAndTheOneInFlight() {
        val size = 4L * chunk
        assertEquals(0 to 0f, TransferBlocks.landed(0, size, 4))
        assertEquals(2 to 0f, TransferBlocks.landed(2L * chunk, size, 4))
        val (whole, part) = TransferBlocks.landed(2L * chunk + chunk / 2, size, 4)
        assertEquals(2, whole)
        assertEquals(0.5f, part, 0.001f)
        assertEquals(4 to 0f, TransferBlocks.landed(size, size, 4))
    }

    @Test fun progressIsTrueWhenManyBlocksShareACell() {
        val size = 100L * chunk
        val (whole, part) = TransferBlocks.landed(size / 2, size, 10)
        assertEquals(5, whole)
        assertEquals(0f, part, 0.001f)
    }

    @Test fun aBadOffsetNeverBreaksTheThread() {
        assertEquals(4 to 0f, TransferBlocks.landed(Long.MAX_VALUE, 4L * chunk, 4))
        assertEquals(0 to 0f, TransferBlocks.landed(-5, 4L * chunk, 4))
        assertEquals(0 to 0f, TransferBlocks.landed(10, 0, 4))
    }
}
