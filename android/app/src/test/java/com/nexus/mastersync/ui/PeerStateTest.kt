package com.nexus.mastersync.ui

import com.nexus.mastersync.protocol.MacPeer
import com.nexus.mastersync.ui.connection.peerState
import org.junit.Assert.assertEquals
import org.junit.Test

class PeerStateTest {
    private fun peer(id: String, pending: Boolean = false) = MacPeer(id, "Mac", "192.168.0.2", 4000, "pin", "credential", pending)

    @Test fun saysWhatEachMacIsDoing() {
        assertEquals("Conectado", peerState(peer("a"), "a"))
        assertEquals("Desconectado", peerState(peer("a"), "b"))
        assertEquals("Desconectado", peerState(peer("a"), null))
    }

    @Test fun aMacStillWaitingForConsentIsNeverShownAsConnected() {
        assertEquals("Aguardando confirmação no Mac", peerState(peer("a", pending = true), "a"))
    }
}
