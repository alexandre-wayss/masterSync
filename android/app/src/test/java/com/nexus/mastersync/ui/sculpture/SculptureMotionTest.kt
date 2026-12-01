package com.nexus.mastersync.ui.sculpture

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class SculptureMotionTest {
    private fun run(motion: SculptureMotion, seconds: Double, from: Double = 0.0, mode: SculptureAnimation = SculptureAnimation.Full,
                    gap: Float = SculptureState.Connected.gap, transferring: Boolean = false, fraction: Float = 0f): SculpturePose {
        var pose = motion.sample(from, mode, gap, false, fraction, transferring)
        var t = from
        while (t < from + seconds) { t += 1.0 / 60; pose = motion.sample(t, mode, gap, false, fraction, transferring) }
        return pose
    }

    @Test fun offIsOneStillAlignedFrame() {
        val pose = SculptureMotion().sample(1.0, SculptureAnimation.Off, 0.29f, false, 0f, false)
        assertFalse(pose.active)
        assertEquals(SculptureState.Connected.gap, pose.gap, 0f)
        assertEquals(0f, pose.yaw, 0f)
    }

    @Test fun theGapSettlesOnTheConnectionState() {
        val motion = SculptureMotion()
        val apart = run(motion, 3.0, gap = SculptureState.Disconnected.gap)
        assertEquals(0.29f, apart.gap, 0.01f)
        val together = run(motion, 3.0, from = 3.0, gap = SculptureState.Connected.gap)
        assertEquals(0.025f, together.gap, 0.01f)
    }

    @Test fun theEntranceStartsApartAndTurnedThenLandsOnTheDrift() {
        val motion = SculptureMotion().also { it.begin(true) }
        val first = motion.sample(0.0, SculptureAnimation.Full, 0.025f, false, 0f, false)
        val later = run(motion, 3.0, from = 0.016)
        assertTrue(first.gap > 0.4f)
        assertTrue(later.gap < 0.05f)
        assertTrue(Math.abs(first.yaw) > Math.abs(later.yaw))
    }

    @Test fun theDriftNeverStandsStillAndStaysSmall() {
        val motion = SculptureMotion()
        val yaws = (0..600).map { run(motion, 0.0, from = it / 10.0).yaw }
        assertTrue(yaws.max() - yaws.min() > 0.05f)
        assertTrue(yaws.all { Math.abs(it) < 0.2f })
    }

    @Test fun gentleMovesLessThanFull() {
        fun range(mode: SculptureAnimation): Float {
            val motion = SculptureMotion()
            val yaws = (0..600).map { motion.sample(it / 10.0, mode, 0.025f, false, 0f, false).yaw }
            return yaws.max() - yaws.min()
        }
        assertTrue(range(SculptureAnimation.Gentle) < range(SculptureAnimation.Full) * 0.5f)
    }

    @Test fun anErrorOutranksANoticeAndTheNoticeEndsByItself() {
        val motion = SculptureMotion()
        motion.sample(0.0, SculptureAnimation.Full, 0.025f, false, 0f, false)
        motion.receive(SculptureEvent.Notice)
        val notice = motion.sample(0.2, SculptureAnimation.Full, 0.025f, false, 0f, false)
        assertEquals(SculptureEvent.Notice.id, notice.eventId)
        assertTrue(notice.eventLight > 0f)
        motion.receive(SculptureEvent.Error)
        val error = run(motion, 0.5, from = 0.3)
        assertEquals(SculptureEvent.Error.id, error.eventId)
        assertTrue("o erro tira luz", error.eventLight < 0f)
        val after = run(motion, 2.0, from = 0.8)
        assertEquals(0f, after.eventLight, 0f)
    }

    @Test fun repeatedEventsAreGroupedIntoOne() {
        val motion = SculptureMotion()
        motion.sample(0.0, SculptureAnimation.Full, 0.025f, false, 0f, false)
        repeat(20) { motion.receive(SculptureEvent.Notice) }
        val pose = run(motion, SculptureEvent.Notice.duration + 0.1)
        // Twenty pings are one pulse: when it ends nothing is queued behind it.
        assertEquals(0f, pose.eventLight, 0f)
    }

    @Test fun particlesAppearOnlyWhileDataMovesAndThenFade() {
        val motion = SculptureMotion()
        assertEquals(0f, run(motion, 1.0).particles, 0f)
        assertTrue(run(motion, 1.0, from = 1.0, transferring = true, fraction = 0.5f).particles > 0.2f)
        assertEquals(0f, run(motion, 2.0, from = 2.0).particles, 0f)
    }

    @Test fun pointerTiltFollowsTheFingerAndReturns() {
        val motion = SculptureMotion()
        run(motion, 1.0)
        motion.setPointer(1f, 0f)
        val tilted = run(motion, 1.0, from = 1.0)
        motion.setPointer(0f, 0f)
        val back = run(motion, 2.0, from = 2.0)
        assertTrue(tilted.yaw > back.yaw + 0.05f || tilted.yaw > 0.1f)
    }

    @Test fun theBatterySaverTonesFullDownToGentleAndReducedMotionStillWins() {
        assertEquals(SculptureAnimation.Gentle, SculptureAnimation.Full.respecting(reduceMotion = false, powerSave = true))
        assertEquals(SculptureAnimation.Full, SculptureAnimation.Full.respecting(reduceMotion = false, powerSave = false))
        assertEquals(SculptureAnimation.Off, SculptureAnimation.Full.respecting(reduceMotion = true, powerSave = true))
        assertEquals(SculptureAnimation.Gentle, SculptureAnimation.Gentle.respecting(reduceMotion = false, powerSave = true))
        assertEquals(SculptureAnimation.Off, SculptureAnimation.Off.respecting(reduceMotion = false, powerSave = true))
    }

    @Test fun pairingClosesInStepByStepAndAlignsOnlyWhenConnected() {
        assertTrue(SculptureState.Disconnected.gap > SculptureState.Pairing.gap)
        assertTrue(SculptureState.Pairing.gap > SculptureState.Confirming.gap)
        assertTrue(SculptureState.Confirming.gap > SculptureState.Connected.gap)
        assertTrue(SculptureState.Pairing.isPairing && SculptureState.Confirming.isPairing)
        assertFalse(SculptureState.Connected.isPairing)
    }

    @Test fun reconnectionIsRecognizedFromTheRealStatusOnly() {
        assertTrue(isReconnecting("Procurando o Mac", "Reconexão automática ativada."))
        assertTrue(isReconnecting("Mac desconectado", "Tentando reconectar."))
        assertFalse(isReconnecting("Mac desconectado", "Confira se o Mac está ativo na mesma rede."))
        assertFalse(isReconnecting("Nenhum Mac conectado", "Gere um QR em Dispositivos no Mac."))
    }

    @Test fun stateTitlesMapWithoutTouchingTheProtocol() {
        assertEquals(SculptureState.Connected, sculptureStateOf(true, "Mac conectado"))
        assertEquals(SculptureState.Pairing, sculptureStateOf(false, "Pareando com o Mac"))
        assertEquals(SculptureState.Confirming, sculptureStateOf(false, "Confirme no Mac"))
        assertEquals(SculptureState.Error, sculptureStateOf(false, "Acesso recusado"))
        assertEquals(SculptureState.Disconnected, sculptureStateOf(false, "Nenhum Mac conectado"))
    }
}
