package com.nexus.mastersync.services

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class SharedLinkTest {
    @Test fun extractsUrlFromChromeShare() {
        assertEquals("https://exemplo.com/artigo", SharedLink.extract("Título da página\nhttps://exemplo.com/artigo"))
        assertEquals("http://x.com/a?b=1", SharedLink.extract("http://x.com/a?b=1"))
        assertEquals("HTTPS://Exemplo.com", SharedLink.extract("veja HTTPS://Exemplo.com agora"))
    }

    @Test fun stripsTrailingPunctuation() {
        assertEquals("https://x.com/a", SharedLink.extract("veja https://x.com/a."))
        assertEquals("https://x.com/a", SharedLink.extract("(https://x.com/a)"))
    }

    @Test fun firstLinkWins() {
        assertEquals("https://um.com", SharedLink.extract("https://um.com e https://dois.com"))
    }

    @Test fun rejectsOtherSchemesAndJunk() {
        listOf("javascript:alert(1)", "file:///sdcard/x", "intent://x#Intent;end", "ftp://x.com",
            "https://", "exemplo.com", "", null).forEach { assertNull(it, SharedLink.extract(it)) }
    }

    @Test fun rejectsTooLong() {
        assertNull(SharedLink.extract("https://x.com/" + "a".repeat(2040)))
    }

    @Test fun sharedTextBecomesDraft() {
        assertEquals("Título\nhttps://x.com", SharedLink.draft("  Título\nhttps://x.com \n"))
        assertEquals(2048, SharedLink.draft("a".repeat(3000))?.length)
        assertNull(SharedLink.draft("   "))
        assertNull(SharedLink.draft(null))
    }

    @Test fun acceptsLinksJavaUriWouldReject() {
        assertEquals("https://loja.com/busca?filter[cor]=azul", SharedLink.extract("https://loja.com/busca?filter[cor]=azul"))
        assertEquals("https://site.com/a|b", SharedLink.extract("https://site.com/a|b"))
        assertEquals("https://my_srv.example.com/", SharedLink.extract("https://my_srv.example.com/"))
    }

    @Test fun keepsBalancedClosingParenthesis() {
        assertEquals("https://pt.wikipedia.org/wiki/Merc%C3%BArio_(planeta)",
            SharedLink.extract("https://pt.wikipedia.org/wiki/Merc%C3%BArio_(planeta)"))
        assertEquals("https://pt.wikipedia.org/wiki/X_(y)", SharedLink.extract("(veja https://pt.wikipedia.org/wiki/X_(y))."))
    }
}
