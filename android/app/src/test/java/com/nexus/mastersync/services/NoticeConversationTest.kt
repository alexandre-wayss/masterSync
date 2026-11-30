package com.nexus.mastersync.services

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Test

class NoticeConversationTest {
    @Test fun theShortcutWinsAndTheKeyHidesIt() {
        val key = NoticeConversation.key("com.whatsapp", "5511999990000@s.whatsapp.net", "Família", "Mãe", true)!!
        assertEquals(24, key.length)
        assertFalse(key.contains("5511"))
        // A renamed group keeps its key while the shortcut stays the same.
        assertEquals(key, NoticeConversation.key("com.whatsapp", "5511999990000@s.whatsapp.net", "Família 2", "Pai", true))
    }

    @Test fun sameChatInAnotherAppIsAnotherConversation() {
        assertNotEquals(NoticeConversation.key("com.whatsapp", "x", null, null, true),
            NoticeConversation.key("org.telegram.messenger", "x", null, null, true))
    }

    @Test fun withoutShortcutTheTitlesAreUsed() {
        assertEquals(NoticeConversation.key("app", null, "Grupo", "Ana", true), NoticeConversation.key("app", null, "Grupo", "Bia", true))
        assertNotEquals(NoticeConversation.key("app", null, null, "Ana", true), NoticeConversation.key("app", null, null, "Bia", true))
    }

    @Test fun aPlainNotificationIsNoConversation() {
        assertNull(NoticeConversation.key("com.android.systemui", null, null, "Carregando", false))
        assertNull(NoticeConversation.key("app", " ", "", null, true))
    }

    @Test fun theNameIsTheGroupElseTheSender() {
        assertEquals("Família", NoticeConversation.name("Família", "Mãe"))
        assertEquals("Mãe", NoticeConversation.name(null, "Mãe"))
        assertNull(NoticeConversation.name("", null))
    }
}
