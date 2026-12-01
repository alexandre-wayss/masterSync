package com.nexus.mastersync.ui.sculpture

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

class SculptureMeshTest {
    private val bytes = File("src/main/assets/escultura.mesh").readBytes()

    @Test fun readsTheTwoPiecesOfTheMacSculpture() {
        val mesh = SculptureMesh.parse(bytes)
        assertEquals(9210, mesh.counts[0])
        assertEquals(9210, mesh.counts[1])
        assertEquals(18420, mesh.total)
    }

    @Test fun everyBandOfBothPiecesHasAGuidePoint() {
        val mesh = SculptureMesh.parse(bytes)
        for (side in 0..1) for (band in 0 until SculptureMesh.GUIDE_POINTS) {
            val p = (0..2).map { mesh.guide[side][band * 3 + it] }
            assertTrue("peça $side, faixa $band sem ponto", p.any { it != 0f })
        }
    }

    @Test fun rejectsATruncatedFile() {
        assertThrows(IllegalArgumentException::class.java) { SculptureMesh.parse(bytes.copyOf(bytes.size - 4)) }
    }
}
